-- Smart Masjid Network — Production PostgreSQL Schema & Row-Level Security
create extension if not exists pgcrypto;

-- Private schema for internal RLS helpers & auth triggers (never exposed to PostgREST)
create schema if not exists private;

-- 1. Users profile table
create table if not exists public.users (
  uid uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default 'Namazi',
  email text,
  phone_number text,
  role text not null default 'user' check (role in ('user', 'mosque_admin', 'organization_admin', 'super_admin')),
  preferred_language text not null default 'en' check (preferred_language in ('en', 'hi', 'ur')),
  time_format text not null default '12h' check (time_format in ('12h', '24h')),
  is_suspended boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 2. Canonical Masjids table
create table if not exists public.masjids (
  masjid_id text primary key,
  name text not null,
  name_normalized text not null,
  local_name text,
  photo_url text,
  address text not null,
  state text not null,
  district text not null,
  city text not null,
  locality text not null,
  latitude double precision not null,
  longitude double precision not null,
  geohash text not null,
  timezone text not null default 'Asia/Kolkata',
  verification_status text not null default 'pending' check (verification_status in ('pending', 'verified', 'rejected', 'suspended')),
  google_place_id text,
  primary_admin_uid uuid references public.users(uid) on delete set null,
  contact_name text not null,
  contact_phone text not null,
  follower_count integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists idx_masjids_status_geo on public.masjids (verification_status, geohash);
create index if not exists idx_masjids_name_norm on public.masjids (name_normalized);

-- 3. Mosque Admins
create table if not exists public.masjid_admins (
  masjid_id text not null references public.masjids(masjid_id) on delete cascade,
  uid uuid not null references public.users(uid) on delete cascade,
  admin_role text not null default 'owner' check (admin_role in ('owner', 'co_admin')),
  added_by_uid uuid references public.users(uid) on delete set null,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  primary key (masjid_id, uid)
);

-- 4. Mosque Verifications
create table if not exists public.masjid_verifications (
  verification_id text primary key,
  masjid_id text not null references public.masjids(masjid_id) on delete cascade,
  submitted_by_uid uuid references public.users(uid) on delete set null,
  applicant_name text not null,
  applicant_phone text not null,
  document_urls text[] not null default '{}',
  status text not null default 'pending' check (status in ('pending', 'verified', 'rejected', 'suspended')),
  reviewed_by_uid uuid references public.users(uid) on delete set null,
  review_notes text,
  submitted_at timestamptz not null default now(),
  reviewed_at timestamptz
);

-- 5. External Place Mapping
create table if not exists public.masjid_external_places (
  google_place_id text primary key,
  masjid_id text not null references public.masjids(masjid_id) on delete cascade,
  confidence double precision not null default 1.0,
  match_method text not null default 'admin_linked',
  linked_by_uid uuid references public.users(uid) on delete set null,
  created_at timestamptz not null default now()
);

-- 6. Duplicate Candidates
create table if not exists public.duplicate_candidates (
  candidate_id text primary key,
  existing_masjid_id text not null references public.masjids(masjid_id) on delete cascade,
  google_place_id text,
  candidate_name text not null,
  distance_meters double precision not null,
  name_similarity double precision not null,
  status text not null default 'open' check (status in ('open', 'merged', 'kept_separate', 'dismissed')),
  reported_by_uid uuid references public.users(uid) on delete set null,
  created_at timestamptz not null default now()
);

-- 7. Prayer Timings (1 row per canonical mosque)
create table if not exists public.prayer_timings (
  masjid_id text primary key references public.masjids(masjid_id) on delete cascade,
  timezone text not null default 'Asia/Kolkata',
  fajr_adhan text not null,
  fajr_jamaat text not null,
  dhuhr_adhan text not null,
  dhuhr_jamaat text not null,
  asr_adhan text not null,
  asr_jamaat text not null,
  maghrib_adhan text not null,
  maghrib_jamaat text not null,
  isha_adhan text not null,
  isha_jamaat text not null,
  jumuah_adhan text not null,
  jumuah_jamaat text not null,
  schedule_type text not null default 'regular' check (schedule_type in ('regular', 'ramadan', 'temporary')),
  version integer not null default 1,
  updated_by_uid uuid references public.users(uid) on delete set null,
  updated_at timestamptz not null default now()
);

-- 8. Timetable History
create table if not exists public.timetable_history (
  history_id text primary key,
  masjid_id text not null references public.masjids(masjid_id) on delete cascade,
  version integer not null,
  previous_timings jsonb,
  new_timings jsonb not null,
  change_summary text not null,
  changed_by_uid uuid references public.users(uid) on delete set null,
  changed_at timestamptz not null default now()
);
create index if not exists idx_tt_history_masjid on public.timetable_history (masjid_id, changed_at desc);

-- 9. Followed Masjids (unlimited per user)
create table if not exists public.user_followed_masjids (
  uid uuid not null references public.users(uid) on delete cascade,
  masjid_id text not null references public.masjids(masjid_id) on delete cascade,
  followed_at timestamptz not null default now(),
  primary key (uid, masjid_id)
);

-- 10. Active Prayer Masjid (strictly 1 row per user enforced by PK)
create table if not exists public.user_active_prayer_masjid (
  uid uuid primary key references public.users(uid) on delete cascade,
  active_masjid_id text references public.masjids(masjid_id) on delete set null,
  alerts_enabled boolean not null default false,
  reminder_offsets_minutes integer[] not null default '{15}',
  enabled_prayers text[] not null default '{fajr,dhuhr,asr,maghrib,isha,jumuah}',
  updated_at timestamptz not null default now()
);

-- 11. Notification Preferences
create table if not exists public.notification_preferences (
  uid uuid primary key references public.users(uid) on delete cascade,
  prayer_reminders_enabled boolean not null default true,
  mosque_announcements_enabled boolean not null default true,
  foundation_announcements_enabled boolean not null default true,
  general_notifications_enabled boolean not null default true,
  updated_at timestamptz not null default now()
);

-- 12. Organizations & Foundations
create table if not exists public.organizations (
  organization_id text primary key,
  name text not null,
  category text not null default 'foundation',
  description text not null,
  logo_url text,
  address text not null,
  city text not null,
  state text not null,
  contact_email text not null,
  contact_phone text not null,
  verification_status text not null default 'pending' check (verification_status in ('pending', 'verified', 'rejected', 'suspended')),
  follower_count integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 13. Organization Admins
create table if not exists public.organization_admins (
  organization_id text not null references public.organizations(organization_id) on delete cascade,
  uid uuid not null references public.users(uid) on delete cascade,
  role text not null default 'owner' check (role in ('owner', 'representative')),
  is_active boolean not null default true,
  added_by_uid uuid references public.users(uid) on delete set null,
  created_at timestamptz not null default now(),
  primary key (organization_id, uid)
);

-- 14. Organization Verifications
create table if not exists public.organization_verifications (
  verification_id text primary key,
  organization_id text not null references public.organizations(organization_id) on delete cascade,
  submitted_by_uid uuid references public.users(uid) on delete set null,
  document_urls text[] not null default '{}',
  status text not null default 'pending' check (status in ('pending', 'verified', 'rejected', 'suspended')),
  reviewed_by_uid uuid references public.users(uid) on delete set null,
  review_notes text,
  submitted_at timestamptz not null default now(),
  reviewed_at timestamptz
);

-- 15. Organization Followers
create table if not exists public.organization_followers (
  uid uuid not null references public.users(uid) on delete cascade,
  organization_id text not null references public.organizations(organization_id) on delete cascade,
  followed_at timestamptz not null default now(),
  primary key (uid, organization_id)
);

-- 16. Announcements
create table if not exists public.announcements (
  announcement_id text primary key,
  source_type text not null check (source_type in ('masjid', 'organization')),
  source_id text not null,
  source_name text not null,
  author_uid uuid references public.users(uid) on delete set null,
  category text not null default 'community',
  title text not null,
  description text not null,
  media_urls text[] not null default '{}',
  is_important_push boolean not null default false,
  status text not null default 'active' check (status in ('active', 'hidden', 'removed')),
  created_at timestamptz not null default now()
);
create index if not exists idx_announcements_feed on public.announcements (status, created_at desc);

-- 17. Announcement Media
create table if not exists public.announcement_media (
  media_id text primary key,
  announcement_id text not null references public.announcements(announcement_id) on delete cascade,
  storage_path text not null,
  download_url text not null,
  mime_type text not null,
  uploaded_by_uid uuid references public.users(uid) on delete set null,
  created_at timestamptz not null default now()
);

-- 18. Reports
create table if not exists public.reports (
  report_id text primary key,
  target_type text not null,
  target_id text not null,
  reason text not null,
  details text not null,
  reporter_uid uuid references public.users(uid) on delete set null,
  status text not null default 'open' check (status in ('open', 'under_review', 'resolved', 'dismissed')),
  resolved_by_uid uuid references public.users(uid) on delete set null,
  resolution_notes text,
  created_at timestamptz not null default now()
);

-- 19. Audit Logs (append-only via Edge Functions / service role)
create table if not exists public.audit_logs (
  log_id text primary key,
  actor_uid uuid,
  actor_role text not null,
  action text not null,
  target_type text not null,
  target_id text not null,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

-- 20. Private Security Helpers (in unexposed private schema)
create or replace function private.is_super_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.users
    where uid = auth.uid() and role = 'super_admin' and is_suspended = false
  );
$$;

create or replace function private.is_masjid_admin(target_masjid_id text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.masjid_admins
    where masjid_id = target_masjid_id and uid = auth.uid() and is_active = true
  ) or exists (
    select 1 from public.masjids
    where masjid_id = target_masjid_id and primary_admin_uid = auth.uid()
  );
$$;

create or replace function private.is_org_admin(target_org_id text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.organization_admins
    where organization_id = target_org_id and uid = auth.uid() and is_active = true
  );
$$;

-- Trigger to auto-create public.users profile when a user signs up
create or replace function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.users (uid, display_name, email)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'display_name', split_part(coalesce(new.email, 'Namazi'), '@', 1)),
    new.email
  )
  on conflict (uid) do nothing;

  insert into public.notification_preferences (uid)
  values (new.id)
  on conflict (uid) do nothing;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function private.handle_new_user();

-- Enable RLS on ALL public tables
alter table public.users enable row level security;
alter table public.masjids enable row level security;
alter table public.masjid_admins enable row level security;
alter table public.masjid_verifications enable row level security;
alter table public.masjid_external_places enable row level security;
alter table public.duplicate_candidates enable row level security;
alter table public.prayer_timings enable row level security;
alter table public.timetable_history enable row level security;
alter table public.user_followed_masjids enable row level security;
alter table public.user_active_prayer_masjid enable row level security;
alter table public.notification_preferences enable row level security;
alter table public.organizations enable row level security;
alter table public.organization_admins enable row level security;
alter table public.organization_verifications enable row level security;
alter table public.organization_followers enable row level security;
alter table public.announcements enable row level security;
alter table public.announcement_media enable row level security;
alter table public.reports enable row level security;
alter table public.audit_logs enable row level security;

-- RLS Policies
-- Users
create policy "users_select_own_or_super" on public.users
  for select to authenticated
  using ((select auth.uid()) = uid or private.is_super_admin());

create policy "users_update_safe_fields" on public.users
  for update to authenticated
  using ((select auth.uid()) = uid)
  with check (
    (select auth.uid()) = uid
    and role = (select u.role from public.users u where u.uid = auth.uid())
    and is_suspended = (select u.is_suspended from public.users u where u.uid = auth.uid())
  );

-- Masjids (public read for verified; owners/admins/super_admin can read pending)
create policy "masjids_select_public_verified" on public.masjids
  for select to anon, authenticated
  using (
    verification_status = 'verified'
    or (auth.uid() is not null and (
      primary_admin_uid = (select auth.uid())
      or private.is_masjid_admin(masjid_id)
      or private.is_super_admin()
    ))
  );

create policy "masjids_insert_pending_only" on public.masjids
  for insert to authenticated
  with check (
    primary_admin_uid = (select auth.uid())
    and verification_status = 'pending'
  );

create policy "masjids_update_admin_or_super" on public.masjids
  for update to authenticated
  using (private.is_masjid_admin(masjid_id) or private.is_super_admin())
  with check (
    private.is_super_admin()
    or (
      private.is_masjid_admin(masjid_id)
      and verification_status = (select m.verification_status from public.masjids m where m.masjid_id = masjids.masjid_id)
    )
  );

-- Masjid Admins
create policy "masjid_admins_select" on public.masjid_admins
  for select to authenticated
  using (uid = (select auth.uid()) or private.is_masjid_admin(masjid_id) or private.is_super_admin());

-- Masjid Verifications
create policy "masjid_verifications_select" on public.masjid_verifications
  for select to authenticated
  using (submitted_by_uid = (select auth.uid()) or private.is_super_admin());

create policy "masjid_verifications_insert" on public.masjid_verifications
  for insert to authenticated
  with check (submitted_by_uid = (select auth.uid()) and status = 'pending');

-- External Places
create policy "external_places_public_read" on public.masjid_external_places
  for select to anon, authenticated
  using (true);

-- Duplicate Candidates
create policy "dup_candidates_super_select" on public.duplicate_candidates
  for select to authenticated
  using (private.is_super_admin());

create policy "dup_candidates_insert" on public.duplicate_candidates
  for insert to authenticated
  with check (reported_by_uid = (select auth.uid()));

-- Prayer Timings
create policy "timings_public_read_verified" on public.prayer_timings
  for select to anon, authenticated
  using (
    exists (
      select 1 from public.masjids m
      where m.masjid_id = prayer_timings.masjid_id
        and (m.verification_status = 'verified' or private.is_masjid_admin(m.masjid_id) or private.is_super_admin())
    )
  );

create policy "timings_upsert_admin" on public.prayer_timings
  for insert to authenticated
  with check (private.is_masjid_admin(masjid_id) or private.is_super_admin());

create policy "timings_update_admin" on public.prayer_timings
  for update to authenticated
  using (private.is_masjid_admin(masjid_id) or private.is_super_admin())
  with check (private.is_masjid_admin(masjid_id) or private.is_super_admin());

-- Timetable History
create policy "timetable_history_read" on public.timetable_history
  for select to anon, authenticated
  using (true);

-- Followed Masjids
create policy "followed_masjids_select" on public.user_followed_masjids
  for select to authenticated
  using (uid = (select auth.uid()));

create policy "followed_masjids_insert" on public.user_followed_masjids
  for insert to authenticated
  with check (
    uid = (select auth.uid())
    and exists (select 1 from public.masjids m where m.masjid_id = masjid_id and m.verification_status = 'verified')
  );

create policy "followed_masjids_delete" on public.user_followed_masjids
  for delete to authenticated
  using (uid = (select auth.uid()));

-- Single Active Prayer Masjid
create policy "active_masjid_all_own" on public.user_active_prayer_masjid
  for all to authenticated
  using (uid = (select auth.uid()))
  with check (
    uid = (select auth.uid())
    and (
      active_masjid_id is null
      or exists (select 1 from public.masjids m where m.masjid_id = active_masjid_id and m.verification_status = 'verified')
    )
  );

-- Notification Preferences
create policy "notif_prefs_all_own" on public.notification_preferences
  for all to authenticated
  using (uid = (select auth.uid()))
  with check (uid = (select auth.uid()));

-- Organizations
create policy "orgs_select_verified_or_admin" on public.organizations
  for select to anon, authenticated
  using (
    verification_status = 'verified'
    or (auth.uid() is not null and (private.is_org_admin(organization_id) or private.is_super_admin()))
  );

create policy "orgs_insert_pending" on public.organizations
  for insert to authenticated
  with check (verification_status = 'pending');

-- Organization Admins & Verifications & Followers
create policy "org_admins_select" on public.organization_admins
  for select to authenticated
  using (uid = (select auth.uid()) or private.is_org_admin(organization_id) or private.is_super_admin());

create policy "org_verifications_select" on public.organization_verifications
  for select to authenticated
  using (submitted_by_uid = (select auth.uid()) or private.is_super_admin());

create policy "org_verifications_insert" on public.organization_verifications
  for insert to authenticated
  with check (submitted_by_uid = (select auth.uid()) and status = 'pending');

create policy "org_followers_all_own" on public.organization_followers
  for all to authenticated
  using (uid = (select auth.uid()))
  with check (uid = (select auth.uid()));

-- Announcements (only verified masjid/org admins can insert)
create policy "announcements_public_read" on public.announcements
  for select to anon, authenticated
  using (status = 'active' or private.is_super_admin());

create policy "announcements_insert_verified_admins" on public.announcements
  for insert to authenticated
  with check (
    author_uid = (select auth.uid())
    and status = 'active'
    and (
      (source_type = 'masjid' and private.is_masjid_admin(source_id)
        and exists (select 1 from public.masjids m where m.masjid_id = source_id and m.verification_status = 'verified'))
      or
      (source_type = 'organization' and private.is_org_admin(source_id)
        and exists (select 1 from public.organizations o where o.organization_id = source_id and o.verification_status = 'verified'))
    )
  );

create policy "announcement_media_read" on public.announcement_media
  for select to anon, authenticated
  using (true);

-- Reports
create policy "reports_select_own_or_super" on public.reports
  for select to authenticated
  using (reporter_uid = (select auth.uid()) or private.is_super_admin());

create policy "reports_insert" on public.reports
  for insert to authenticated
  with check (reporter_uid = (select auth.uid()) and status = 'open');

-- Audit logs (super admin read only)
create policy "audit_logs_super_select" on public.audit_logs
  for select to authenticated
  using (private.is_super_admin());
