import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

function parseHHmm(val: string): number {
  const m = /^([01]\d|2[0-3]):([0-5]\d)$/.exec(val.trim());
  if (!m) throw new Error(`Invalid time "${val}". Expected HH:mm.`);
  return Number(m[1]) * 60 + Number(m[2]);
}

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

    const body = await req.json();
    const { masjid_id, confirm_unusual_change = false, change_summary, ...timings } = body;

    const { data: userProfile } = await serviceClient.from("users").select("role, is_suspended").eq("uid", user.id).single();
    if (userProfile?.is_suspended) return new Response(JSON.stringify({ error: "Account suspended" }), { status: 403, headers: corsHeaders });

    const { data: masjid } = await serviceClient.from("masjids").select("*").eq("masjid_id", masjid_id).single();
    if (!masjid) return new Response(JSON.stringify({ error: "Masjid not found" }), { status: 404, headers: corsHeaders });
    if (masjid.verification_status === "suspended") return new Response(JSON.stringify({ error: "Suspended masjid" }), { status: 403, headers: corsHeaders });

    const { data: adminRow } = await serviceClient
      .from("masjid_admins")
      .select("is_active")
      .eq("masjid_id", masjid_id)
      .eq("uid", user.id)
      .maybeSingle();

    const isAllowed = userProfile?.role === "super_admin" || masjid.primary_admin_uid === user.id || adminRow?.is_active === true;
    if (!isAllowed) return new Response(JSON.stringify({ error: "Permission denied" }), { status: 403, headers: corsHeaders });

    const pairs = [
      ["fajr_adhan", "fajr_jamaat", "Fajr"],
      ["dhuhr_adhan", "dhuhr_jamaat", "Dhuhr"],
      ["asr_adhan", "asr_jamaat", "Asr"],
      ["maghrib_adhan", "maghrib_jamaat", "Maghrib"],
      ["isha_adhan", "isha_jamaat", "Isha"],
      ["jumuah_adhan", "jumuah_jamaat", "Jumu'ah"],
    ];
    for (const [a, j, label] of pairs) {
      if (parseHHmm(timings[j]) < parseHHmm(timings[a])) {
        return new Response(JSON.stringify({ error: `${label} Jamaat cannot be earlier than Adhan` }), { status: 400, headers: corsHeaders });
      }
    }

    const { data: prev } = await serviceClient.from("prayer_timings").select("*").eq("masjid_id", masjid_id).maybeSingle();
    if (prev && !confirm_unusual_change) {
      for (const [, j, label] of pairs) {
        if (Math.abs(parseHHmm(timings[j]) - parseHHmm(prev[j])) > 45) {
          return new Response(JSON.stringify({ error: `Unusual shift in ${label} Jamaat (>45 min). Confirm required.` }), { status: 400, headers: corsHeaders });
        }
      }
    }

    const nextVersion = (prev?.version ?? 0) + 1;
    const nextRow = {
      masjid_id,
      timezone: timings.timezone ?? "Asia/Kolkata",
      fajr_adhan: timings.fajr_adhan,
      fajr_jamaat: timings.fajr_jamaat,
      dhuhr_adhan: timings.dhuhr_adhan,
      dhuhr_jamaat: timings.dhuhr_jamaat,
      asr_adhan: timings.asr_adhan,
      asr_jamaat: timings.asr_jamaat,
      maghrib_adhan: timings.maghrib_adhan,
      maghrib_jamaat: timings.maghrib_jamaat,
      isha_adhan: timings.isha_adhan,
      isha_jamaat: timings.isha_jamaat,
      jumuah_adhan: timings.jumuah_adhan,
      jumuah_jamaat: timings.jumuah_jamaat,
      schedule_type: timings.schedule_type ?? "regular",
      version: nextVersion,
      updated_by_uid: user.id,
      updated_at: new Date().toISOString(),
    };

    await serviceClient.from("prayer_timings").upsert(nextRow);
    await serviceClient.from("timetable_history").insert({
      history_id: `${masjid_id}_v${nextVersion}`,
      masjid_id,
      version: nextVersion,
      previous_timings: prev,
      new_timings: nextRow,
      change_summary: change_summary ?? `Timetable v${nextVersion} published`,
      changed_by_uid: user.id,
    });
    await serviceClient.from("audit_logs").insert({
      log_id: `audit_tt_${masjid_id}_${Date.now()}`,
      actor_uid: user.id,
      actor_role: userProfile?.role ?? "mosque_admin",
      action: "TIMETABLE_UPDATED",
      target_type: "prayer_timings",
      target_id: masjid_id,
      metadata: { version: nextVersion },
    });

    return new Response(JSON.stringify({ timings: nextRow }), {
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (err) {
    return new Response(JSON.stringify({ error: String(err) }), {
      status: 400,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
