import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const ADMIN_ONLY_FOLDERS = [
  "azan_finder/hadith-books",
  "azan_finder/alert-media",
  "azan_finder/skills",
  "azan_finder/quran-pages",
];

function jsonResp(payload: Record<string, unknown>, status = 200): Response {
  return new Response(JSON.stringify(payload), {
    status,
    headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
  });
}

function sanitizeSegment(raw: string, fallback: string): string {
  const cleaned = raw
    .replace(/[^a-zA-Z0-9_\-/]/g, "_")
    .replace(/\.\./g, "")
    .replace(/\/+/g, "/")
    .replace(/^\/|\/$/g, "");
  return cleaned.length > 0 ? cleaned.slice(0, 120) : fallback;
}

async function sha1Hex(input: string): Promise<string> {
  const bytes = new TextEncoder().encode(input);
  const hashBuffer = await crypto.subtle.digest("SHA-1", bytes);
  return Array.from(new Uint8Array(hashBuffer))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function extractCloudinaryAsset(
  url: string,
  cloudName: string,
): { resourceType: string; publicId: string } | null {
  const regex = new RegExp(
    `^https://res\\.cloudinary\\.com/${cloudName}/(image|video|raw)/upload/(?:v\\d+/)?(.+)$`,
  );
  const m = url.trim().match(regex);
  if (!m) return null;
  const resourceType = m[1];
  let publicId = m[2].split("?")[0];
  if (resourceType !== "raw") {
    publicId = publicId.replace(/\.[a-zA-Z0-9]+$/, "");
  }
  if (!publicId.startsWith("azan_finder/")) return null;
  return { resourceType, publicId };
}

async function destroyCloudinaryUrl(
  url: string,
  cloudName: string,
  apiKey: string,
  apiSecret: string,
): Promise<boolean> {
  const asset = extractCloudinaryAsset(url, cloudName);
  if (!asset) return false;
  const timestamp = Math.floor(Date.now() / 1000);
  const toSign = `public_id=${asset.publicId}&timestamp=${timestamp}${apiSecret}`;
  const signature = await sha1Hex(toSign);
  const form = new URLSearchParams({
    public_id: asset.publicId,
    timestamp: String(timestamp),
    api_key: apiKey,
    signature,
  });
  const res = await fetch(
    `https://api.cloudinary.com/v1_1/${cloudName}/${asset.resourceType}/destroy`,
    { method: "POST", body: form },
  );
  return res.ok;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: CORS_HEADERS });
  }
  if (req.method !== "POST") {
    return jsonResp({ error: "Method not allowed" }, 405);
  }

  const sbUrl = Deno.env.get("SUPABASE_URL")?.trim();
  const sbService = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")?.trim();
  const cloudName = Deno.env.get("CLOUDINARY_CLOUD_NAME")?.trim();
  const apiKey = Deno.env.get("CLOUDINARY_API_KEY")?.trim();
  const apiSecret = Deno.env.get("CLOUDINARY_API_SECRET")?.trim();

  if (!sbUrl || !sbService) {
    return jsonResp({ error: "Backend auth service unavailable" }, 500);
  }

  const authHeader = req.headers.get("Authorization") ?? "";
  const token = authHeader.replace(/^Bearer\s+/i, "").trim();
  if (!token) {
    return jsonResp({ error: "Authentication required" }, 401);
  }

  const admin = createClient(sbUrl, sbService);
  const { data: userData, error: userErr } = await admin.auth.getUser(token);
  const caller = userData?.user;
  if (userErr || !caller) {
    return jsonResp({ error: "Invalid or expired session" }, 401);
  }

  const { data: callerProfile } = await admin
    .from("users")
    .select("role, is_suspended, avatar_url")
    .eq("uid", caller.id)
    .maybeSingle();

  if (callerProfile?.is_suspended === true) {
    return jsonResp({ error: "Account is suspended" }, 403);
  }
  const callerRole = (callerProfile?.role as string | undefined) ?? "user";
  const isSuperAdmin = callerRole === "super_admin";

  try {
    const body = await req.json().catch(() => ({}));
    const action = typeof body?.action === "string" ? body.action : "sign";

    // DPDP Act Right to Erasure: permanently delete caller account + avatar + cascaded PII
    if (action === "delete_account") {
      const oldAvatar = typeof callerProfile?.avatar_url === "string"
        ? callerProfile.avatar_url
        : "";
      if (oldAvatar && cloudName && apiKey && apiSecret && oldAvatar.includes("res.cloudinary.com")) {
        await destroyCloudinaryUrl(oldAvatar, cloudName, apiKey, apiSecret).catch(() => false);
      }
      const { error: delErr } = await admin.auth.admin.deleteUser(caller.id);
      if (delErr) {
        return jsonResp({ error: delErr.message }, 400);
      }
      return jsonResp({ deleted: true });
    }

    if (!cloudName || !apiKey || !apiSecret) {
      return jsonResp(
        { error: "Cloudinary credentials not configured", configured: false },
        503,
      );
    }

    // 1. Owner-verified / Super-Admin-verified asset deletion (fixes IDOR)
    if (action === "delete") {
      const targetUrl = typeof body?.url === "string" ? body.url.trim() : "";
      const asset = extractCloudinaryAsset(targetUrl, cloudName);
      if (!asset) {
        return jsonResp({ deleted: false });
      }
      const ownsAvatarUrl =
        typeof callerProfile?.avatar_url === "string" &&
        callerProfile.avatar_url.trim() === targetUrl;
      const uidPrefix = caller.id.replace(/[^a-zA-Z0-9]/g, "").slice(0, 8);
      const scopedToCaller =
        asset.publicId.includes(`/u_${caller.id}_`) ||
        asset.publicId.includes(`/${uidPrefix}_`);

      if (!isSuperAdmin && !ownsAvatarUrl && !scopedToCaller) {
        return jsonResp({ error: "Forbidden: cannot delete another user's media" }, 403);
      }

      const deleted = await destroyCloudinaryUrl(targetUrl, cloudName, apiKey, apiSecret);
      return jsonResp({ deleted });
    }

    // 2. Purge expired announcements (> 15 days old) & their Cloudinary photos/videos
    if (action === "purge_expired") {
      const cutoffIso = new Date(Date.now() - 15 * 24 * 60 * 60 * 1000).toISOString();
      const { data: expired } = await admin
        .from("announcements")
        .select("announcement_id, media_urls")
        .lt("created_at", cutoffIso)
        .limit(40);

      let deletedCount = 0;
      if (Array.isArray(expired) && expired.length > 0) {
        for (const row of expired) {
          const urls = Array.isArray(row.media_urls) ? row.media_urls : [];
          for (const u of urls) {
            if (typeof u === "string" && u.includes("res.cloudinary.com")) {
              await destroyCloudinaryUrl(u, cloudName, apiKey, apiSecret).catch(() => false);
            }
          }
          await admin.from("announcements").delete().eq("announcement_id", row.announcement_id);
          deletedCount++;
        }
      }
      return jsonResp({ purged: deletedCount });
    }

    // 3. Default: Sign a direct Cloudinary upload with strict folder RBAC & MIME type lock
    const rawFolder = typeof body?.folder === "string" ? body.folder : "azan_finder/misc";
    const rawPublicId = typeof body?.publicId === "string" ? body.publicId : `item_${crypto.randomUUID().slice(0, 10)}`;
    const rawType = typeof body?.resourceType === "string" ? body.resourceType : "image";

    const folder = sanitizeSegment(rawFolder, "azan_finder/misc");
    const safeFolder = folder.startsWith("azan_finder") ? folder : `azan_finder/${folder}`;

    if (ADMIN_ONLY_FOLDERS.some((f) => safeFolder.startsWith(f)) && !isSuperAdmin) {
      return jsonResp({ error: "Forbidden: admin folder requires Super Admin role" }, 403);
    }

    const resourceType = ["image", "video", "raw"].includes(rawType) ? rawType : "image";
    const uidPrefix = caller.id.replace(/[^a-zA-Z0-9]/g, "").slice(0, 8);
    const cleanedId = sanitizeSegment(rawPublicId, `item_${crypto.randomUUID().slice(0, 10)}`).replace(/\//g, "_");
    const publicId = safeFolder.includes("/avatars")
      ? `u_${caller.id}_${cleanedId}`
      : `${uidPrefix}_${cleanedId}`;

    const timestamp = Math.floor(Date.now() / 1000);
    const toSign = `folder=${safeFolder}&public_id=${publicId}&timestamp=${timestamp}${apiSecret}`;
    const signature = await sha1Hex(toSign);

    return jsonResp({
      configured: true,
      cloudName,
      apiKey,
      timestamp,
      signature,
      folder: safeFolder,
      publicId,
      resourceType,
      uploadUrl: `https://api.cloudinary.com/v1_1/${cloudName}/${resourceType}/upload`,
    });
  } catch (err) {
    return jsonResp(
      { error: err instanceof Error ? err.message : "Failed to process media request" },
      400,
    );
  }
});
