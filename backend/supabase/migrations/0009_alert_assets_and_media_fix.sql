CREATE TABLE IF NOT EXISTS public.alert_assets (
  asset_id text PRIMARY KEY,
  asset_type text NOT NULL CHECK (asset_type IN ('tone', 'image')),
  title text NOT NULL,
  file_url text NOT NULL,
  is_default boolean NOT NULL DEFAULT false,
  created_by_uid uuid REFERENCES public.users(uid) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.alert_assets ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS alert_assets_public_read ON public.alert_assets;
CREATE POLICY alert_assets_public_read
  ON public.alert_assets FOR SELECT
  USING (true);

DROP POLICY IF EXISTS alert_assets_admin_write ON public.alert_assets;
CREATE POLICY alert_assets_admin_write
  ON public.alert_assets FOR ALL
  USING (private.is_super_admin())
  WITH CHECK (private.is_super_admin());

INSERT INTO storage.buckets (id, name, public)
VALUES ('alert-media', 'alert-media', true)
ON CONFLICT (id) DO UPDATE SET public = true;

DROP POLICY IF EXISTS alert_media_public_read ON storage.objects;
CREATE POLICY alert_media_public_read
  ON storage.objects FOR SELECT
  USING (bucket_id = 'alert-media');

DROP POLICY IF EXISTS alert_media_admin_write ON storage.objects;
CREATE POLICY alert_media_admin_write
  ON storage.objects FOR ALL
  USING (bucket_id = 'alert-media' AND private.is_super_admin())
  WITH CHECK (bucket_id = 'alert-media' AND private.is_super_admin());

DROP POLICY IF EXISTS masjid_media_auth_write ON storage.objects;
DROP POLICY IF EXISTS masjid_media_auth_update ON storage.objects;
DROP POLICY IF EXISTS masjid_media_auth_all ON storage.objects;
CREATE POLICY masjid_media_auth_all
  ON storage.objects FOR ALL
  TO authenticated
  USING (bucket_id = 'masjid-media')
  WITH CHECK (bucket_id = 'masjid-media');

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
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Sign in required.';
  END IF;

  IF NOT (private.is_masjid_admin(p_masjid_id) OR private.is_super_admin()) THEN
    RAISE EXCEPTION 'You are not authorized to update photos for this masjid.';
  END IF;

  UPDATE public.masjids
  SET
    photo_url = COALESCE(p_photo_url, photo_url),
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
