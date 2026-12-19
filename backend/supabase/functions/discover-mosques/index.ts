import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

function haversineMeters(lat1: number, lon1: number, lat2: number, lon2: number): number {
  const R = 6371000;
  const toRad = (d: number) => (d * Math.PI) / 180;
  const dLat = toRad(lat2 - lat1);
  const dLon = toRad(lon2 - lon1);
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLon / 2) ** 2;
  return 2 * R * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

const GENERIC = new Set(["masjid", "mosque", "masjeed", "jamia", "jama", "jame", "markaz", "eidgah"]);
function normalize(s: string) {
  return s.toLowerCase().replace(/[^a-z0-9\s]/g, " ").replace(/\s+/g, " ").trim();
}
function nameSimilarity(a: string, b: string): number {
  const na = normalize(a), nb = normalize(b);
  if (!na || !nb) return 0;
  if (na === nb) return 1;
  const ta = na.split(" ").filter((t) => t && !GENERIC.has(t));
  const tb = nb.split(" ").filter((t) => t && !GENERIC.has(t));
  const sa = new Set(ta.length ? ta : na.split(" "));
  const sb = new Set(tb.length ? tb : nb.split(" "));
  let inter = 0;
  for (const x of sa) if (sb.has(x)) inter++;
  const union = new Set([...sa, ...sb]).size;
  return union ? inter / union : 0;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  try {
    const { query = "", latitude = 25.611, longitude = 85.157 } = await req.json();
    const supabase = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_ANON_KEY")!,
    );

    const { data: masjids } = await supabase
      .from("masjids")
      .select("*, prayer_timings(*)")
      .eq("verification_status", "verified")
      .limit(100);

    const { data: extLinks } = await supabase
      .from("masjid_external_places")
      .select("google_place_id, masjid_id");

    const extMap = new Map<string, string>();
    for (const row of extLinks ?? []) extMap.set(row.google_place_id, row.masjid_id);

    const qLower = String(query).trim().toLowerCase();
    const verifiedList = (masjids ?? []).filter((m) =>
      !qLower ||
      m.name_normalized.includes(qLower) ||
      String(m.locality ?? "").toLowerCase().includes(qLower) ||
      String(m.city ?? "").toLowerCase().includes(qLower)
    );

    // Free OpenStreetMap Overpass query (no paid API key required)
    let externalPlaces: Array<{ externalId: string; name: string; address: string; lat: number; lng: number }> = [];
    let externalUnavailable = false;
    try {
      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), 3500);
      const overpassQuery = `[out:json][timeout:4];(node["amenity"="place_of_worship"]["religion"="muslim"](around:4000,${latitude},${longitude});way["amenity"="place_of_worship"]["religion"="muslim"](around:4000,${latitude},${longitude}););out center 25;`;
      const osmRes = await fetch("https://overpass-api.de/api/interpreter", {
        method: "POST",
        body: `data=${encodeURIComponent(overpassQuery)}`,
        headers: { "Content-Type": "application/x-www-form-urlencoded" },
        signal: controller.signal,
      });
      clearTimeout(timer);
      if (osmRes.ok) {
        const osmJson = await osmRes.json();
        externalPlaces = (osmJson.elements ?? [])
          .map((el: Record<string, unknown>) => {
            const tags = (el.tags as Record<string, string> | undefined) ?? {};
            const center = el.center as { lat: number; lon: number } | undefined;
            const lat = Number(el.lat ?? center?.lat ?? 0);
            const lng = Number(el.lon ?? center?.lon ?? 0);
            const name = tags.name || tags["name:en"] || "Local Masjid";
            const address = tags["addr:full"] || tags["addr:street"] || tags["addr:city"] || "OpenStreetMap Location";
            return { externalId: `osm_${el.type}_${el.id}`, name, address, lat, lng };
          })
          .filter((p: { lat: number; lng: number; name: string; address: string }) =>
            p.lat !== 0 && (!qLower || p.name.toLowerCase().includes(qLower) || p.address.toLowerCase().includes(qLower))
          );
      } else {
        externalUnavailable = true;
      }
    } catch {
      externalUnavailable = true;
    }

    const items = verifiedList.map((m) => ({
      id: m.masjid_id,
      isVerified: true,
      canonicalMasjidId: m.masjid_id,
      googlePlaceId: m.google_place_id,
      name: m.name,
      address: m.address,
      latitude: m.latitude,
      longitude: m.longitude,
      distanceMeters: haversineMeters(latitude, longitude, m.latitude, m.longitude),
      masjid: m,
    }));

    const verifiedIds = new Set(verifiedList.map((m) => m.masjid_id));
    for (const p of externalPlaces) {
      const mapped = extMap.get(p.externalId);
      if (mapped && verifiedIds.has(mapped)) continue;
      const isDup = verifiedList.some((m) => {
        const dist = haversineMeters(m.latitude, m.longitude, p.lat, p.lng);
        return dist <= 80 && nameSimilarity(m.name, p.name) >= 0.72;
      });
      if (!isDup) {
        items.push({
          id: p.externalId,
          isVerified: false,
          canonicalMasjidId: null,
          googlePlaceId: p.externalId,
          name: p.name,
          address: p.address,
          latitude: p.lat,
          longitude: p.lng,
          distanceMeters: haversineMeters(latitude, longitude, p.lat, p.lng),
          masjid: null,
        });
      }
    }

    items.sort((a, b) => a.distanceMeters - b.distanceMeters);
    return new Response(
      JSON.stringify({ items, externalUnavailable }),
      { headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  } catch (err) {
    return new Response(JSON.stringify({ error: String(err) }), {
      status: 400,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
