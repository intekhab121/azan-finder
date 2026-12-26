-- Migration 0011: Allow announcement author, masjid admin, org admin, or super admin
-- to delete published community announcements.

DROP POLICY IF EXISTS announcements_delete_admin_or_author ON public.announcements;
CREATE POLICY announcements_delete_admin_or_author
  ON public.announcements
  FOR DELETE
  TO authenticated
  USING (
    author_uid = auth.uid()
    OR (source_type = 'masjid' AND private.is_masjid_admin(source_id))
    OR (source_type = 'organization' AND private.is_org_admin(source_id))
    OR private.is_super_admin()
  );
