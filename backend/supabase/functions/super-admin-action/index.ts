import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) return new Response(JSON.stringify({ error: "Unauthorized" }), { status: 401, headers: corsHeaders });

    const userClient = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_ANON_KEY")!,
      { global: { headers: { Authorization: authHeader } } },
    );
    const { data: { user } } = await userClient.auth.getUser();
    if (!user) return new Response(JSON.stringify({ error: "Unauthorized" }), { status: 401, headers: corsHeaders });

    const serviceClient = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    );

    const { data: actor } = await serviceClient.from("users").select("role, is_suspended").eq("uid", user.id).single();
    if (actor?.role !== "super_admin" || actor?.is_suspended) {
      return new Response(JSON.stringify({ error: "Super Admin required" }), { status: 403, headers: corsHeaders });
    }

    const { action, target_id, decision } = await req.json();
    if (action === "verify_masjid") {
      const { data: masjid } = await serviceClient.from("masjids").select("primary_admin_uid, google_place_id").eq("masjid_id", target_id).single();
      await serviceClient.from("masjids").update({ verification_status: decision, updated_at: new Date().toISOString() }).eq("masjid_id", target_id);
      if (decision === "verified" && masjid?.primary_admin_uid) {
        await serviceClient.from("masjid_admins").upsert({ masjid_id: target_id, uid: masjid.primary_admin_uid, admin_role: "owner", added_by_uid: user.id, is_active: true });
        await serviceClient.from("users").update({ role: "mosque_admin" }).eq("uid", masjid.primary_admin_uid).eq("role", "user");
      }
    } else if (action === "verify_organization") {
      await serviceClient.from("organizations").update({ verification_status: decision, updated_at: new Date().toISOString() }).eq("organization_id", target_id);
    } else if (action === "resolve_duplicate") {
      await serviceClient.from("duplicate_candidates").update({ status: decision }).eq("candidate_id", target_id);
    }

    await serviceClient.from("audit_logs").insert({
      log_id: `audit_sa_${target_id}_${Date.now()}`,
      actor_uid: user.id,
      actor_role: "super_admin",
      action: `${action}_${decision}`.toUpperCase(),
      target_type: action,
      target_id,
      metadata: {},
    });

    return new Response(JSON.stringify({ ok: true }), {
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (err) {
    return new Response(JSON.stringify({ error: String(err) }), {
      status: 400,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
