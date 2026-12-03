-- Real-catalog mode (3 Dec 2026).
--
-- WHY
-- The owner is refining Thanawia on the existing development project with REAL
-- centers, teachers, branches and classes entered through the dashboards. The
-- fictional fixtures (is_demo = true) stay in the database for tests, but must
-- never appear in discovery, search, the student's own lists or the
-- administrator's counts when the application runs in real-catalog mode.
--
-- HOW
--   * A request says it wants the real catalog with the header
--     `x-thanawia-catalog: real` (the applications send it when built with
--     CATALOG_MODE=real). public.catalog_real_only() reads it. The header can only
--     HIDE fictional rows, never reveal anything: a client may always ask to see
--     less, so a spoofed header is harmless.
--   * Every table that has an is_demo column gets a RESTRICTIVE select policy
--     (it is ANDed with the existing policies): in real mode its fictional rows
--     do not exist for anybody who reads through row level security (students,
--     center and teacher dashboards, anonymous visitors). Tables without the
--     column follow their parent through the existing policies.
--   * The administrator functions (security definer, so row level security does
--     not apply to them) apply the same rule where they list or count records.
--   * Without the header nothing changes: the testing configuration sees
--     everything exactly as before.
--
-- NOT a production activation: platform_flags.environment stays 'development'.
-- Migration 36's production protections are untouched. The generated function
-- bodies below come from tool/build/gen_real_catalog_migration.py.

begin;

create function public.catalog_real_only()
returns boolean
language plpgsql
stable
set search_path = ''
as $$
begin
  return coalesce(
    nullif(current_setting('request.headers', true), '')::jsonb ->> 'x-thanawia-catalog', '') = 'real';
exception when others then
  return false;
end;
$$;
revoke all on function public.catalog_real_only() from public, anon, authenticated;
grant execute on function public.catalog_real_only() to anon, authenticated;

do $$
declare
  t record;
begin
  for t in
    select c.table_name
      from information_schema.columns c
      join information_schema.tables x
        on x.table_schema = c.table_schema and x.table_name = c.table_name
     where c.table_schema = 'public' and c.column_name = 'is_demo'
       and x.table_type = 'BASE TABLE'
  loop
    execute format(
      'create policy real_catalog_hides_fictional on public.%I as restrictive for select '
      'to anon, authenticated using (not is_demo or not (select public.catalog_real_only()))',
      t.table_name);
  end loop;
end
$$;

create or replace function public.admin_centers(p_search text, p_filter text, p_offset integer, p_limit integer)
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
    select c.*,
           (select count(*) from public.branches b where b.center_id = c.id) as branches,
           (select count(*) from public.offerings o join public.branches b on b.id = o.branch_id
             where b.center_id = c.id and o.status = 'published') as classes_listed,
           (select count(*) from public.role_grants r where r.center_id = c.id and r.status = 'active'
               and r.role = 'center_owner') as owners,
           (select count(*) from public.role_grants r where r.center_id = c.id and r.status = 'active'
               and r.role = 'center_staff') as staff,
           (select count(*) from public.bookings bk join public.booking_periods p on p.id = bk.period_id
               join public.offerings o on o.id = p.offering_id join public.branches b on b.id = o.branch_id
             where b.center_id = c.id and bk.status = 'confirmed' and p.ends_on >= today) as enrollments
      from public.centers c
     where (not public.catalog_real_only() or not c.is_demo)
       and (btrim(coalesce(p_search, '')) = '' or c.name ilike public.like_pattern(p_search))
  ), filtered as (
    select * from base
     where case coalesce(p_filter, 'all')
             when 'draft' then status = 'draft'
             when 'published' then status = 'published'
             when 'unlisted' then status = 'unlisted' and suspended_at is null
             when 'to_verify' then verification_status = 'pending'
             when 'verified' then verification_status = 'verified'
             when 'suspended' then suspended_at is not null
             when 'demo' then is_demo
             else true end
  )
  select (select count(*) from filtered),
         coalesce((select jsonb_agg(jsonb_build_object('id', f.id, 'name', f.name, 'status', f.status,
             'verification', f.verification_status, 'suspended', f.suspended_at is not null,
             'is_demo', f.is_demo, 'branches', f.branches, 'classes_listed', f.classes_listed,
             'owners', f.owners, 'staff', f.staff, 'enrollments', f.enrollments, 'created_at', f.created_at)
             order by f.name)
           from (select * from filtered order by name offset greatest(coalesce(p_offset, 0), 0)
                  limit public.page_limit(p_limit)) f), '[]'::jsonb)
    into v_total, v;
  return jsonb_build_object('outcome', 'page', 'total', v_total, 'rows', v);
end;
$$;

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
             when 'draft' then status = 'draft'
             when 'published' then status = 'published'
             when 'to_verify' then verification_status = 'pending'
             when 'verified' then verification_status = 'verified'
             when 'suspended' then suspended_at is not null
             when 'unlinked' then not linked
             when 'demo' then is_demo
             else true end
  )
  select (select count(*) from filtered),
         coalesce((select jsonb_agg(jsonb_build_object('id', f.id, 'name', f.name, 'subject', f.subject_name,
             'status', f.status, 'verification', f.verification_status, 'suspended', f.suspended_at is not null,
             'is_demo', f.is_demo, 'linked', f.linked, 'centers', f.centers, 'classes_listed', f.classes_listed,
             'enrollments', f.enrollments, 'created_at', f.created_at) order by f.name)
           from (select * from filtered order by name offset greatest(coalesce(p_offset, 0), 0)
                  limit public.page_limit(p_limit)) f), '[]'::jsonb)
    into v_total, v;
  return jsonb_build_object('outcome', 'page', 'total', v_total, 'rows', v);
end;
$$;

create or replace function public.admin_branches(p_search text, p_center_id text, p_offset integer, p_limit integer)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  v_total integer;
  v jsonb;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  with filtered as (
    select b.*, c.name as center_name, a.name as area_name,
           (select count(*) from public.offerings o where o.branch_id = b.id and o.status = 'published') as classes_listed
      from public.branches b join public.centers c on c.id = b.center_id join public.areas a on a.id = b.area_id
     where (not public.catalog_real_only() or not b.is_demo)
       and (p_center_id is null or b.center_id = p_center_id)
       and (btrim(coalesce(p_search, '')) = '' or (b.name || ' ' || c.name || ' ' || a.name) ilike public.like_pattern(p_search))
  )
  select (select count(*) from filtered),
         coalesce((select jsonb_agg(jsonb_build_object('id', f.id, 'name', f.name, 'center_id', f.center_id,
             'center_name', f.center_name, 'area', f.area_name, 'address', f.address, 'status', f.status,
             'is_demo', f.is_demo, 'classes_listed', f.classes_listed, 'verified_on', f.verified_on)
             order by f.center_name, f.name)
           from (select * from filtered order by center_name, name offset greatest(coalesce(p_offset, 0), 0)
                  limit public.page_limit(p_limit)) f), '[]'::jsonb)
    into v_total, v;
  return jsonb_build_object('outcome', 'page', 'total', v_total, 'rows', v);
end;
$$;

create or replace function public.admin_classes(p_search text, p_center_id text, p_status text, p_offset integer, p_limit integer)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  now_at timestamptz := public.app_now();
  today date := public.cairo_today(public.app_now());
  v_total integer;
  v jsonb;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  with filtered as (
    select o.*, public.class_title(o) as title, c.id as center_id, c.name as center_name, b.name as branch_name,
           coalesce(gs.bookings_enabled, false) as bookings_enabled
      from public.offerings o
      left join public.branches b on b.id = o.branch_id
      left join public.centers c on c.id = b.center_id
      left join public.group_booking_settings gs on gs.offering_id = o.id
     where (not public.catalog_real_only() or not o.is_demo)
       and (p_center_id is null or c.id = p_center_id)
       and (coalesce(p_status, 'all') = 'all' or o.status = p_status
            or (p_status = 'unclassified' and o.system_id is null))
       and (btrim(coalesce(p_search, '')) = '' or (public.class_title(o) || ' ' || coalesce(c.name, ''))
                                                    ilike public.like_pattern(p_search))
  )
  select (select count(*) from filtered),
         coalesce((select jsonb_agg(jsonb_build_object('id', f.id, 'title', f.title, 'center_id', f.center_id,
             'center_name', f.center_name, 'branch', f.branch_name, 'status', f.status,
             'bookings_enabled', f.bookings_enabled, 'is_demo', f.is_demo,
             'subject_id', f.subject_id,
             'grades', coalesce((select jsonb_agg(jsonb_build_object('id', g.id, 'name', g.name) order by g.level)
                 from public.offering_grades og join public.grades g on g.id = og.grade_id
                where og.offering_id = f.id), '[]'::jsonb),
             'classification', (select public.offering_classification(x) from public.offerings x where x.id = f.id),
             'suggestions', case when f.system_id is null then public.classification_suggestions(f.id) end,
             'periods', coalesce((select jsonb_agg(jsonb_build_object('label', p.label, 'starts_on', p.starts_on,
                 'ends_on', p.ends_on, 'quota', p.quota,
                 'confirmed', (select count(*) from public.bookings bk where bk.period_id = p.id and bk.status = 'confirmed'),
                 'held', (select count(*) from public.bookings bk where bk.period_id = p.id and bk.status = 'pending'
                            and now_at < bk.hold_ends_at),
                 'seats_left', (select a.seats_left from public.period_availability(p.id) a)) order by p.starts_on)
               from public.booking_periods p where p.offering_id = f.id and p.ends_on >= today), '[]'::jsonb))
             order by f.center_name, f.title)
           from (select * from filtered order by center_name, title offset greatest(coalesce(p_offset, 0), 0)
                  limit public.page_limit(p_limit)) f), '[]'::jsonb)
    into v_total, v;
  return jsonb_build_object('outcome', 'page', 'total', v_total, 'rows', v);
end;
$$;

create or replace function public.admin_registrations(p_search text, p_status text, p_center_id text, p_offset integer, p_limit integer)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  v_total integer;
  v jsonb;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  with filtered as (
    select r.id, r.status, r.submitted_at, r.decided_at, r.academic_year_id, r.version, r.student_id,
           sp.first_name || ' ' || sp.last_name as student_name, c.id as center_id, c.name as center_name
      from public.registrations r
      join public.student_profiles sp on sp.id = r.student_id
      join public.centers c on c.id = r.center_id
     where (not public.catalog_real_only() or not r.is_demo)
       and (p_center_id is null or c.id = p_center_id)
       and (coalesce(p_status, 'all') = 'all' or r.status = p_status)
       and (btrim(coalesce(p_search, '')) = '' or (sp.first_name || ' ' || sp.last_name || ' ' || c.name)
                                                    ilike public.like_pattern(p_search))
  )
  select (select count(*) from filtered),
         coalesce((select jsonb_agg(jsonb_build_object('id', f.id, 'student_id', f.student_id,
             'student_name', f.student_name, 'center_id', f.center_id, 'center_name', f.center_name,
             'year', f.academic_year_id, 'status', f.status, 'version', f.version,
             'submitted_at', f.submitted_at, 'decided_at', f.decided_at) order by f.submitted_at desc)
           from (select * from filtered order by submitted_at desc offset greatest(coalesce(p_offset, 0), 0)
                  limit public.page_limit(p_limit)) f), '[]'::jsonb)
    into v_total, v;
  return jsonb_build_object('outcome', 'page', 'total', v_total, 'rows', v);
end;
$$;

create or replace function public.admin_bookings(p_search text, p_status text, p_center_id text, p_offset integer, p_limit integer)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  now_at timestamptz := public.app_now();
  v_total integer;
  v jsonb;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  with base as (
    select b.id, b.student_id, public.booking_outcome(b, now_at) as outcome, b.requested_at, b.decided_at,
           b.hold_ends_at, b.payment_status, b.ended_by,
           sp.first_name || ' ' || sp.last_name as student_name, public.class_title(o) as class_title,
           c.id as center_id, c.name as center_name, p.label as period_label
      from public.bookings b
      join public.student_profiles sp on sp.id = b.student_id
      join public.booking_periods p on p.id = b.period_id
      join public.offerings o on o.id = p.offering_id
      left join public.branches br on br.id = o.branch_id
      left join public.centers c on c.id = br.center_id
     where (not public.catalog_real_only() or not b.is_demo)
       and (p_center_id is null or c.id = p_center_id)
       and (btrim(coalesce(p_search, '')) = ''
            or (sp.first_name || ' ' || sp.last_name || ' ' || public.class_title(o) || ' ' || coalesce(c.name, ''))
               ilike public.like_pattern(p_search))
  ), filtered as (
    select * from base
     where coalesce(p_status, 'all') = 'all' or outcome = case p_status when 'waiting' then 'pending' else p_status end
  )
  select (select count(*) from filtered),
         coalesce((select jsonb_agg(jsonb_build_object('id', f.id, 'student_id', f.student_id,
             'student_name', f.student_name, 'class_title', f.class_title, 'center_id', f.center_id,
             'center_name', f.center_name, 'period', f.period_label, 'status', f.outcome,
             'requested_at', f.requested_at, 'decided_at', f.decided_at, 'hold_ends_at', f.hold_ends_at,
             'payment_status', f.payment_status, 'ended_by', f.ended_by) order by f.requested_at desc)
           from (select * from filtered order by requested_at desc offset greatest(coalesce(p_offset, 0), 0)
                  limit public.page_limit(p_limit)) f), '[]'::jsonb)
    into v_total, v;
  return jsonb_build_object('outcome', 'page', 'total', v_total, 'rows', v);
end;
$$;

create or replace function public.admin_queues()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  now_at timestamptz := public.app_now();
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  return jsonb_build_object(
    'outcome', 'queues',
    'centers_to_verify', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name,
        'status', c.status, 'is_demo', c.is_demo, 'since', c.created_at) order by c.created_at)
      from public.centers c where c.verification_status = 'pending' and c.suspended_at is null and (not public.catalog_real_only() or not c.is_demo)), '[]'::jsonb),
    'teachers_to_verify', coalesce((select jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name,
        'status', t.status, 'is_demo', t.is_demo, 'since', t.created_at) order by t.created_at)
      from public.teachers t where t.verification_status = 'pending' and t.suspended_at is null and (not public.catalog_real_only() or not t.is_demo)), '[]'::jsonb),
    'invitations_expiring', coalesce((select jsonb_agg(x order by x ->> 'expires_at') from (
        select jsonb_build_object('id', i.id, 'kind', i.role, 'email', i.email, 'expires_at', i.expires_at,
               'target', coalesce((select c.name from public.centers c where c.id = i.center_id),
                                  (select t.name from public.teachers t where t.id = i.teacher_id), 'Thanawia')) x
          from public.role_invitations i
         where i.status = 'pending' and i.expires_at > now_at and i.expires_at <= now_at + interval '48 hours'
        union all
        select jsonb_build_object('id', s.id, 'kind', 'center_staff', 'email', s.email, 'expires_at', s.expires_at,
               'target', (select c.name from public.centers c where c.id = s.center_id))
          from public.staff_invitations s
         where s.status = 'pending' and s.expires_at > now_at and s.expires_at <= now_at + interval '48 hours') q), '[]'::jsonb),
    'requests_waiting', coalesce((select jsonb_agg(jsonb_build_object('center_id', q.center_id,
        'center_name', q.center_name, 'waiting', q.n, 'oldest', q.oldest) order by q.oldest)
      from (select c.id as center_id, c.name as center_name, count(*) as n, min(b.requested_at) as oldest
              from public.bookings b
              join public.booking_periods p on p.id = b.period_id
              join public.offerings o on o.id = p.offering_id
              join public.branches br on br.id = o.branch_id
              join public.centers c on c.id = br.center_id
             where b.status = 'pending' and now_at < b.hold_ends_at
               and b.requested_at <= now_at - interval '24 hours' and (not public.catalog_real_only() or not b.is_demo)
             group by c.id, c.name) q), '[]'::jsonb),
    'security_events', coalesce((select jsonb_agg(jsonb_build_object('at', a.at, 'action', a.action,
        'entity', a.entity, 'entity_id', a.entity_id, 'reason', a.reason,
        'actor', (select u.email from auth.users u where u.id = a.actor)) order by a.at desc)
      from (select * from public.audit_log a
             where a.at >= now_at - interval '14 days'
               and (a.entity in ('role_grant', 'account', 'role_invitation') or a.action in ('suspend', 'reactivate'))
             order by a.at desc limit 20) a), '[]'::jsonb));
end;
$$;

create or replace function public.admin_overview()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  now_at timestamptz := public.app_now();
  today date := public.cairo_today(public.app_now());
  v jsonb;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  with students as (select s.account_id from public.student_account_ids() s),
  live as (
    select p.id, p.quota, a.seats_left,
           (select count(*) from public.bookings b where b.period_id = p.id and b.status = 'confirmed') as confirmed,
           (select count(*) from public.bookings b
             where b.period_id = p.id and b.status = 'pending' and now_at < b.hold_ends_at) as held
      from public.booking_periods p
      join public.offerings o on o.id = p.offering_id and o.status = 'published' and (not public.catalog_real_only() or not o.is_demo)
      left join lateral public.period_availability(p.id) a on true
     where p.ends_on >= today)
  select jsonb_build_object(
    'student_accounts', (select count(*) from students),
    'students_signed_in_30_days', (select count(*) from students s join auth.users u on u.id = s.account_id
                                    where u.last_sign_in_at >= now_at - interval '30 days'),
    'students_active', (select count(distinct b.student_id) from public.bookings b
                          join public.booking_periods p on p.id = b.period_id
                         where b.status = 'confirmed' and p.ends_on >= today and (not public.catalog_real_only() or not b.is_demo)),
    'teachers', (select count(*) from public.teachers where (not public.catalog_real_only() or not teachers.is_demo)),
    'teachers_listed', (select count(*) from public.teachers where status = 'published' and (not public.catalog_real_only() or not teachers.is_demo)),
    'teachers_linked', (select count(distinct g.teacher_id) from public.role_grants g
                         where g.role = 'teacher' and g.status = 'active'
                           and (not public.catalog_real_only() or exists (select 1 from public.teachers t where t.id = g.teacher_id and not t.is_demo))),
    'centers', (select count(*) from public.centers where (not public.catalog_real_only() or not centers.is_demo)),
    'centers_listed', (select count(*) from public.centers where status = 'published' and (not public.catalog_real_only() or not centers.is_demo)),
    'centers_suspended', (select count(*) from public.centers where suspended_at is not null and (not public.catalog_real_only() or not centers.is_demo)),
    'branches', (select count(*) from public.branches where (not public.catalog_real_only() or not branches.is_demo)),
    'branches_listed', (select count(*) from public.branches where status = 'published' and (not public.catalog_real_only() or not branches.is_demo)),
    'classes_listed', (select count(*) from public.offerings where status = 'published' and (not public.catalog_real_only() or not offerings.is_demo)),
    'registrations_pending', (select count(*) from public.registrations where status = 'pending' and (not public.catalog_real_only() or not registrations.is_demo)),
    'registrations_confirmed', (select count(*) from public.registrations where status = 'confirmed' and (not public.catalog_real_only() or not registrations.is_demo)),
    'bookings_waiting', (select count(*) from public.bookings where status = 'pending' and now_at < hold_ends_at and (not public.catalog_real_only() or not bookings.is_demo)),
    'bookings_confirmed', (select count(*) from public.bookings where status = 'confirmed' and (not public.catalog_real_only() or not bookings.is_demo)),
    'bookings_rejected', (select count(*) from public.bookings where status = 'rejected' and (not public.catalog_real_only() or not bookings.is_demo)),
    'bookings_canceled', (select count(*) from public.bookings b where b.status = 'canceled' and not b.expired_hold and (not public.catalog_real_only() or not b.is_demo)),
    'bookings_expired', (select count(*) from public.bookings b
                          where ((b.status = 'pending' and now_at >= b.hold_ends_at)
                             or (b.status = 'canceled' and b.expired_hold)) and (not public.catalog_real_only() or not b.is_demo)),
    'seats_quota', (select coalesce(sum(quota), 0) from live),
    'seats_confirmed', (select coalesce(sum(confirmed), 0) from live),
    'seats_held', (select coalesce(sum(held), 0) from live),
    'seats_available', (select coalesce(sum(seats_left), 0) from live),
    'centers_to_verify', (select count(*) from public.centers where verification_status = 'pending' and suspended_at is null and (not public.catalog_real_only() or not centers.is_demo)),
    'teachers_to_verify', (select count(*) from public.teachers where verification_status = 'pending' and suspended_at is null and (not public.catalog_real_only() or not teachers.is_demo)),
    'invitations_pending', (select count(*) from public.role_invitations where status = 'pending' and expires_at > now_at)
                         + (select count(*) from public.staff_invitations where status = 'pending' and expires_at > now_at),
    'accounts_suspended', (select count(*) from public.account_suspensions where lifted_at is null)
  ) into v;
  return jsonb_build_object(
    'outcome', 'overview', 'metrics', v,
    'attention', public.admin_queues(),
    'recent', coalesce((select jsonb_agg(jsonb_build_object('at', a.at, 'action', a.action, 'entity', a.entity,
        'entity_id', a.entity_id, 'reason', a.reason, 'center_name', c.name,
        'actor', (select u.email from auth.users u where u.id = a.actor)) order by a.at desc)
      from (select * from public.audit_log order by at desc, id desc limit 12) a
      left join public.centers c on c.id = a.center_id), '[]'::jsonb));
end;
$$;

create or replace function public.admin_report(p_from date, p_to date, p_center_id text, p_area_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  now_at timestamptz := public.app_now();
  today date := public.cairo_today(public.app_now());
  v_requests jsonb;
  v_active jsonb;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if p_from is null or p_to is null or p_to < p_from or p_to - p_from > 366 then
    return jsonb_build_object('reason', 'invalid_range');
  end if;

  with req as (
    select b.*, c.id as center_id, br.area_id
      from public.bookings b
      join public.booking_periods p on p.id = b.period_id
      join public.offerings o on o.id = p.offering_id
      left join public.branches br on br.id = o.branch_id
      left join public.centers c on c.id = br.center_id
     where (b.requested_at at time zone 'Africa/Cairo')::date between p_from and p_to
       and (p_center_id is null or c.id = p_center_id)
       and (p_area_id is null or br.area_id = p_area_id)
       and (not public.catalog_real_only() or not o.is_demo)
  )
  select jsonb_build_object(
    'requests', count(*),
    'confirmed', count(*) filter (where status = 'confirmed'),
    'rejected', count(*) filter (where status = 'rejected'),
    'canceled', count(*) filter (where status = 'canceled' and not expired_hold),
    'expired', count(*) filter (where (status = 'pending' and now_at >= hold_ends_at)
                                   or (status = 'canceled' and expired_hold)),
    'waiting', count(*) filter (where status = 'pending' and now_at < hold_ends_at),
    'unique_students', count(distinct student_id))
    into v_requests from req;

  with act as (
    select b.student_id, c.name as center_name, t.name as teacher_name, s.name as subject_name,
           a.name as area_name
      from public.bookings b
      join public.booking_periods p on p.id = b.period_id
      join public.offerings o on o.id = p.offering_id
      join public.teachers t on t.id = o.teacher_id
      join public.subjects s on s.id = o.subject_id
      left join public.branches br on br.id = o.branch_id
      left join public.centers c on c.id = br.center_id
      left join public.areas a on a.id = br.area_id
     where b.status = 'confirmed' and p.ends_on >= today
       and (p_center_id is null or c.id = p_center_id)
       and (p_area_id is null or br.area_id = p_area_id)
       and (not public.catalog_real_only() or not o.is_demo)
  )
  select jsonb_build_object(
    'enrollments', (select count(*) from act),
    'unique_students', (select count(distinct student_id) from act),
    'by_center', coalesce((select jsonb_agg(jsonb_build_object('name', x.k, 'enrollments', x.n, 'students', x.u)
        order by x.n desc, x.k) from (select coalesce(center_name, 'Online') k, count(*) n,
        count(distinct student_id) u from act group by 1) x), '[]'::jsonb),
    'by_teacher', coalesce((select jsonb_agg(jsonb_build_object('name', x.k, 'enrollments', x.n, 'students', x.u)
        order by x.n desc, x.k) from (select teacher_name k, count(*) n, count(distinct student_id) u
        from act group by 1) x), '[]'::jsonb),
    'by_subject', coalesce((select jsonb_agg(jsonb_build_object('name', x.k, 'enrollments', x.n, 'students', x.u)
        order by x.n desc, x.k) from (select subject_name k, count(*) n, count(distinct student_id) u
        from act group by 1) x), '[]'::jsonb),
    'by_area', coalesce((select jsonb_agg(jsonb_build_object('name', x.k, 'enrollments', x.n, 'students', x.u)
        order by x.n desc, x.k) from (select coalesce(area_name, 'Online') k, count(*) n,
        count(distinct student_id) u from act group by 1) x), '[]'::jsonb))
    into v_active;

  return jsonb_build_object(
    'outcome', 'report', 'from', p_from, 'to', p_to,
    'requests', v_requests,
    'active', v_active,
    'weeks', coalesce((select jsonb_agg(jsonb_build_object(
        'week_start', w.d,
        'students', (select count(*) from public.student_account_ids() s join auth.users u on u.id = s.account_id
                      where (u.created_at at time zone 'Africa/Cairo')::date between greatest(w.d, p_from) and least(w.d + 6, p_to)),
        'teachers', (select count(*) from public.teachers t
                      where (t.created_at at time zone 'Africa/Cairo')::date between greatest(w.d, p_from) and least(w.d + 6, p_to)),
        'centers', (select count(*) from public.centers c
                      where (c.created_at at time zone 'Africa/Cairo')::date between greatest(w.d, p_from) and least(w.d + 6, p_to)),
        'registrations', (select count(*) from public.registrations r
                           where (p_center_id is null or r.center_id = p_center_id)
                             and (r.submitted_at at time zone 'Africa/Cairo')::date between greatest(w.d, p_from) and least(w.d + 6, p_to)),
        'bookings', (select count(*) from public.bookings b
                       join public.booking_periods p on p.id = b.period_id
                       join public.offerings o on o.id = p.offering_id
                       left join public.branches br on br.id = o.branch_id
                      where (p_center_id is null or br.center_id = p_center_id)
                        and (p_area_id is null or br.area_id = p_area_id)
       and (not public.catalog_real_only() or not o.is_demo)
                        and (b.requested_at at time zone 'Africa/Cairo')::date between greatest(w.d, p_from) and least(w.d + 6, p_to)))
        order by w.d)
      from (select generate_series(p_from - ((extract(isodow from p_from)::int + 1) % 7), p_to,
                                   interval '7 days')::date as d) w), '[]'::jsonb),
    'occupancy', coalesce((select jsonb_agg(x order by (x ->> 'fill')::numeric desc nulls last) from (
        select jsonb_build_object('title', public.class_title(o), 'center', c.name, 'period', p.label,
               'quota', p.quota,
               'confirmed', (select count(*) from public.bookings b where b.period_id = p.id and b.status = 'confirmed'),
               'held', (select count(*) from public.bookings b where b.period_id = p.id and b.status = 'pending'
                          and now_at < b.hold_ends_at),
               'seats_left', (select a.seats_left from public.period_availability(p.id) a),
               'fill', case when p.quota > 0 then round((select count(*) from public.bookings b
                         where b.period_id = p.id and b.status = 'confirmed')::numeric / p.quota, 3) end) x
          from public.booking_periods p
          join public.offerings o on o.id = p.offering_id and o.status = 'published'
          left join public.branches br on br.id = o.branch_id
          left join public.centers c on c.id = br.center_id
         where p.ends_on >= today
           and (p_center_id is null or c.id = p_center_id)
           and (p_area_id is null or br.area_id = p_area_id)
       and (not public.catalog_real_only() or not o.is_demo)
         limit 200) q), '[]'::jsonb));
end;
$$;

commit;
