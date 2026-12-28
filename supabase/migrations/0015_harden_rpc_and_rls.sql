-- Harden SECURITY DEFINER functions, revoke unnecessary anonymous RPC access,
-- protect user followed-masjid privacy, and optimize announcements DELETE RLS initplan.

CREATE OR REPLACE FUNCTION public.get_followed_masjids_batch(p_uid uuid)
RETURNS TABLE(masjid jsonb, timings jsonb)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NULL OR auth.uid() <> p_uid THEN
    RAISE EXCEPTION 'Access denied';
  END IF;
  RETURN QUERY
  SELECT
    to_jsonb(m.*) AS masjid,
    to_jsonb(pt.*) AS timings
  FROM public.user_followed_masjids f
  JOIN public.masjids m ON m.masjid_id = f.masjid_id
  LEFT JOIN public.prayer_timings pt ON pt.masjid_id = m.masjid_id
  WHERE f.uid = p_uid
  ORDER BY f.followed_at DESC;
END;
$$;

CREATE OR REPLACE FUNCTION public.upsert_osm_tile_cache(p_tile_key text, p_places jsonb)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF p_tile_key IS NULL OR length(p_tile_key) > 40 THEN
    RAISE EXCEPTION 'Invalid tile key';
  END IF;
  IF p_places IS NOT NULL AND (jsonb_typeof(p_places) <> 'array' OR jsonb_array_length(p_places) > 120) THEN
    RAISE EXCEPTION 'Invalid places payload';
  END IF;

  INSERT INTO public.osm_tile_cache (tile_key, places, updated_at)
  VALUES (p_tile_key, COALESCE(p_places, '[]'::jsonb), now())
  ON CONFLICT (tile_key) DO UPDATE
    SET places = EXCLUDED.places,
        updated_at = now();
END;
$$;

-- Trigger & internal functions must never be directly invocable from REST API
REVOKE EXECUTE ON FUNCTION public.enforce_submission_rate_limits() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.fill_announcement_source_avatar() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.purge_expired_reports() FROM PUBLIC, anon, authenticated;

-- Admin & user-private RPCs must never be callable by anonymous callers
REVOKE EXECUTE ON FUNCTION public.admin_resolve_report(text, text) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.super_admin_review_entity(text, text, text) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.register_organization_rpc(text, text, text, text, text, text, text, text, text) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.update_masjid_media_rpc(text, text, text[]) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.get_followed_masjids_batch(uuid) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.upsert_osm_tile_cache(text, jsonb) FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION public.admin_resolve_report(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.super_admin_review_entity(text, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.register_organization_rpc(text, text, text, text, text, text, text, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.update_masjid_media_rpc(text, text, text[]) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_followed_masjids_batch(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.upsert_osm_tile_cache(text, jsonb) TO authenticated;

-- Optimize announcements DELETE policy (wrap auth.uid() in scalar subselect)
DROP POLICY IF EXISTS announcements_delete_admin_or_author ON public.announcements;
CREATE POLICY announcements_delete_admin_or_author
  ON public.announcements
  FOR DELETE
  TO authenticated
  USING (
    (author_uid = (SELECT auth.uid()))
    OR (source_type = 'masjid' AND private.is_masjid_admin(source_id))
    OR (source_type = 'organization' AND private.is_org_admin(source_id))
    OR private.is_super_admin()
  );
