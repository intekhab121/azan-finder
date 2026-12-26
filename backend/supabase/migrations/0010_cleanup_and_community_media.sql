-- Migration 0010: Announcement author avatars (Masjid DP & Foundation Logo),
-- automatic photo_url fallback in update_masjid_media_rpc, and organization follower triggers.

ALTER TABLE public.announcements
  ADD COLUMN IF NOT EXISTS source_avatar_url text;

-- Ensure masjid-media bucket accepts images and mp4/mov videos cleanly
UPDATE storage.buckets
SET public = true,
    file_size_limit = NULL,
    allowed_mime_types = NULL
WHERE id = 'masjid-media';

-- Auto-fill masjid photo_url from first gallery photo when photo_url is null/empty
CREATE OR REPLACE FUNCTION public.update_masjid_media_rpc(
  p_masjid_id text,
  p_photo_url text DEFAULT NULL,
  p_gallery_urls text[] DEFAULT NULL
)
RETURNS public.masjids
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_row public.masjids;
  v_fallback_photo text;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Sign in required.';
  END IF;

  IF NOT (private.is_masjid_admin(p_masjid_id) OR private.is_super_admin()) THEN
    RAISE EXCEPTION 'You are not authorized to update photos for this masjid.';
  END IF;

  IF p_gallery_urls IS NOT NULL AND array_length(p_gallery_urls, 1) >= 1 THEN
    v_fallback_photo := p_gallery_urls[1];
  ELSE
    v_fallback_photo := NULL;
  END IF;

  UPDATE public.masjids
  SET
    photo_url = COALESCE(NULLIF(p_photo_url, ''), NULLIF(photo_url, ''), v_fallback_photo),
    gallery_urls = COALESCE(p_gallery_urls, gallery_urls),
    updated_at = now()
  WHERE masjid_id = p_masjid_id
  RETURNING * INTO v_row;

  IF v_row.masjid_id IS NULL THEN
    RAISE EXCEPTION 'Masjid not found.';
  END IF;

  RETURN v_row;
END;
$$;

REVOKE ALL ON FUNCTION public.update_masjid_media_rpc(text, text, text[]) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.update_masjid_media_rpc(text, text, text[]) TO authenticated;

-- Also update getAnnouncements enrichment / trigger to auto-populate source_avatar_url if omitted
CREATE OR REPLACE FUNCTION public.fill_announcement_source_avatar()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_avatar text;
BEGIN
  IF NEW.source_avatar_url IS NULL OR NEW.source_avatar_url = '' THEN
    IF NEW.source_type = 'masjid' THEN
      SELECT COALESCE(NULLIF(photo_url, ''), gallery_urls[1])
      INTO v_avatar
      FROM public.masjids
      WHERE masjid_id = NEW.source_id;
    ELSE
      SELECT NULLIF(logo_url, '')
      INTO v_avatar
      FROM public.organizations
      WHERE organization_id = NEW.source_id;
    END IF;
    NEW.source_avatar_url := v_avatar;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_fill_announcement_avatar ON public.announcements;
CREATE TRIGGER trg_fill_announcement_avatar
  BEFORE INSERT ON public.announcements
  FOR EACH ROW
  EXECUTE FUNCTION public.fill_announcement_source_avatar();
