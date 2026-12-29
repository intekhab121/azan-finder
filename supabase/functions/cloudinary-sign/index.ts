import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function sanitizeSegment(raw: string, fallback: string): string {
  const cleaned = raw.replace(/[^a-zA-Z0-9_\-/]/g, "_").replace(/\/+/g, "/").replace(/^\/|\/$/g, "");
  return cleaned.length > 0 ? cleaned.slice(0, 120) : fallback;
}

async function sha1Hex(input: string): Promise<string> {
  const bytes = new TextEncoder().encode(input);
  const hashBuffer = await crypto.subtle.digest("SHA-1", bytes);
  return Array.from(new Uint8Array(hashBuffer))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function extractCloudinaryAsset(url: string, cloudName: string): { resourceType: string; publicId: string } | null {
  const regex = new RegExp(`^https://res\\.cloudinary\\.com/${cloudName}/(image|video|raw)/upload/(?:v\\d+/)?(.+)$`);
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
    return new Response(JSON.stringify({ error: "Method not allowed" }), {
      status: 405,
      headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
    });
  }

  const cloudName = Deno.env.get("CLOUDINARY_CLOUD_NAME")?.trim();
  const apiKey = Deno.env.get("CLOUDINARY_API_KEY")?.trim();
  const apiSecret = Deno.env.get("CLOUDINARY_API_SECRET")?.trim();

  if (!cloudName || !apiKey || !apiSecret) {
    return new Response(
      JSON.stringify({ error: "Cloudinary credentials not configured", configured: false }),
      { status: 503, headers: { ...CORS_HEADERS, "Content-Type": "application/json" } },
    );
  }

  try {
    const body = await req.json().catch(() => ({}));
    const action = typeof body?.action === "string" ? body.action : "sign";

    // 1. Delete replaced asset (e.g. old user avatar when DP changes)
    if (action === "delete") {
      const targetUrl = typeof body?.url === "string" ? body.url : "";
      const deleted = await destroyCloudinaryUrl(targetUrl, cloudName, apiKey, apiSecret);
      return new Response(
        JSON.stringify({ deleted }),
        { status: 200, headers: { ...CORS_HEADERS, "Content-Type": "application/json" } },
      );
    }

    // 2. Purge expired announcements (> 15 days old) and delete their Cloudinary photos/videos
    if (action === "purge_expired") {
      const sbUrl = Deno.env.get("SUPABASE_URL")?.trim();
      const sbService = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")?.trim();
      if (!sbUrl || !sbService) {
        return new Response(
          JSON.stringify({ purged: 0 }),
          { status: 200, headers: { ...CORS_HEADERS, "Content-Type": "application/json" } },
        );
      }
      const admin = createClient(sbUrl, sbService);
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
      return new Response(
        JSON.stringify({ purged: deletedCount }),
        { status: 200, headers: { ...CORS_HEADERS, "Content-Type": "application/json" } },
      );
    }

    // 3. Default: Sign a direct Cloudinary upload
    const rawFolder = typeof body?.folder === "string" ? body.folder : "azan_finder/misc";
    const rawPublicId = typeof body?.publicId === "string" ? body.publicId : `item_${crypto.randomUUID().slice(0, 10)}`;
    const rawType = typeof body?.resourceType === "string" ? body.resourceType : "image";

    const folder = sanitizeSegment(rawFolder, "azan_finder/misc");
    const safeFolder = folder.startsWith("azan_finder") ? folder : `azan_finder/${folder}`;
    const publicId = sanitizeSegment(rawPublicId, `item_${crypto.randomUUID().slice(0, 10)}`).replace(/\//g, "_");
    const resourceType = ["image", "video", "raw", "auto"].includes(rawType) ? rawType : "image";

    const timestamp = Math.floor(Date.now() / 1000);
    const toSign = `folder=${safeFolder}&public_id=${publicId}&timestamp=${timestamp}${apiSecret}`;
    const signature = await sha1Hex(toSign);

    return new Response(
      JSON.stringify({
        configured: true,
        cloudName,
        apiKey,
        timestamp,
        signature,
        folder: safeFolder,
        publicId,
        resourceType,
        uploadUrl: `https://api.cloudinary.com/v1_1/${cloudName}/${resourceType}/upload`,
      }),
      {
        status: 200,
        headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
      },
    );
  } catch (err) {
    return new Response(
      JSON.stringify({ error: err instanceof Error ? err.message : "Failed to process media request" }),
      { status: 400, headers: { ...CORS_HEADERS, "Content-Type": "application/json" } },
    );
  }
});
