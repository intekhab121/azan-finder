import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function jsonResp(payload: Record<string, unknown>, status = 200): Response {
  return new Response(JSON.stringify(payload), {
    status,
    headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
  });
}

function base64UrlEncode(input: Uint8Array | string): string {
  const bytes = typeof input === "string" ? new TextEncoder().encode(input) : input;
  let binary = "";
  for (let i = 0; i < bytes.length; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function pemToArrayBuffer(pem: string): ArrayBuffer {
  const cleaned = pem
    .replace(/-----BEGIN PRIVATE KEY-----/g, "")
    .replace(/-----END PRIVATE KEY-----/g, "")
    .replace(/\s+/g, "");
  const binary = atob(cleaned);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes.buffer;
}

async function getGoogleAccessToken(sa: {
  client_email: string;
  private_key: string;
}): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = base64UrlEncode(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claim = base64UrlEncode(
    JSON.stringify({
      iss: sa.client_email,
      scope: "https://www.googleapis.com/auth/firebase.messaging",
      aud: "https://oauth2.googleapis.com/token",
      iat: now,
      exp: now + 3600,
    }),
  );
  const unsigned = `${header}.${claim}`;
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToArrayBuffer(sa.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sigBuf = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(unsigned),
  );
  const assertion = `${unsigned}.${base64UrlEncode(new Uint8Array(sigBuf))}`;

  const tokenRes = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  if (!tokenRes.ok) {
    throw new Error(`Google OAuth failed (${tokenRes.status})`);
  }
  const tokenJson = await tokenRes.json();
  return String(tokenJson.access_token ?? "");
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
    return jsonResp({ error: "Invalid session" }, 401);
  }

  const saRaw = Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON")?.trim();
  if (!saRaw) {
    return jsonResp({ sent: 0, configured: false });
  }

  try {
    const sa = JSON.parse(saRaw);
    const projectId = String(sa.project_id ?? "").trim();
    if (!projectId || !sa.client_email || !sa.private_key) {
      return jsonResp({ sent: 0, configured: false });
    }

    const body = await req.json().catch(() => ({}));
    const sourceType = typeof body?.sourceType === "string" ? body.sourceType : "";
    const sourceId = typeof body?.sourceId === "string" ? body.sourceId.trim() : "";
    const announcementId =
      typeof body?.announcementId === "string" ? body.announcementId.trim() : "";
    const title =
      typeof body?.title === "string" ? body.title.trim().slice(0, 120) : "Majlis Notice";
    const messageBody =
      typeof body?.body === "string" ? body.body.trim().slice(0, 320) : "";

    if (
      !messageBody ||
      !["masjid", "organization", "platform", "academic"].includes(sourceType) ||
      ((sourceType === "masjid" || sourceType === "organization") && !sourceId)
    ) {
      return jsonResp({ error: "Invalid push payload" }, 400);
    }

    // Verify caller authorization
    const { data: callerProfile } = await admin
      .from("users")
      .select("role, is_suspended")
      .eq("uid", caller.id)
      .maybeSingle();
    if (callerProfile?.is_suspended === true) {
      return jsonResp({ error: "Account suspended" }, 403);
    }

    const isSuperAdmin = callerProfile?.role === "super_admin";
    let authorized = isSuperAdmin;

    if (sourceType === "platform" || sourceType === "academic") {
      // Global broadcasts & Academic updates are strictly Super-Admin only
      authorized = isSuperAdmin;
    } else if (!authorized && sourceType === "masjid") {
      const { data: mOwn } = await admin
        .from("masjids")
        .select("masjid_id")
        .eq("masjid_id", sourceId)
        .eq("primary_admin_uid", caller.id)
        .maybeSingle();
      const { data: mAdm } = await admin
        .from("masjid_admins")
        .select("uid")
        .eq("masjid_id", sourceId)
        .eq("uid", caller.id)
        .eq("is_active", true)
        .maybeSingle();
      authorized = Boolean(mOwn || mAdm);
    } else if (!authorized && sourceType === "organization") {
      const { data: oAdm } = await admin
        .from("organization_admins")
        .select("uid")
        .eq("organization_id", sourceId)
        .eq("uid", caller.id)
        .eq("is_active", true)
        .maybeSingle();
      authorized = Boolean(oAdm);
    }
    if (!authorized) {
      return jsonResp({ error: "Forbidden: insufficient privileges" }, 403);
    }

    // Collect target UIDs
    const uidSet = new Set<string>();
    if (sourceType === "platform" || sourceType === "academic") {
      const { data: allToks } = await admin
        .from("user_fcm_tokens")
        .select("uid")
        .limit(2000);
      for (const r of allToks ?? []) uidSet.add(String(r.uid));
    } else if (sourceType === "masjid") {
      const { data: fol } = await admin
        .from("user_followed_masjids")
        .select("uid")
        .eq("masjid_id", sourceId)
        .limit(1000);
      for (const r of fol ?? []) uidSet.add(String(r.uid));
      const { data: act } = await admin
        .from("user_active_prayer_masjid")
        .select("uid")
        .eq("active_masjid_id", sourceId)
        .limit(1000);
      for (const r of act ?? []) uidSet.add(String(r.uid));
    } else {
      const { data: ofol } = await admin
        .from("organization_followers")
        .select("uid")
        .eq("organization_id", sourceId)
        .limit(1000);
      for (const r of ofol ?? []) uidSet.add(String(r.uid));
    }

    if (uidSet.size === 0) {
      return jsonResp({ sent: 0, configured: true });
    }

    const uids = Array.from(uidSet);
    const prefCol =
      sourceType === "masjid"
        ? "mosque_announcements_enabled"
        : sourceType === "organization"
          ? "foundation_announcements_enabled"
          : "general_notifications_enabled";
    const { data: prefRows } = await admin
      .from("notification_preferences")
      .select(`uid, ${prefCol}`)
      .in("uid", uids);

    const optedOut = new Set<string>();
    for (const r of prefRows ?? []) {
      if (r[prefCol] === false) optedOut.add(String(r.uid));
    }
    const targetUids = uids.filter((u) => !optedOut.has(u));
    if (targetUids.length === 0) {
      return jsonResp({ sent: 0, configured: true });
    }

    const { data: tokenRows } = await admin
      .from("user_fcm_tokens")
      .select("token")
      .in("uid", targetUids)
      .limit(2000);

    const tokens = Array.from(
      new Set((tokenRows ?? []).map((r) => String(r.token)).filter(Boolean)),
    );
    if (tokens.length === 0) {
      return jsonResp({ sent: 0, configured: true });
    }

    const accessToken = await getGoogleAccessToken(sa);
    const fcmEndpoint = `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`;
    const routeTarget = sourceType === "academic" ? "academic" : "ummah";

    let sent = 0;
    const invalidTokens: string[] = [];

    for (const devToken of tokens) {
      const fcmRes = await fetch(fcmEndpoint, {
        method: "POST",
        headers: {
          Authorization: `Bearer ${accessToken}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          message: {
            token: devToken,
            notification: {
              title,
              body: messageBody,
            },
            data: {
              announcementId,
              sourceType,
              sourceId,
              routeTarget,
            },
            android: {
              priority: "high",
              notification: {
                channel_id: "smart_masjid_alerts",
                sound: "default",
              },
            },
          },
        }),
      });
      if (fcmRes.ok) {
        sent++;
      } else {
        const errBody = await fcmRes.text().catch(() => "");
        if (errBody.includes("UNREGISTERED") || errBody.includes("INVALID_ARGUMENT")) {
          invalidTokens.push(devToken);
        }
      }
    }

    if (invalidTokens.length > 0) {
      await admin.from("user_fcm_tokens").delete().in("token", invalidTokens);
    }

    return jsonResp({ sent, totalTargets: tokens.length, configured: true });
  } catch (err) {
    return jsonResp(
      { error: err instanceof Error ? err.message : "Failed to send push" },
      400,
    );
  }
});
