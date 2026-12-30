-- Migration 0019: Store per-device FCM push tokens with strict owner-only RLS

CREATE TABLE IF NOT EXISTS public.user_fcm_tokens (
  uid uuid NOT NULL REFERENCES public.users(uid) ON DELETE CASCADE,
  token text NOT NULL CHECK (length(trim(token)) >= 20 AND length(token) <= 4096),
  platform text NOT NULL DEFAULT 'android',
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (uid, token)
);

CREATE INDEX IF NOT EXISTS idx_user_fcm_tokens_uid
  ON public.user_fcm_tokens (uid);

ALTER TABLE public.user_fcm_tokens ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS user_fcm_tokens_own_all ON public.user_fcm_tokens;
CREATE POLICY user_fcm_tokens_own_all
  ON public.user_fcm_tokens
  FOR ALL
  TO authenticated
  USING ((SELECT auth.uid()) = uid)
  WITH CHECK ((SELECT auth.uid()) = uid);
