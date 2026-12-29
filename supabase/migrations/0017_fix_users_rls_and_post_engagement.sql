-- 1. Fix "infinite recursion detected in policy for relation users" by using SECURITY DEFINER helpers
--    in private schema instead of subselecting public.users inside public.users RLS.
CREATE OR REPLACE FUNCTION private.current_user_role()
RETURNS text
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT role FROM public.users WHERE uid = auth.uid() LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION private.current_user_suspended()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT COALESCE(is_suspended, false) FROM public.users WHERE uid = auth.uid() LIMIT 1;
$$;

DROP POLICY IF EXISTS users_update_safe_fields ON public.users;
CREATE POLICY users_update_safe_fields
  ON public.users
  FOR UPDATE
  TO authenticated
  USING ((SELECT auth.uid()) = uid)
  WITH CHECK (
    ((SELECT auth.uid()) = uid)
    AND (role = private.current_user_role())
    AND (is_suspended = private.current_user_suspended())
  );

-- Safe profile update RPC returning previous avatar_url so app can delete replaced Cloudinary DP
CREATE OR REPLACE FUNCTION public.update_own_profile(
  p_display_name text DEFAULT NULL,
  p_avatar_url text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_old_avatar text;
  v_row public.users;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  SELECT avatar_url INTO v_old_avatar FROM public.users WHERE uid = v_uid;

  UPDATE public.users
  SET
    display_name = COALESCE(NULLIF(trim(p_display_name), ''), display_name),
    avatar_url = COALESCE(NULLIF(trim(p_avatar_url), ''), avatar_url),
    updated_at = now()
  WHERE uid = v_uid
  RETURNING * INTO v_row;

  RETURN jsonb_build_object(
    'user', to_jsonb(v_row),
    'old_avatar_url', v_old_avatar
  );
END;
$$;

REVOKE EXECUTE ON FUNCTION public.update_own_profile(text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_own_profile(text, text) TO authenticated;

-- 2. Announcement 15-day expiry & Like / Comment engagement tables
ALTER TABLE public.announcements
  ADD COLUMN IF NOT EXISTS expires_at timestamptz;

UPDATE public.announcements
SET expires_at = created_at + interval '15 days'
WHERE expires_at IS NULL;

ALTER TABLE public.announcements
  ALTER COLUMN expires_at SET DEFAULT (now() + interval '15 days');

CREATE INDEX IF NOT EXISTS idx_announcements_expires_at
  ON public.announcements (expires_at);

CREATE TABLE IF NOT EXISTS public.announcement_likes (
  announcement_id text NOT NULL REFERENCES public.announcements(announcement_id) ON DELETE CASCADE,
  uid uuid NOT NULL REFERENCES public.users(uid) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (announcement_id, uid)
);

CREATE INDEX IF NOT EXISTS idx_announcement_likes_uid
  ON public.announcement_likes (uid);

ALTER TABLE public.announcement_likes ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS announcement_likes_public_read ON public.announcement_likes;
CREATE POLICY announcement_likes_public_read
  ON public.announcement_likes
  FOR SELECT
  TO anon, authenticated
  USING (true);

DROP POLICY IF EXISTS announcement_likes_insert_own ON public.announcement_likes;
CREATE POLICY announcement_likes_insert_own
  ON public.announcement_likes
  FOR INSERT
  TO authenticated
  WITH CHECK ((SELECT auth.uid()) = uid);

DROP POLICY IF EXISTS announcement_likes_delete_own ON public.announcement_likes;
CREATE POLICY announcement_likes_delete_own
  ON public.announcement_likes
  FOR DELETE
  TO authenticated
  USING ((SELECT auth.uid()) = uid);

CREATE TABLE IF NOT EXISTS public.announcement_comments (
  comment_id text PRIMARY KEY,
  announcement_id text NOT NULL REFERENCES public.announcements(announcement_id) ON DELETE CASCADE,
  uid uuid NOT NULL REFERENCES public.users(uid) ON DELETE CASCADE,
  author_name text NOT NULL,
  author_avatar_url text,
  body text NOT NULL CHECK (length(trim(body)) > 0 AND length(body) <= 800),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_announcement_comments_ann_created
  ON public.announcement_comments (announcement_id, created_at ASC);

CREATE INDEX IF NOT EXISTS idx_announcement_comments_uid
  ON public.announcement_comments (uid);

ALTER TABLE public.announcement_comments ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS announcement_comments_public_read ON public.announcement_comments;
CREATE POLICY announcement_comments_public_read
  ON public.announcement_comments
  FOR SELECT
  TO anon, authenticated
  USING (true);

DROP POLICY IF EXISTS announcement_comments_insert_own ON public.announcement_comments;
CREATE POLICY announcement_comments_insert_own
  ON public.announcement_comments
  FOR INSERT
  TO authenticated
  WITH CHECK ((SELECT auth.uid()) = uid);

DROP POLICY IF EXISTS announcement_comments_delete_own_or_admin ON public.announcement_comments;
CREATE POLICY announcement_comments_delete_own_or_admin
  ON public.announcement_comments
  FOR DELETE
  TO authenticated
  USING ((SELECT auth.uid()) = uid OR private.is_super_admin());
