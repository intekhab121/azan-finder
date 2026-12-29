-- Eliminate redundant multiple permissive SELECT/UPDATE policies on 8 tables
-- while keeping exact write restrictions intact.

-- 1. alert_assets
DROP POLICY IF EXISTS alert_assets_admin_write ON public.alert_assets;
CREATE POLICY alert_assets_admin_insert ON public.alert_assets
  FOR INSERT TO authenticated
  WITH CHECK (private.is_super_admin());
CREATE POLICY alert_assets_admin_update ON public.alert_assets
  FOR UPDATE TO authenticated
  USING (private.is_super_admin())
  WITH CHECK (private.is_super_admin());
CREATE POLICY alert_assets_admin_delete ON public.alert_assets
  FOR DELETE TO authenticated
  USING (private.is_super_admin());

-- 2. hadith_books
DROP POLICY IF EXISTS hadith_books_super_write ON public.hadith_books;
CREATE POLICY hadith_books_super_insert ON public.hadith_books
  FOR INSERT TO authenticated
  WITH CHECK (private.is_super_admin());
CREATE POLICY hadith_books_super_update ON public.hadith_books
  FOR UPDATE TO authenticated
  USING (private.is_super_admin())
  WITH CHECK (private.is_super_admin());
CREATE POLICY hadith_books_super_delete ON public.hadith_books
  FOR DELETE TO authenticated
  USING (private.is_super_admin());

-- 3. masjid_admins
DROP POLICY IF EXISTS masjid_admins_super_write ON public.masjid_admins;
CREATE POLICY masjid_admins_super_insert ON public.masjid_admins
  FOR INSERT TO authenticated
  WITH CHECK (private.is_super_admin());
CREATE POLICY masjid_admins_super_update ON public.masjid_admins
  FOR UPDATE TO authenticated
  USING (private.is_super_admin())
  WITH CHECK (private.is_super_admin());
CREATE POLICY masjid_admins_super_delete ON public.masjid_admins
  FOR DELETE TO authenticated
  USING (private.is_super_admin());

-- 4. organization_admins
DROP POLICY IF EXISTS org_admins_super_write ON public.organization_admins;
CREATE POLICY org_admins_super_insert ON public.organization_admins
  FOR INSERT TO authenticated
  WITH CHECK (private.is_super_admin());
CREATE POLICY org_admins_super_update ON public.organization_admins
  FOR UPDATE TO authenticated
  USING (private.is_super_admin())
  WITH CHECK (private.is_super_admin());
CREATE POLICY org_admins_super_delete ON public.organization_admins
  FOR DELETE TO authenticated
  USING (private.is_super_admin());

-- 5. organizations (orgs_update_admin_or_super already covers private.is_super_admin())
DROP POLICY IF EXISTS orgs_update_super ON public.organizations;

-- 6. skills_categories
DROP POLICY IF EXISTS skills_categories_admin_write ON public.skills_categories;
CREATE POLICY skills_categories_admin_insert ON public.skills_categories
  FOR INSERT TO authenticated
  WITH CHECK (private.is_super_admin());
CREATE POLICY skills_categories_admin_update ON public.skills_categories
  FOR UPDATE TO authenticated
  USING (private.is_super_admin())
  WITH CHECK (private.is_super_admin());
CREATE POLICY skills_categories_admin_delete ON public.skills_categories
  FOR DELETE TO authenticated
  USING (private.is_super_admin());

-- 7. skills_videos
DROP POLICY IF EXISTS skills_videos_admin_write ON public.skills_videos;
CREATE POLICY skills_videos_admin_insert ON public.skills_videos
  FOR INSERT TO authenticated
  WITH CHECK (private.is_super_admin());
CREATE POLICY skills_videos_admin_update ON public.skills_videos
  FOR UPDATE TO authenticated
  USING (private.is_super_admin())
  WITH CHECK (private.is_super_admin());
CREATE POLICY skills_videos_admin_delete ON public.skills_videos
  FOR DELETE TO authenticated
  USING (private.is_super_admin());

-- 8. tasbih_duas
DROP POLICY IF EXISTS tasbih_duas_super_write ON public.tasbih_duas;
CREATE POLICY tasbih_duas_super_insert ON public.tasbih_duas
  FOR INSERT TO authenticated
  WITH CHECK (private.is_super_admin());
CREATE POLICY tasbih_duas_super_update ON public.tasbih_duas
  FOR UPDATE TO authenticated
  USING (private.is_super_admin())
  WITH CHECK (private.is_super_admin());
CREATE POLICY tasbih_duas_super_delete ON public.tasbih_duas
  FOR DELETE TO authenticated
  USING (private.is_super_admin());
