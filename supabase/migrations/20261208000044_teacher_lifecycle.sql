-- Teacher lifecycle: the marketplace profile and the login account are two
-- different things, and each is ended on its own.
--
-- * Archive / restore: an archived profile is never listed, takes no new
--   center request, invitation or class, and leaves the normal lists. Nothing
--   it was part of is removed. Restore returns it UNLISTED, never published.
-- * Disconnect: ends the account's teacher access (checked on every request),
--   cancels open invitations. The profile and the account both stay.
-- * Permanent delete: platform owner only, an archived profile with no
--   classes, center relations or access history at all, with its name typed.
--   The database cascades from teachers to classes, periods and bookings, so
--   the function refuses before any cascade could happen.
-- No existing row is changed.
begin;

alter table public.teachers
  add column archived_at timestamptz,
  add column archived_by uuid references auth.users (id) on delete set null,
  add column archive_reason text check (archive_reason is null or char_length(archive_reason) <= 500),
  add constraint teachers_archived_not_listed check (archived_at is null or status <> 'published');
-- Visitors may know that a record is archived only through its status.
grant select (archived_at) on public.teachers to anon, authenticated;

-- An archived teacher takes nothing new.
create function public.refuse_archived_teacher()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_teacher text := to_jsonb(new) ->> 'teacher_id';
begin
  if v_teacher is null
     or not exists (select 1 from public.teachers t where t.id = v_teacher and t.archived_at is not null) then
    return new;
  end if;
  -- Ending, declining or revoking what exists stays possible.
  if tg_op = 'UPDATE' and coalesce(to_jsonb(new) ->> 'status', '') not in ('pending', 'active', 'published') then
    return new;
  end if;
  raise exception 'this teacher profile is archived' using errcode = '23514';
end;
$$;
revoke all on function public.refuse_archived_teacher() from public, anon, authenticated;
create trigger offerings_refuse_archived before insert or update of teacher_id, status on public.offerings
  for each row execute function public.refuse_archived_teacher();
create trigger affiliations_refuse_archived before insert or update of status on public.teacher_center_affiliations
  for each row execute function public.refuse_archived_teacher();
create trigger invitations_refuse_archived before insert or update of status on public.role_invitations
  for each row when (new.teacher_id is not null and new.status = 'pending')
  execute function public.refuse_archived_teacher();

-- Reactivating a suspension never lists an archived profile again.
create function public.keep_archived_unlisted()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.archived_at is not null and new.status = 'published' then
    new.status := 'unlisted';
  end if;
  return new;
end;
$$;
create trigger teachers_keep_archived_unlisted before update of status on public.teachers
  for each row when (old.archived_at is not null)
  execute function public.keep_archived_unlisted();

create function public.admin_archive_teacher(p_teacher_id text, p_archive boolean, p_reason text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  t public.teachers%rowtype;
  v_reason text := btrim(coalesce(p_reason, ''));
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if char_length(v_reason) not between 3 and 500 then return jsonb_build_object('reason', 'reason_required'); end if;
  select * into t from public.teachers x where x.id = p_teacher_id for update;
  if t.id is null then return jsonb_build_object('reason', 'not_found'); end if;
  if p_archive then
    if t.archived_at is not null then return jsonb_build_object('reason', 'already_archived'); end if;
    update public.teachers x set archived_at = now(), archived_by = auth.uid(), archive_reason = v_reason,
           status = case when t.status = 'published' then 'unlisted' else t.status end, updated_at = now()
     where x.id = t.id;
    update public.role_invitations i set status = 'revoked', revoked_at = now()
     where i.teacher_id = t.id and i.status = 'pending';
  else
    if t.archived_at is null then return jsonb_build_object('reason', 'not_archived'); end if;
    update public.teachers x set archived_at = null, archived_by = null, archive_reason = null,
           status = case when t.status = 'published' then 'unlisted' else t.status end, updated_at = now()
     where x.id = t.id;
  end if;
  perform public.admin_audit(case when p_archive then 'archive' else 'restore' end, 'teacher', t.id, null,
                             v_reason, jsonb_build_object('status_before', t.status));
  return jsonb_build_object('outcome', case when p_archive then 'archived' else 'restored' end);
end;
$$;

create function public.admin_disconnect_teacher_account(p_teacher_id text, p_reason text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  v_reason text := btrim(coalesce(p_reason, ''));
  v_grants integer;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if char_length(v_reason) not between 3 and 500 then return jsonb_build_object('reason', 'reason_required'); end if;
  perform 1 from public.teachers t where t.id = p_teacher_id for update;
  if not found then return jsonb_build_object('reason', 'not_found'); end if;
  if exists (select 1 from public.role_grants r where r.teacher_id = p_teacher_id and r.status = 'active'
                and r.account_id = auth.uid()) then
    return jsonb_build_object('reason', 'not_yourself');
  end if;
  update public.role_grants r set status = 'revoked', revoked_at = now()
   where r.teacher_id = p_teacher_id and r.role = 'teacher' and r.status = 'active';
  get diagnostics v_grants = row_count;
  update public.teachers t set account_id = null, updated_at = now() where t.id = p_teacher_id;
  update public.role_invitations i set status = 'revoked', revoked_at = now()
   where i.teacher_id = p_teacher_id and i.status = 'pending';
  perform public.admin_audit('disconnect', 'teacher', p_teacher_id, null, v_reason,
                             jsonb_build_object('grants_revoked', v_grants));
  return jsonb_build_object('outcome', 'disconnected', 'grants_revoked', v_grants);
end;
$$;

-- What a teacher profile is part of, and why it cannot be deleted.
create function public.teacher_dependencies(p_teacher_id text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with d as (
    select
      (select count(*) from public.offerings o where o.teacher_id = p_teacher_id) as classes,
      (select count(*) from public.booking_periods p join public.offerings o on o.id = p.offering_id
        where o.teacher_id = p_teacher_id) as periods,
      (select count(*) from public.bookings b join public.booking_periods p on p.id = b.period_id
         join public.offerings o on o.id = p.offering_id where o.teacher_id = p_teacher_id) as bookings,
      (select count(*) from public.attendance_records a join public.bookings b on b.id = a.booking_id
         join public.booking_periods p on p.id = b.period_id join public.offerings o on o.id = p.offering_id
        where o.teacher_id = p_teacher_id) as attendance,
      (select count(*) from public.payment_records m join public.bookings b on b.id = m.booking_id
         join public.booking_periods p on p.id = b.period_id join public.offerings o on o.id = p.offering_id
        where o.teacher_id = p_teacher_id) as receipts,
      (select count(*) from public.teacher_center_affiliations a where a.teacher_id = p_teacher_id) as affiliations,
      (select count(*) from public.role_grants r where r.teacher_id = p_teacher_id) as access_grants,
      (select count(*) from public.role_invitations i where i.teacher_id = p_teacher_id) as invitations,
      (select count(*) from public.audit_log l where l.entity = 'teacher' and l.entity_id = p_teacher_id) as audit_entries,
      (select t.archived_at is null from public.teachers t where t.id = p_teacher_id) as not_archived
  )
  select jsonb_build_object(
    'classes', d.classes, 'periods', d.periods, 'bookings', d.bookings, 'attendance', d.attendance,
    'receipts', d.receipts, 'affiliations', d.affiliations, 'access_grants', d.access_grants,
    'invitations', d.invitations, 'audit_entries', d.audit_entries,
    'blockers', to_jsonb(array_remove(array[
      case when d.not_archived then 'not_archived' end,
      case when d.classes > 0 then 'has_classes' end,
      case when d.affiliations > 0 then 'has_center_history' end,
      case when d.access_grants > 0 then 'has_access_history' end], null)))
    from d
$$;
revoke all on function public.teacher_dependencies(text) from public, anon, authenticated;

create function public.admin_teacher_lifecycle(p_teacher_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  t public.teachers%rowtype;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  select * into t from public.teachers x where x.id = p_teacher_id;
  if t.id is null then return jsonb_build_object('reason', 'not_found'); end if;
  return jsonb_build_object('outcome', 'lifecycle',
    'archived_at', t.archived_at, 'archive_reason', t.archive_reason,
    'account', case
      when exists (select 1 from public.role_grants r where r.teacher_id = t.id and r.role = 'teacher'
                     and r.status = 'active') then 'linked'
      when exists (select 1 from public.role_invitations i where i.teacher_id = t.id and i.status = 'pending'
                     and i.expires_at > public.app_now()) then 'invited'
      else 'none' end,
    'dependencies', public.teacher_dependencies(t.id));
end;
$$;

create function public.admin_delete_teacher(p_teacher_id text, p_confirm_name text, p_reason text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate(true);
  t public.teachers%rowtype;
  v_reason text := btrim(coalesce(p_reason, ''));
  v_blockers jsonb;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if char_length(v_reason) not between 3 and 500 then return jsonb_build_object('reason', 'reason_required'); end if;
  select * into t from public.teachers x where x.id = p_teacher_id for update;
  if t.id is null then return jsonb_build_object('reason', 'not_found'); end if;
  v_blockers := public.teacher_dependencies(t.id) -> 'blockers';
  if jsonb_array_length(v_blockers) > 0 then
    return jsonb_build_object('reason', 'has_dependencies', 'blockers', v_blockers);
  end if;
  if btrim(coalesce(p_confirm_name, '')) <> btrim(t.name) then
    return jsonb_build_object('reason', 'name_mismatch');
  end if;
  perform public.admin_audit('delete', 'teacher', t.id, null, v_reason,
                             jsonb_build_object('name', t.name, 'is_demo', t.is_demo, 'created_at', t.created_at));
  delete from public.teachers x where x.id = t.id;
  return jsonb_build_object('outcome', 'deleted');
end;
$$;

-- The list: archived profiles are left out unless asked for.
create or replace function public.admin_teachers(p_search text, p_filter text, p_offset integer, p_limit integer)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  today date := public.cairo_today(public.app_now());
  v_total integer;
  v jsonb;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  with base as (
    select t.*, s.name as subject_name,
           exists (select 1 from public.role_grants r where r.teacher_id = t.id and r.status = 'active'
                     and r.role = 'teacher') as linked,
           (select count(*) from public.teacher_center_affiliations af
             where af.teacher_id = t.id and af.status = 'active') as centers,
           (select count(*) from public.offerings o where o.teacher_id = t.id and o.status = 'published') as classes_listed,
           (select count(*) from public.bookings bk join public.booking_periods p on p.id = bk.period_id
               join public.offerings o on o.id = p.offering_id
             where o.teacher_id = t.id and bk.status = 'confirmed' and p.ends_on >= today) as enrollments
      from public.teachers t join public.subjects s on s.id = t.main_subject_id
     where (not public.catalog_real_only() or not t.is_demo)
       and (btrim(coalesce(p_search, '')) = '' or t.name ilike public.like_pattern(p_search))
  ), filtered as (
    select * from base
     where case coalesce(p_filter, 'all')
             when 'archived' then archived_at is not null
             when 'active' then archived_at is null and suspended_at is null and status = 'published'
             when 'unpublished' then archived_at is null and status <> 'published'
             when 'draft' then archived_at is null and status = 'draft'
             when 'published' then status = 'published'
             when 'to_verify' then archived_at is null and verification_status = 'pending'
             when 'verified' then archived_at is null and verification_status = 'verified'
             when 'suspended' then archived_at is null and suspended_at is not null
             when 'unlinked' then archived_at is null and not linked
             when 'demo' then is_demo
             else archived_at is null end
  )
  select (select count(*) from filtered),
         coalesce((select jsonb_agg(jsonb_build_object('id', f.id, 'name', f.name, 'subject', f.subject_name,
             'status', f.status, 'verification', f.verification_status, 'suspended', f.suspended_at is not null,
             'archived', f.archived_at is not null,
             'is_demo', f.is_demo, 'linked', f.linked, 'centers', f.centers, 'classes_listed', f.classes_listed,
             'enrollments', f.enrollments, 'created_at', f.created_at) order by f.name)
           from (select * from filtered order by name offset greatest(coalesce(p_offset, 0), 0)
                  limit public.page_limit(p_limit)) f), '[]'::jsonb)
    into v_total, v;
  return jsonb_build_object('outcome', 'page', 'total', v_total, 'rows', v);
end;
$$;

revoke all on function public.admin_archive_teacher(text, boolean, text) from public, anon;
revoke all on function public.admin_disconnect_teacher_account(text, text) from public, anon;
revoke all on function public.admin_teacher_lifecycle(text) from public, anon;
revoke all on function public.admin_delete_teacher(text, text, text) from public, anon;
grant execute on function public.admin_archive_teacher(text, boolean, text) to authenticated;
grant execute on function public.admin_disconnect_teacher_account(text, text) to authenticated;
grant execute on function public.admin_teacher_lifecycle(text) to authenticated;
grant execute on function public.admin_delete_teacher(text, text, text) to authenticated;

commit;
