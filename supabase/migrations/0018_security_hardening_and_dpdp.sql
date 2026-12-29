-- Migration 0018: Security Audit Hardening, IDOR/Mass-Assignment Fixes,
-- Storage MIME/Size Enforcement, PII Masking in Search RPC, and Comment Rate Limits.

-- 1. Fix IDOR bug in user_followed_masjids INSERT policy (was m.masjid_id = m.masjid_id)
DROP POLICY IF EXISTS followed_masjids_insert ON public.user_followed_masjids;
CREATE POLICY followed_masjids_insert
  ON public.user_followed_masjids
  FOR INSERT
  TO authenticated
  WITH CHECK (
    ((SELECT auth.uid()) = uid)
    AND EXISTS (
      SELECT 1
      FROM public.masjids m
      WHERE m.masjid_id = user_followed_masjids.masjid_id
        AND m.verification_status = 'verified'
    )
  );

-- 2. Fix submitted_by_uid spoofing in organizations INSERT policy
DROP POLICY IF EXISTS orgs_insert_pending ON public.organizations;
CREATE POLICY orgs_insert_pending
  ON public.organizations
  FOR INSERT
  TO authenticated
  WITH CHECK (
    (submitted_by_uid = (SELECT auth.uid()))
    AND (verification_status = 'pending')
  );

-- 3. Prevent secondary masjid admins from reassigning primary_admin_uid (mass assignment)
DROP POLICY IF EXISTS masjids_update_admin_or_super ON public.masjids;
CREATE POLICY masjids_update_admin_or_super
  ON public.masjids
  FOR UPDATE
  TO authenticated
  USING (private.is_masjid_admin(masjid_id) OR private.is_super_admin())
  WITH CHECK (
    private.is_super_admin()
    OR (
      private.is_masjid_admin(masjid_id)
      AND verification_status = (
        SELECT m.verification_status
        FROM public.masjids m
        WHERE m.masjid_id = masjids.masjid_id
      )
      AND primary_admin_uid = (
        SELECT m.primary_admin_uid
        FROM public.masjids m
        WHERE m.masjid_id = masjids.masjid_id
      )
    )
  );

-- 4. Strip personal contact PII (contact_phone, contact_name) from public discovery RPC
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
    (to_jsonb(m.*) - 'contact_phone' - 'contact_name') AS masjid,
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

-- 5. Enforce strict MIME types & max file sizes on all storage buckets (no SVG/HTML/JS executables)
UPDATE storage.buckets
SET public = true,
    file_size_limit = 52428800,
    allowed_mime_types = ARRAY[
      'application/pdf',
      'image/jpeg',
      'image/png',
      'image/webp'
    ]
WHERE id = 'hadith-books';

UPDATE storage.buckets
SET public = true,
    file_size_limit = 15728640,
    allowed_mime_types = ARRAY[
      'audio/mpeg',
      'audio/mp4',
      'audio/wav',
      'audio/ogg',
      'audio/aac',
      'image/jpeg',
      'image/png',
      'image/webp'
    ]
WHERE id = 'alert-media';

UPDATE storage.buckets
SET public = true,
    file_size_limit = 10485760,
    allowed_mime_types = ARRAY[
      'image/jpeg',
      'image/png',
      'image/webp'
    ]
WHERE id = 'quran-pages';

-- 6. Server-side per-user comment flood guard (max 30 comments per hour)
CREATE OR REPLACE FUNCTION public.enforce_comment_rate_limit()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_count integer;
BEGIN
  IF NEW.uid IS NULL THEN
    RETURN NEW;
  END IF;
  SELECT COUNT(*) INTO v_count
  FROM public.announcement_comments
  WHERE uid = NEW.uid
    AND created_at > now() - interval '1 hour';
  IF v_count >= 30 THEN
    RAISE EXCEPTION 'Comment rate limit reached. Please wait a few minutes before posting again.';
  END IF;
  RETURN NEW;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.enforce_comment_rate_limit() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_announcement_comments_rate_limit ON public.announcement_comments;
CREATE TRIGGER trg_announcement_comments_rate_limit
  BEFORE INSERT ON public.announcement_comments
  FOR EACH ROW
  EXECUTE FUNCTION public.enforce_comment_rate_limit();
