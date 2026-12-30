-- Migration 0020: Allow Super-Admin-only 'platform' global broadcasts in announcements

ALTER TABLE public.announcements
  DROP CONSTRAINT IF EXISTS announcements_source_type_check;

ALTER TABLE public.announcements
  ADD CONSTRAINT announcements_source_type_check
  CHECK (source_type = ANY (ARRAY['masjid'::text, 'organization'::text, 'platform'::text]));

DROP POLICY IF EXISTS announcements_insert_verified_admins ON public.announcements;
CREATE POLICY announcements_insert_verified_admins
  ON public.announcements
  FOR INSERT
  TO authenticated
  WITH CHECK (
    (author_uid = (SELECT auth.uid()))
    AND (status = 'active')
    AND (
      (source_type = 'platform' AND private.is_super_admin())
      OR (
        source_type = 'masjid'
        AND private.is_masjid_admin(source_id)
        AND EXISTS (
          SELECT 1 FROM public.masjids m
          WHERE m.masjid_id = announcements.source_id
            AND m.verification_status = 'verified'
        )
      )
      OR (
        source_type = 'organization'
        AND private.is_org_admin(source_id)
        AND EXISTS (
          SELECT 1 FROM public.organizations o
          WHERE o.organization_id = announcements.source_id
            AND o.verification_status = 'verified'
        )
      )
    )
  );
