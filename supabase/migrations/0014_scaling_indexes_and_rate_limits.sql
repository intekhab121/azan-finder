-- Scaling indexes & lightweight abuse-protection guards for high user volume.

CREATE INDEX IF NOT EXISTS idx_organizations_verified_followers
  ON public.organizations (verification_status, follower_count DESC);

CREATE INDEX IF NOT EXISTS idx_hadith_books_created_cat
  ON public.hadith_books (created_at DESC, category);

CREATE INDEX IF NOT EXISTS idx_reports_status_created
  ON public.reports (status, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_skills_cat_sort
  ON public.skills_categories (sort_order ASC);

CREATE INDEX IF NOT EXISTS idx_tasbih_duas_sort
  ON public.tasbih_duas (sort_order ASC);

-- Prevent duplicate open reports from the same user against the same target.
CREATE UNIQUE INDEX IF NOT EXISTS uq_reports_open_user_target
  ON public.reports (reporter_uid, target_type, target_id)
  WHERE status = 'open';

CREATE OR REPLACE FUNCTION public.enforce_submission_rate_limits()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_role text;
  v_count integer;
BEGIN
  IF TG_TABLE_NAME = 'reports' THEN
    IF NEW.reporter_uid IS NULL THEN
      RETURN NEW;
    END IF;
    SELECT role INTO v_role FROM public.users WHERE uid = NEW.reporter_uid;
    IF v_role = 'super_admin' THEN
      RETURN NEW;
    END IF;
    SELECT COUNT(*) INTO v_count
    FROM public.reports
    WHERE reporter_uid = NEW.reporter_uid
      AND created_at > now() - interval '24 hours';
    IF v_count >= 15 THEN
      RAISE EXCEPTION 'Daily report limit reached (15 per 24h). Please try again tomorrow.';
    END IF;
  ELSIF TG_TABLE_NAME = 'masjids' THEN
    IF NEW.primary_admin_uid IS NULL THEN
      RETURN NEW;
    END IF;
    SELECT role INTO v_role FROM public.users WHERE uid = NEW.primary_admin_uid;
    IF v_role = 'super_admin' THEN
      RETURN NEW;
    END IF;
    SELECT COUNT(*) INTO v_count
    FROM public.masjids
    WHERE primary_admin_uid = NEW.primary_admin_uid
      AND created_at > now() - interval '24 hours';
    IF v_count >= 5 THEN
      RAISE EXCEPTION 'Daily masjid submission limit reached (5 per 24h). Contact admin if registering multiple masjids.';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_reports_rate_limit ON public.reports;
CREATE TRIGGER trg_reports_rate_limit
  BEFORE INSERT ON public.reports
  FOR EACH ROW
  EXECUTE FUNCTION public.enforce_submission_rate_limits();

DROP TRIGGER IF EXISTS trg_masjids_rate_limit ON public.masjids;
CREATE TRIGGER trg_masjids_rate_limit
  BEFORE INSERT ON public.masjids
  FOR EACH ROW
  EXECUTE FUNCTION public.enforce_submission_rate_limits();
