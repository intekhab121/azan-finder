-- Migration 0012: Storage owner RLS & size/MIME caps, spatial masjid search RPC,
-- single-query followed masjids RPC, backend OSM tile cache, and Skills Learning tables.

-- 1. Lock masjid-media storage bucket to owner/Super Admin for UPDATE/DELETE & set 50MB/media MIME caps
UPDATE storage.buckets
SET public = true,
    file_size_limit = 52428800,
    allowed_mime_types = ARRAY[
      'image/jpeg',
      'image/png',
      'image/webp',
      'image/gif',
      'video/mp4',
      'video/quicktime',
      'video/webm'
    ]
WHERE id = 'masjid-media';

DROP POLICY IF EXISTS masjid_media_auth_all ON storage.objects;
DROP POLICY IF EXISTS masjid_media_public_read ON storage.objects;
DROP POLICY IF EXISTS masjid_media_auth_insert ON storage.objects;
DROP POLICY IF EXISTS masjid_media_owner_update ON storage.objects;
DROP POLICY IF EXISTS masjid_media_owner_delete ON storage.objects;

CREATE POLICY masjid_media_public_read
  ON storage.objects FOR SELECT
  USING (bucket_id = 'masjid-media');

CREATE POLICY masjid_media_auth_insert
  ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (bucket_id = 'masjid-media');

CREATE POLICY masjid_media_owner_update
  ON storage.objects FOR UPDATE
  TO authenticated
  USING (
    bucket_id = 'masjid-media'
    AND (owner = auth.uid() OR private.is_super_admin())
  )
  WITH CHECK (
    bucket_id = 'masjid-media'
    AND (owner = auth.uid() OR private.is_super_admin())
  );

CREATE POLICY masjid_media_owner_delete
  ON storage.objects FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'masjid-media'
    AND (owner = auth.uid() OR private.is_super_admin())
  );

-- 2. Spatial index + Nearby Masjid Search RPC (supports 100,000+ masjids cleanly)
CREATE INDEX IF NOT EXISTS idx_masjids_verified_coords
  ON public.masjids (verification_status, latitude, longitude);

CREATE OR REPLACE FUNCTION public.search_masjids_near(
  p_lat double precision,
  p_lng double precision,
  p_radius_km double precision DEFAULT 50.0,
  p_query text DEFAULT '',
  p_limit integer DEFAULT 60,
  p_offset integer DEFAULT 0
)
RETURNS TABLE (
  masjid jsonb,
  timings jsonb,
  distance_km double precision
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_lat_delta double precision := GREATEST(0.05, p_radius_km / 111.0);
  v_lng_delta double precision := GREATEST(0.05, p_radius_km / (111.0 * GREATEST(0.2, cos(radians(p_lat)))));
  v_q text := lower(trim(coalesce(p_query, '')));
BEGIN
  RETURN QUERY
  SELECT
    to_jsonb(m.*) AS masjid,
    to_jsonb(pt.*) AS timings,
    (
      6371.0 * acos(
        LEAST(
          1.0,
          GREATEST(
            -1.0,
            cos(radians(p_lat)) * cos(radians(m.latitude)) *
            cos(radians(m.longitude) - radians(p_lng)) +
            sin(radians(p_lat)) * sin(radians(m.latitude))
          )
        )
      )
    ) AS distance_km
  FROM public.masjids m
  LEFT JOIN public.prayer_timings pt ON pt.masjid_id = m.masjid_id
  WHERE m.verification_status = 'verified'
    AND (
      v_q <> ''
      OR (
        m.latitude BETWEEN (p_lat - v_lat_delta) AND (p_lat + v_lat_delta)
        AND m.longitude BETWEEN (p_lng - v_lng_delta) AND (p_lng + v_lng_delta)
      )
    )
    AND (
      v_q = ''
      OR lower(m.name || ' ' || m.locality || ' ' || m.city || ' ' || m.address) LIKE ('%' || v_q || '%')
    )
  ORDER BY distance_km ASC
  LIMIT LEAST(GREATEST(p_limit, 1), 100)
  OFFSET GREATEST(p_offset, 0);
END;
$$;

REVOKE ALL ON FUNCTION public.search_masjids_near(double precision, double precision, double precision, text, integer, integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.search_masjids_near(double precision, double precision, double precision, text, integer, integer) TO anon, authenticated;

-- 3. Single-query Followed Masjids RPC (replaces N+1 loop)
CREATE OR REPLACE FUNCTION public.get_followed_masjids_batch(p_uid uuid)
RETURNS TABLE (
  masjid jsonb,
  timings jsonb
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    to_jsonb(m.*) AS masjid,
    to_jsonb(pt.*) AS timings
  FROM public.user_followed_masjids f
  JOIN public.masjids m ON m.masjid_id = f.masjid_id
  LEFT JOIN public.prayer_timings pt ON pt.masjid_id = m.masjid_id
  WHERE f.uid = p_uid
  ORDER BY f.followed_at DESC;
$$;

REVOKE ALL ON FUNCTION public.get_followed_masjids_batch(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_followed_masjids_batch(uuid) TO authenticated;

-- 4. Shared Backend OSM Discovery Tile Cache (prevents OpenStreetMap 429 rate-limits at 20K+ users)
CREATE TABLE IF NOT EXISTS public.osm_tile_cache (
  tile_key text PRIMARY KEY,
  places jsonb NOT NULL DEFAULT '[]'::jsonb,
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.osm_tile_cache ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS osm_tile_cache_read ON public.osm_tile_cache;
CREATE POLICY osm_tile_cache_read
  ON public.osm_tile_cache FOR SELECT
  USING (true);

CREATE OR REPLACE FUNCTION public.upsert_osm_tile_cache(
  p_tile_key text,
  p_places jsonb
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.osm_tile_cache (tile_key, places, updated_at)
  VALUES (p_tile_key, COALESCE(p_places, '[]'::jsonb), now())
  ON CONFLICT (tile_key) DO UPDATE
    SET places = EXCLUDED.places,
        updated_at = now();
END;
$$;

REVOKE ALL ON FUNCTION public.upsert_osm_tile_cache(text, jsonb) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.upsert_osm_tile_cache(text, jsonb) TO anon, authenticated;

-- 5. Skills Learning Categories & YouTube Video/Live Links
CREATE TABLE IF NOT EXISTS public.skills_categories (
  category_id text PRIMARY KEY,
  title text NOT NULL,
  subtitle text NOT NULL DEFAULT '',
  icon_key text NOT NULL DEFAULT 'code',
  sort_order integer NOT NULL DEFAULT 0,
  created_by_uid uuid REFERENCES public.users(uid) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.skills_videos (
  video_id text PRIMARY KEY,
  category_id text NOT NULL REFERENCES public.skills_categories(category_id) ON DELETE CASCADE,
  title text NOT NULL,
  youtube_url text NOT NULL,
  youtube_id text NOT NULL,
  duration_label text NOT NULL DEFAULT '',
  is_live boolean NOT NULL DEFAULT false,
  created_by_uid uuid REFERENCES public.users(uid) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_skills_videos_cat
  ON public.skills_videos (category_id, created_at DESC);

ALTER TABLE public.skills_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.skills_videos ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS skills_categories_public_read ON public.skills_categories;
CREATE POLICY skills_categories_public_read
  ON public.skills_categories FOR SELECT
  USING (true);

DROP POLICY IF EXISTS skills_categories_admin_write ON public.skills_categories;
CREATE POLICY skills_categories_admin_write
  ON public.skills_categories FOR ALL
  TO authenticated
  USING (private.is_super_admin())
  WITH CHECK (private.is_super_admin());

DROP POLICY IF EXISTS skills_videos_public_read ON public.skills_videos;
CREATE POLICY skills_videos_public_read
  ON public.skills_videos FOR SELECT
  USING (true);

DROP POLICY IF EXISTS skills_videos_admin_write ON public.skills_videos;
CREATE POLICY skills_videos_admin_write
  ON public.skills_videos FOR ALL
  TO authenticated
  USING (private.is_super_admin())
  WITH CHECK (private.is_super_admin());

-- Default Skills Categories matching the UI layout (Admins can add more anytime)
INSERT INTO public.skills_categories (category_id, title, subtitle, icon_key, sort_order)
VALUES
  ('skill_python', 'Python & Data Science', 'Coding, Pandas & Automation', 'python', 1),
  ('skill_web', 'Web Development (HTML, CSS, JS)', 'Frontend & Backend Sites', 'web', 2),
  ('skill_ai', 'AI / ML', 'Prompting, Agents & Models', 'ai', 3),
  ('skill_excel', 'Excel & Data Analysis', 'Sheets, Formulas & Dashboards', 'excel', 4),
  ('skill_design', 'Graphic Design & Video Editing', 'Canva, Posters & Reels', 'design', 5),
  ('skill_comm', 'Communication & English', 'Spoken English & Career Prep', 'comm', 6)
ON CONFLICT (category_id) DO NOTHING;
