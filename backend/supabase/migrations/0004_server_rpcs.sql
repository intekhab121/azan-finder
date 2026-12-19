-- Server-side transactional RPCs for privileged operations
create or replace function public.hhmm_to_minutes(val text)
returns integer
language plpgsql
immutable
as $$
declare
  h integer;
  m integer;
begin
  if val !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$' then
    raise exception 'Invalid time format "%". Expected HH:mm.', val;
  end if;
  h := split_part(val, ':', 1)::integer;
  m := split_part(val, ':', 2)::integer;
  return h * 60 + m;
end;
$$;

create or replace function public.update_masjid_timetable(
  p_masjid_id text,
  p_timezone text,
  p_fajr_adhan text,
  p_fajr_jamaat text,
  p_dhuhr_adhan text,
  p_dhuhr_jamaat text,
  p_asr_adhan text,
  p_asr_jamaat text,
  p_maghrib_adhan text,
  p_maghrib_jamaat text,
  p_isha_adhan text,
  p_isha_jamaat text,
  p_jumuah_adhan text,
  p_jumuah_jamaat text,
  p_schedule_type text default 'regular',
  p_confirm_unusual boolean default false,
  p_change_summary text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_role text;
  v_suspended boolean;
  v_masjid record;
  v_prev record;
  v_next_ver integer;
  v_new_json jsonb;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  select role, is_suspended into v_role, v_suspended from public.users where uid = v_uid;
  if coalesce(v_suspended, false) then
    raise exception 'Account is suspended';
  end if;

  select * into v_masjid from public.masjids where masjid_id = p_masjid_id;
  if not found then
    raise exception 'Masjid not found';
  end if;

  if v_masjid.verification_status = 'suspended' then
    raise exception 'Suspended masjid cannot update timetable';
  end if;

  if v_role <> 'super_admin'
     and v_masjid.primary_admin_uid <> v_uid
     and not exists (
       select 1 from public.masjid_admins
       where masjid_id = p_masjid_id and uid = v_uid and is_active = true
     ) then
    raise exception 'Permission denied: not an authorized mosque administrator';
  end if;

  if public.hhmm_to_minutes(p_fajr_jamaat) < public.hhmm_to_minutes(p_fajr_adhan)
     or public.hhmm_to_minutes(p_dhuhr_jamaat) < public.hhmm_to_minutes(p_dhuhr_adhan)
     or public.hhmm_to_minutes(p_asr_jamaat) < public.hhmm_to_minutes(p_asr_adhan)
     or public.hhmm_to_minutes(p_maghrib_jamaat) < public.hhmm_to_minutes(p_maghrib_adhan)
     or public.hhmm_to_minutes(p_isha_jamaat) < public.hhmm_to_minutes(p_isha_adhan)
     or public.hhmm_to_minutes(p_jumuah_jamaat) < public.hhmm_to_minutes(p_jumuah_adhan) then
    raise exception 'Jamaat timing cannot be earlier than Adhan timing';
  end if;

  select * into v_prev from public.prayer_timings where masjid_id = p_masjid_id;
  if found and not p_confirm_unusual then
    if abs(public.hhmm_to_minutes(p_asr_jamaat) - public.hhmm_to_minutes(v_prev.asr_jamaat)) > 45
       or abs(public.hhmm_to_minutes(p_fajr_jamaat) - public.hhmm_to_minutes(v_prev.fajr_jamaat)) > 45 then
      raise exception 'Unusual timing shift (>45 minutes) detected. Explicit confirmation required.';
    end if;
  end if;

  v_next_ver := coalesce(v_prev.version, 0) + 1;

  insert into public.prayer_timings (
    masjid_id, timezone, fajr_adhan, fajr_jamaat, dhuhr_adhan, dhuhr_jamaat,
    asr_adhan, asr_jamaat, maghrib_adhan, maghrib_jamaat, isha_adhan, isha_jamaat,
    jumuah_adhan, jumuah_jamaat, schedule_type, version, updated_by_uid, updated_at
  ) values (
    p_masjid_id, p_timezone, p_fajr_adhan, p_fajr_jamaat, p_dhuhr_adhan, p_dhuhr_jamaat,
    p_asr_adhan, p_asr_jamaat, p_maghrib_adhan, p_maghrib_jamaat, p_isha_adhan, p_isha_jamaat,
    p_jumuah_adhan, p_jumuah_jamaat, p_schedule_type, v_next_ver, v_uid, now()
  )
  on conflict (masjid_id) do update set
    timezone = excluded.timezone,
    fajr_adhan = excluded.fajr_adhan,
    fajr_jamaat = excluded.fajr_jamaat,
    dhuhr_adhan = excluded.dhuhr_adhan,
    dhuhr_jamaat = excluded.dhuhr_jamaat,
    asr_adhan = excluded.asr_adhan,
    asr_jamaat = excluded.asr_jamaat,
    maghrib_adhan = excluded.maghrib_adhan,
    maghrib_jamaat = excluded.maghrib_jamaat,
    isha_adhan = excluded.isha_adhan,
    isha_jamaat = excluded.isha_jamaat,
    jumuah_adhan = excluded.jumuah_adhan,
    jumuah_jamaat = excluded.jumuah_jamaat,
    schedule_type = excluded.schedule_type,
    version = v_next_ver,
    updated_by_uid = v_uid,
    updated_at = now();

  select to_jsonb(pt.*) into v_new_json from public.prayer_timings pt where pt.masjid_id = p_masjid_id;

  insert into public.timetable_history (
    history_id, masjid_id, version, previous_timings, new_timings, change_summary, changed_by_uid
  ) values (
    p_masjid_id || '_v' || v_next_ver,
    p_masjid_id,
    v_next_ver,
    case when v_prev.masjid_id is not null then to_jsonb(v_prev) else null end,
    v_new_json,
    coalesce(p_change_summary, 'Updated timetable v' || v_next_ver),
    v_uid
  );

  insert into public.audit_logs (log_id, actor_uid, actor_role, action, target_type, target_id, metadata)
  values (
    'audit_tt_' || p_masjid_id || '_' || v_next_ver || '_' || floor(extract(epoch from now()))::text,
    v_uid, coalesce(v_role, 'mosque_admin'), 'TIMETABLE_UPDATED', 'prayer_timings', p_masjid_id,
    jsonb_build_object('version', v_next_ver)
  );

  return v_new_json;
end;
$$;

create or replace function public.super_admin_review_entity(
  p_entity_type text,
  p_target_id text,
  p_decision text
)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_role text;
  v_owner uuid;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;
  select role into v_role from public.users where uid = v_uid and is_suspended = false;
  if v_role <> 'super_admin' then
    raise exception 'Super Admin privileges required';
  end if;

  if p_entity_type = 'masjid' then
    select primary_admin_uid into v_owner from public.masjids where masjid_id = p_target_id;
    update public.masjids set verification_status = p_decision, updated_at = now() where masjid_id = p_target_id;
    if p_decision = 'verified' and v_owner is not null then
      insert into public.masjid_admins (masjid_id, uid, admin_role, added_by_uid, is_active)
      values (p_target_id, v_owner, 'owner', v_uid, true)
      on conflict (masjid_id, uid) do update set is_active = true;
      update public.users set role = 'mosque_admin' where uid = v_owner and role = 'user';
    end if;
  elsif p_entity_type = 'organization' then
    update public.organizations set verification_status = p_decision, updated_at = now() where organization_id = p_target_id;
    if p_decision = 'verified' then
      select submitted_by_uid into v_owner from public.organization_verifications where organization_id = p_target_id limit 1;
      if v_owner is not null then
        insert into public.organization_admins (organization_id, uid, role, added_by_uid, is_active)
        values (p_target_id, v_owner, 'owner', v_uid, true)
        on conflict (organization_id, uid) do update set is_active = true;
        update public.users set role = 'organization_admin' where uid = v_owner and role = 'user';
      end if;
    end if;
  elsif p_entity_type = 'duplicate' then
    update public.duplicate_candidates set status = p_decision where candidate_id = p_target_id;
  end if;

  insert into public.audit_logs (log_id, actor_uid, actor_role, action, target_type, target_id)
  values (
    'audit_sa_' || p_target_id || '_' || floor(extract(epoch from now()))::text,
    v_uid, 'super_admin', upper(p_entity_type || '_' || p_decision), p_entity_type, p_target_id
  );
  return true;
end;
$$;

revoke all on function public.update_masjid_timetable(text, text, text, text, text, text, text, text, text, text, text, text, text, text, text, boolean, text) from public, anon;
grant execute on function public.update_masjid_timetable(text, text, text, text, text, text, text, text, text, text, text, text, text, text, text, boolean, text) to authenticated;

revoke all on function public.super_admin_review_entity(text, text, text) from public, anon;
grant execute on function public.super_admin_review_entity(text, text, text) to authenticated;
