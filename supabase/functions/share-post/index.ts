import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

const APK_DOWNLOAD_URL = "https://github.com/intekhab121/azan-finder/releases/latest";
const WEBSITE_BASE_URL = "https://intekhab121.github.io/azan-finder/";
const PKG_ID = "com.smartmasjid.smart_masjid_network";

function escapeHtml(raw: string): string {
  return raw
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

Deno.serve(async (req: Request) => {
  const reqUrl = new URL(req.url);
  const rawId = (reqUrl.searchParams.get("id") ?? "").trim();
  const postId = rawId.replace(/[^a-zA-Z0-9_\-]/g, "").slice(0, 80);

  let sourceName = "Majlis • Ummah";
  let category = "COMMUNITY NOTICE";
  let message =
    "Open this Masjid / Foundation update inside the Majlis app. If not installed yet, download Majlis first and tap Open in App.";
  let mediaPreview = "";

  const sbUrl = Deno.env.get("SUPABASE_URL")?.trim();
  const sbAnon = Deno.env.get("SUPABASE_ANON_KEY")?.trim();

  if (postId && sbUrl && sbAnon) {
    try {
      const client = createClient(sbUrl, sbAnon);
      const { data } = await client
        .from("announcements")
        .select("announcement_id, source_name, category, title, description, media_urls")
        .eq("announcement_id", postId)
        .eq("status", "active")
        .maybeSingle();

      if (data) {
        sourceName = String(data.source_name || sourceName);
        category = String(data.category || "community").toUpperCase();
        const desc = String(data.description || "").trim();
        const title = String(data.title || "").trim();
        message = desc || title || message;
        const urls = Array.isArray(data.media_urls) ? data.media_urls : [];
        const imgUrl = urls.find(
          (u) => typeof u === "string" && /\.(jpg|jpeg|png|webp)(\?|$)/i.test(u),
        );
        if (typeof imgUrl === "string") {
          mediaPreview = imgUrl;
        }
      }
    } catch (_) {
      // Render safe fallback preview card
    }
  }

  const safeTitle = escapeHtml(sourceName);
  const safeCategory = escapeHtml(category);
  const safeBody = escapeHtml(message).replace(/\n/g, "<br/>");
  const safeMetaDesc = escapeHtml(message.slice(0, 160));
  const safeId = escapeHtml(postId);
  const deepLinkScheme = `majlis://post/${encodeURIComponent(postId)}`;
  const websiteFallbackUrl = postId
    ? `${WEBSITE_BASE_URL}?post=${encodeURIComponent(postId)}`
    : WEBSITE_BASE_URL;
  const androidIntentUrl =
    `intent://post/${encodeURIComponent(postId)}#Intent;scheme=majlis;package=${PKG_ID};S.browser_fallback_url=${encodeURIComponent(websiteFallbackUrl)};end`;

  const html = `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>${safeTitle} — Majlis</title>
  <meta property="og:title" content="${safeTitle} (${safeCategory})" />
  <meta property="og:description" content="${safeMetaDesc}" />
  <meta property="og:type" content="article" />
  ${mediaPreview ? `<meta property="og:image" content="${escapeHtml(mediaPreview)}" />` : ""}
  <style>
    body { margin:0; font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; background:#F6F3EB; color:#10251C; }
    .topbar { position:sticky; top:0; z-index:20; background:rgba(255,255,255,.96); border-bottom:1px solid #E3DDD0; padding:10px 16px; display:flex; align-items:center; justify-content:space-between; }
    .topbar-brand { font-weight:800; color:#062C1E; font-size:15px; text-decoration:none; }
    .topbar-btn { background:#0B4630; color:#fff; text-decoration:none; font-size:12.5px; font-weight:700; padding:7px 14px; border-radius:99px; }
    .wrap { max-width:500px; margin:20px auto; padding:0 14px 28px; }
    .card { background:#fff; border-radius:22px; overflow:hidden; border:1px solid #E3DDD0; box-shadow:0 12px 30px rgba(7,49,33,.10); }
    .hdr { background:linear-gradient(135deg,#0C4A33,#062C1E); color:#fff; padding:22px 20px; }
    .badge { display:inline-block; background:rgba(243,200,106,.2); color:#F6DF9E; border:1px solid rgba(243,200,106,.45); padding:4px 10px; border-radius:99px; font-size:11px; font-weight:700; letter-spacing:.4px; }
    .hdr h1 { margin:10px 0 4px; font-size:20px; line-height:1.25; }
    .sub { color:#C8DFD1; font-size:12.5px; margin:0; }
    .body { padding:18px 20px 22px; font-size:15px; line-height:1.55; }
    .img { width:100%; max-height:290px; object-fit:contain; background:#EDF5EF; display:block; border-radius:14px; margin-bottom:14px; }
    .btn { display:block; text-align:center; text-decoration:none; font-weight:700; border-radius:14px; padding:13px 16px; margin-top:10px; font-size:14.5px; }
    .btn-primary { background:#0B4630; color:#fff; }
    .btn-download { background:#F5EFE0; color:#0B4630; border:1.5px solid #D9C38F; }
    .btn-web { background:transparent; color:#0B4630; border:1px solid #C9D9CF; font-size:13px; padding:10px 14px; }
    .hint { font-size:12px; color:#5A6B62; text-align:center; margin-top:12px; line-height:1.45; }
  </style>
</head>
<body>
  <div class="topbar">
    <a class="topbar-brand" href="${websiteFallbackUrl}">&#9790; Majlis</a>
    <a class="topbar-btn" href="${APK_DOWNLOAD_URL}">Get App</a>
  </div>
  <div class="wrap">
    <div class="card">
      <div class="hdr">
        <span class="badge">${safeCategory}</span>
        <h1>${safeTitle}</h1>
        <p class="sub">Shared from Majlis</p>
      </div>
      <div class="body">
        ${mediaPreview ? `<img class="img" src="${escapeHtml(mediaPreview)}" alt="Announcement media" />` : ""}
        <div>${safeBody}</div>
        <a class="btn btn-primary" href="${androidIntentUrl}">Open in Majlis App</a>
        <a class="btn btn-download" href="${APK_DOWNLOAD_URL}">Get Majlis App (Free APK)</a>
        <a class="btn btn-web" href="${websiteFallbackUrl}">Visit Majlis Website</a>
        <p class="hint">
          App install nahi hai? Pehle <strong>Get Majlis App</strong> se download karein, phir dobara kholne par post seedhe app mein open hogi.${safeId ? "" : ""}
        </p>
      </div>
    </div>
  </div>
  <script>
    (function () {
      if (!"${safeId}") return;
      if (/Android/i.test(navigator.userAgent || "")) {
        setTimeout(function () { window.location.href = "${deepLinkScheme}"; }, 250);
      }
    })();
  </script>
</body>
</html>`;

  return new Response(html, {
    status: 200,
    headers: {
      "Content-Type": "text/html; charset=utf-8",
      "Cache-Control": "public, max-age=120",
    },
  });
});
