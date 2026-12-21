-- Applied to Supabase project oyiynwldxbtvjvrddpuo
-- 0007: Auto-confirm signups, org & admin fixes, 7-day report expiry,
-- masjid media buckets, hadith_books (PDF + cover), tasbih_duas, and clean DB reset.

create or replace function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public, auth
as $$
begin
  update auth.users
  set email_confirmed_at = coalesce(email_confirmed_at, now())
  where id = new.id;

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

alter table public.users add column if not exists avatar_url text;
alter table public.masjids add column if not exists gallery_urls text[] not null default '{}';
alter table public.organizations add column if not exists submitted_by_uid uuid references public.users(uid);

drop policy if exists "orgs_select_verified_or_admin" on public.organizations;
create policy "orgs_select_verified_or_admin" on public.organizations
  for select to anon, authenticated
  using (
    verification_status = 'verified'
    or (auth.uid() is not null and (
      submitted_by_uid = (select auth.uid())
      or private.is_org_admin(organization_id)
      or private.is_super_admin()
    ))
  );

drop policy if exists "orgs_update_admin_or_super" on public.organizations;
create policy "orgs_update_admin_or_super" on public.organizations
  for update to authenticated
  using (private.is_org_admin(organization_id) or private.is_super_admin())
  with check (
    private.is_super_admin()
    or (
      private.is_org_admin(organization_id)
      and verification_status = (select o.verification_status from public.organizations o where o.organization_id = organizations.organization_id)
    )
  );
