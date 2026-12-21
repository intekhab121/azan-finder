-- Applied to Supabase project oyiynwldxbtvjvrddpuo
-- Enables trigram fuzzy mosque name search, Admin-curated Hadiths, Quran bookmarks,
-- and public storage policies for quran-pages.

CREATE EXTENSION IF NOT EXISTS pg_trgm WITH SCHEMA extensions;

CREATE INDEX IF NOT EXISTS idx_masjids_name_trgm
  ON public.masjids USING gin (lower(name) extensions.gin_trgm_ops);

CREATE OR REPLACE FUNCTION public.fuzzy_search_masjids(p_query text)
RETURNS TABLE (
  masjid_id text,
  name text,
  similarity_score real
)
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = public, extensions
AS $$
  SELECT
    m.masjid_id,
    m.name,
    extensions.similarity(lower(m.name), lower(p_query)) AS similarity_score
  FROM public.masjids m
  WHERE m.verification_status = 'verified'
    AND (
      lower(m.name) LIKE '%' || lower(p_query) || '%'
      OR extensions.similarity(lower(m.name), lower(p_query)) >= 0.18
      OR lower(m.locality) LIKE '%' || lower(p_query) || '%'
      OR lower(m.city) LIKE '%' || lower(p_query) || '%'
    )
  ORDER BY similarity_score DESC, m.name ASC
  LIMIT 40;
$$;

CREATE TABLE IF NOT EXISTS public.hadiths (
  hadith_id text PRIMARY KEY,
  book_name text NOT NULL,
  chapter text NOT NULL DEFAULT '',
  arabic_text text NOT NULL,
  english_text text NOT NULL,
  urdu_text text NOT NULL DEFAULT '',
  hindi_text text NOT NULL DEFAULT '',
  narrator text NOT NULL DEFAULT '',
  reference_code text NOT NULL DEFAULT '',
  show_on_home boolean NOT NULL DEFAULT false,
  created_by_uid uuid REFERENCES public.users(uid),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.hadiths ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS hadiths_public_read ON public.hadiths;
CREATE POLICY hadiths_public_read ON public.hadiths
  FOR SELECT USING (true);

DROP POLICY IF EXISTS hadiths_super_admin_insert ON public.hadiths;
CREATE POLICY hadiths_super_admin_insert ON public.hadiths
  FOR INSERT WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.users u
      WHERE u.uid = (SELECT auth.uid()) AND u.role = 'super_admin'
    )
  );

DROP POLICY IF EXISTS hadiths_super_admin_update ON public.hadiths;
CREATE POLICY hadiths_super_admin_update ON public.hadiths
  FOR UPDATE USING (
    EXISTS (
      SELECT 1 FROM public.users u
      WHERE u.uid = (SELECT auth.uid()) AND u.role = 'super_admin'
    )
  );

DROP POLICY IF EXISTS hadiths_super_admin_delete ON public.hadiths;
CREATE POLICY hadiths_super_admin_delete ON public.hadiths
  FOR DELETE USING (
    EXISTS (
      SELECT 1 FROM public.users u
      WHERE u.uid = (SELECT auth.uid()) AND u.role = 'super_admin'
    )
  );

CREATE TABLE IF NOT EXISTS public.quran_bookmarks (
  bookmark_id text PRIMARY KEY,
  uid uuid NOT NULL REFERENCES public.users(uid) ON DELETE CASCADE,
  mushaf_page int NOT NULL CHECK (mushaf_page BETWEEN 1 AND 614),
  surah_number int NOT NULL CHECK (surah_number BETWEEN 1 AND 114),
  surah_name text NOT NULL,
  note text,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.quran_bookmarks ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS quran_bookmarks_own ON public.quran_bookmarks;
CREATE POLICY quran_bookmarks_own ON public.quran_bookmarks
  FOR ALL USING (uid = (SELECT auth.uid()))
  WITH CHECK (uid = (SELECT auth.uid()));
