-- Thanawia: the operations of the Admin Dashboard (Phase 6).
--
-- Every function starts with admin_gate(): an active administrator grant, a
-- session at aal2 (two-step verification) and, where marked, the platform
-- owner level. Every change is audited (admin_audit) with its reason; reads
-- of one student's or one booking's details are audited as views. Nothing
-- here writes a registration or booking status except admin_cancel_booking,
-- the one exceptional intervention (platform owners, a reason, an audit
-- entry, the same locks and seat rules as the center's cancellation).
--
-- Business rules recorded here:
-- * Publishing a center or a teacher needs verification (fictional demo
--   records are exempt) and no suspension.
-- * Suspending a center or a teacher (platform owners, with a reason) hides it
--   from students (status `unlisted`) and refuses new booking requests for its
--   classes. Existing registrations and bookings are NOT canceled: the
--   center's staff keep their access to look after current students. A
--   suspended teacher's own account loses Teacher Dashboard access.
--   Reactivating restores the status it had before.
-- * Suspending an account (students: any administrator; accounts with a
--   role: platform owners) bans it in Auth, ends its sessions and removes its
--   roles from every check. Nobody suspends themselves; the last platform owner
--   cannot be suspended, demoted or revoked.
-- * Administrators are made only by invitation from a platform owner, always
--   at the staff level; only a platform owner raises staff to owner.
-- * Catalog changes are for platform owners; items are deactivated, never
--   deleted.

begin;

-- A suspended teacher's account loses access (on top of migration 16).
create or replace function public.is_teacher_account(p_teacher_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.role_grants g
     where g.account_id = auth.uid() and g.status = 'active'
       and g.role = 'teacher' and g.teacher_id = p_teacher_id
  ) and not public.is_suspended(auth.uid())
    and not exists (select 1 from public.teachers t where t.id = p_teacher_id and t.suspended_at is not null)
$$;

-- No new booking request in a suspended center's or teacher's class.
create function public.refuse_bookings_when_suspended()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if exists (select 1 from public.booking_periods p
               join public.offerings o on o.id = p.offering_id
               left join public.branches b on b.id = o.branch_id
               left join public.centers c on c.id = b.center_id
               join public.teachers t on t.id = o.teacher_id
              where p.id = new.period_id
                and (c.suspended_at is not null or t.suspended_at is not null)) then
    raise exception 'this class is not taking bookings' using errcode = '23514';
  end if;
  return new;
end;
$$;
revoke all on function public.refuse_bookings_when_suspended() from public, anon, authenticated;
create trigger bookings_refuse_when_suspended before insert on public.bookings
  for each row execute function public.refuse_bookings_when_suspended();

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------
-- Accounts with a student profile and no center, teacher or admin role.
create function public.student_account_ids()
returns table (account_id uuid)
language sql
stable
security definer
set search_path = ''
as $$
  select p.id from public.student_profiles p
   where not exists (select 1 from public.role_grants g where g.account_id = p.id and g.status = 'active')
$$;
revoke all on function public.student_account_ids() from public, anon, authenticated;

create function public.page_limit(p_limit integer)
returns integer
language sql
immutable
set search_path = ''
as $$ select least(greatest(coalesce(p_limit, 25), 1), 100) $$;
revoke all on function public.page_limit(integer) from public, anon, authenticated;

create function public.like_pattern(p_text text)
returns text
language sql
immutable
set search_path = ''
as $$ select '%' || regexp_replace(btrim(coalesce(p_text, '')), '([%_\\])', '\\\1', 'g') || '%' $$;
revoke all on function public.like_pattern(text) from public, anon, authenticated;

-- "Subject · Teacher · Group".
create function public.class_title(o public.offerings)
returns text
language sql
stable
set search_path = ''
as $$
  select s.name || ' · ' || t.name || coalesce(' · ' || o.group_label, '')
    from public.subjects s, public.teachers t where s.id = o.subject_id and t.id = o.teacher_id
$$;
revoke all on function public.class_title(public.offerings) from public, anon, authenticated;

-- The outcome of a booking as people see it (an expired hold reads as such).
create function public.booking_outcome(b public.bookings, at_time timestamptz)
returns text
language sql
stable
set search_path = ''
as $$
  select case
    when b.status = 'pending' and at_time >= b.hold_ends_at then 'expired'
    when b.status = 'canceled' and b.expired_hold then 'expired'
    else b.status end
$$;
revoke all on function public.booking_outcome(public.bookings, timestamptz) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Who is signed in (no two-step check: the dashboard needs it to ask for one)
-- ---------------------------------------------------------------------------
create function public.admin_whoami()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not public.is_admin() then
    return jsonb_build_object('is_admin', false);
  end if;
  return jsonb_build_object(
    'is_admin', true,
    'level', case when public.is_platform_owner() then 'owner' else 'staff' end,
    'aal', coalesce(auth.jwt() ->> 'aal', 'aal1'),
    'email', (select u.email from auth.users u where u.id = auth.uid()));
end;
$$;

-- ---------------------------------------------------------------------------
-- Overview, review queues, system status
-- ---------------------------------------------------------------------------
create function public.admin_queues()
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
      from public.centers c where c.verification_status = 'pending' and c.suspended_at is null), '[]'::jsonb),
    'teachers_to_verify', coalesce((select jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name,
        'status', t.status, 'is_demo', t.is_demo, 'since', t.created_at) order by t.created_at)
      from public.teachers t where t.verification_status = 'pending' and t.suspended_at is null), '[]'::jsonb),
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
               and b.requested_at <= now_at - interval '24 hours'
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

create function public.admin_overview()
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
      join public.offerings o on o.id = p.offering_id and o.status = 'published'
      left join lateral public.period_availability(p.id) a on true
     where p.ends_on >= today)
  select jsonb_build_object(
    'student_accounts', (select count(*) from students),
    'students_signed_in_30_days', (select count(*) from students s join auth.users u on u.id = s.account_id
                                    where u.last_sign_in_at >= now_at - interval '30 days'),
    'students_active', (select count(distinct b.student_id) from public.bookings b
                          join public.booking_periods p on p.id = b.period_id
                         where b.status = 'confirmed' and p.ends_on >= today),
    'teachers', (select count(*) from public.teachers),
    'teachers_listed', (select count(*) from public.teachers where status = 'published'),
    'teachers_linked', (select count(distinct g.teacher_id) from public.role_grants g
                         where g.role = 'teacher' and g.status = 'active'),
    'centers', (select count(*) from public.centers),
    'centers_listed', (select count(*) from public.centers where status = 'published'),
    'centers_suspended', (select count(*) from public.centers where suspended_at is not null),
    'branches', (select count(*) from public.branches),
    'branches_listed', (select count(*) from public.branches where status = 'published'),
    'classes_listed', (select count(*) from public.offerings where status = 'published'),
    'registrations_pending', (select count(*) from public.registrations where status = 'pending'),
    'registrations_confirmed', (select count(*) from public.registrations where status = 'confirmed'),
    'bookings_waiting', (select count(*) from public.bookings where status = 'pending' and now_at < hold_ends_at),
    'bookings_confirmed', (select count(*) from public.bookings where status = 'confirmed'),
    'bookings_rejected', (select count(*) from public.bookings where status = 'rejected'),
    'bookings_canceled', (select count(*) from public.bookings b where b.status = 'canceled' and not b.expired_hold),
    'bookings_expired', (select count(*) from public.bookings b
                          where (b.status = 'pending' and now_at >= b.hold_ends_at)
                             or (b.status = 'canceled' and b.expired_hold)),
    'seats_quota', (select coalesce(sum(quota), 0) from live),
    'seats_confirmed', (select coalesce(sum(confirmed), 0) from live),
    'seats_held', (select coalesce(sum(held), 0) from live),
    'seats_available', (select coalesce(sum(seats_left), 0) from live),
    'centers_to_verify', (select count(*) from public.centers where verification_status = 'pending' and suspended_at is null),
    'teachers_to_verify', (select count(*) from public.teachers where verification_status = 'pending' and suspended_at is null),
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

create function public.admin_system_status()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  v_migration text;
  v_migrations integer;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  begin
    execute 'select max(version), count(*) from supabase_migrations.schema_migrations'
      into v_migration, v_migrations;
  exception when others then
    v_migration := null;
  end;
  return jsonb_build_object(
    'outcome', 'status',
    'database_time', now(),
    'rules_time', public.app_now(),
    'latest_migration', v_migration,
    'migrations_recorded', v_migrations,
    'tables_without_rls', (select count(*) from pg_class c
                            where c.relnamespace = 'public'::regnamespace and c.relkind = 'r'
                              and not c.relrowsecurity),
    'realtime_tables', coalesce((select jsonb_agg(t.tablename order by t.tablename) from pg_publication_tables t
                                  where t.pubname = 'supabase_realtime' and t.schemaname = 'public'), '[]'::jsonb),
    'last_audit_entry', (select max(a.at) from public.audit_log a),
    'holds_live', (select count(*) from public.bookings b where b.status = 'pending' and public.app_now() < b.hold_ends_at));
end;
$$;

-- ---------------------------------------------------------------------------
-- Students
-- ---------------------------------------------------------------------------
create function public.admin_students(p_search text, p_filter text, p_offset integer, p_limit integer)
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
    select p.id, p.first_name || ' ' || p.last_name as name, gr.name as grade, ar.name as area,
           es.name as system, u.created_at as joined, u.last_sign_in_at,
           public.is_suspended(p.id) as suspended,
           (select count(*) from public.registrations r where r.student_id = p.id) as registrations,
           (select count(*) from public.bookings b join public.booking_periods bp on bp.id = b.period_id
             where b.student_id = p.id and b.status = 'confirmed' and bp.ends_on >= today) as active_bookings
      from public.student_profiles p
      join public.student_account_ids() s on s.account_id = p.id
      join auth.users u on u.id = p.id
      join public.grades gr on gr.id = p.grade_id
      join public.areas ar on ar.id = p.area_id
      join public.education_systems es on es.id = p.system_id
     where (btrim(coalesce(p_search, '')) = ''
            or (p.first_name || ' ' || p.second_name || ' ' || p.last_name) ilike public.like_pattern(p_search)
            or lower(u.email) = lower(btrim(p_search)))
  ), filtered as (
    select * from base
     where case coalesce(p_filter, 'all')
             when 'suspended' then suspended
             when 'booked' then active_bookings > 0
             when 'never_signed_in' then last_sign_in_at is null
             else true end
  )
  select (select count(*) from filtered),
         coalesce((select jsonb_agg(jsonb_build_object('id', f.id, 'name', f.name, 'grade', f.grade,
                     'area', f.area, 'system', f.system, 'joined', f.joined,
                     'last_sign_in', f.last_sign_in_at, 'suspended', f.suspended,
                     'registrations', f.registrations, 'active_bookings', f.active_bookings)
                     order by f.joined desc)
                   from (select * from filtered order by joined desc
                          offset greatest(coalesce(p_offset, 0), 0) limit public.page_limit(p_limit)) f), '[]'::jsonb)
    into v_total, v;
  return jsonb_build_object('outcome', 'page', 'total', v_total, 'rows', v);
end;
$$;

-- One student's details. Each view is audited. No birth date, guardian or
-- registration form details.
create function public.admin_student_detail(p_account uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  now_at timestamptz := public.app_now();
  v jsonb;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  select jsonb_build_object(
    'id', p.id, 'name', p.first_name || ' ' || p.second_name || ' ' || p.last_name,
    'email', u.email, 'grade', gr.name, 'area', ar.name, 'system', es.name, 'track', tr.name,
    'joined', u.created_at, 'last_sign_in', u.last_sign_in_at,
    'roles', coalesce((select jsonb_agg(g2.role) from public.role_grants g2
                        where g2.account_id = p.id and g2.status = 'active'), '[]'::jsonb),
    'suspension', (select jsonb_build_object('at', s.suspended_at, 'reason', s.reason)
                     from public.account_suspensions s where s.account_id = p.id and s.lifted_at is null),
    'registrations', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'center', c.name,
        'year', r.academic_year_id, 'status', r.status, 'submitted_at', r.submitted_at,
        'decided_at', r.decided_at) order by r.submitted_at desc)
      from public.registrations r join public.centers c on c.id = r.center_id where r.student_id = p.id), '[]'::jsonb),
    'bookings', coalesce((select jsonb_agg(jsonb_build_object('id', b.id, 'class', public.class_title(o),
        'center', c.name, 'period', bp.label, 'status', public.booking_outcome(b, now_at),
        'requested_at', b.requested_at, 'decided_at', b.decided_at) order by b.requested_at desc)
      from public.bookings b
      join public.booking_periods bp on bp.id = b.period_id
      join public.offerings o on o.id = bp.offering_id
      left join public.branches br on br.id = o.branch_id
      left join public.centers c on c.id = br.center_id
     where b.student_id = p.id), '[]'::jsonb))
    into v
    from public.student_profiles p
    join auth.users u on u.id = p.id
    join public.grades gr on gr.id = p.grade_id
    join public.areas ar on ar.id = p.area_id
    join public.education_systems es on es.id = p.system_id
    left join public.academic_tracks tr on tr.id = p.track_id
   where p.id = p_account;
  if v is null then return jsonb_build_object('reason', 'not_found'); end if;
  perform public.admin_audit('view', 'student', p_account::text, null, null, '{}'::jsonb);
  return jsonb_build_object('outcome', 'student', 'student', v);
end;
$$;

create function public.admin_set_suspension(p_account uuid, p_suspend boolean, p_reason text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  v_has_role boolean;
  v_owner boolean;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if char_length(btrim(coalesce(p_reason, ''))) < 3 then
    return jsonb_build_object('reason', 'reason_required');
  end if;
  if not exists (select 1 from auth.users u where u.id = p_account) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if p_account = auth.uid() then
    return jsonb_build_object('reason', 'not_yourself');
  end if;
  v_has_role := exists (select 1 from public.role_grants r where r.account_id = p_account and r.status = 'active');
  v_owner := exists (select 1 from public.role_grants r where r.account_id = p_account and r.status = 'active'
                       and r.role = 'thanawia_admin' and r.admin_level = 'owner');
  if v_has_role and not public.is_platform_owner() then
    return jsonb_build_object('reason', 'owner_only');
  end if;
  if p_suspend then
    if public.is_suspended(p_account) then
      return jsonb_build_object('reason', 'already_suspended');
    end if;
    if v_owner and (select count(*) from public.role_grants r
                     where r.status = 'active' and r.role = 'thanawia_admin' and r.admin_level = 'owner'
                       and not public.is_suspended(r.account_id)) <= 1 then
      return jsonb_build_object('reason', 'last_owner');
    end if;
    insert into public.account_suspensions (account_id, suspended_by, reason)
    values (p_account, auth.uid(), btrim(p_reason));
    -- Sign-in and token refresh are refused; refresh tokens are revoked and
    -- sessions end (the Auth tables exist on Supabase, not in local tests).
    update auth.users u set banned_until = 'infinity'::timestamptz where u.id = p_account;
    begin
      execute 'update auth.refresh_tokens set revoked = true where user_id = $1 and not revoked'
        using p_account::text;
      execute 'update auth.sessions set not_after = now() where user_id = $1 and (not_after is null or not_after > now())'
        using p_account;
    exception when undefined_table or undefined_column then
      null;
    end;
  else
    if not public.is_suspended(p_account) then
      return jsonb_build_object('reason', 'not_suspended');
    end if;
    update public.account_suspensions s set lifted_at = now(), lifted_by = auth.uid(), lift_reason = btrim(p_reason)
     where s.account_id = p_account and s.lifted_at is null;
    update auth.users u set banned_until = null where u.id = p_account;
  end if;
  perform public.admin_audit(case when p_suspend then 'suspend' else 'reactivate' end, 'account',
                             p_account::text, null, p_reason, jsonb_build_object('had_role', v_has_role));
  return jsonb_build_object('outcome', case when p_suspend then 'suspended' else 'reactivated' end);
end;
$$;

-- ---------------------------------------------------------------------------
-- Centers and branches
-- ---------------------------------------------------------------------------
create function public.admin_centers(p_search text, p_filter text, p_offset integer, p_limit integer)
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
     where btrim(coalesce(p_search, '')) = '' or c.name ilike public.like_pattern(p_search)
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

-- What changing a center's status would touch.
create function public.admin_center_impact(p_center_id text)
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
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if not exists (select 1 from public.centers c where c.id = p_center_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  return jsonb_build_object(
    'outcome', 'impact',
    'classes_listed', (select count(*) from public.offerings o join public.branches b on b.id = o.branch_id
                        where b.center_id = p_center_id and o.status = 'published'),
    'requests_waiting', (select count(*) from public.bookings bk join public.booking_periods p on p.id = bk.period_id
                          join public.offerings o on o.id = p.offering_id join public.branches b on b.id = o.branch_id
                         where b.center_id = p_center_id and bk.status = 'pending' and now_at < bk.hold_ends_at),
    'bookings_confirmed', (select count(*) from public.bookings bk join public.booking_periods p on p.id = bk.period_id
                            join public.offerings o on o.id = p.offering_id join public.branches b on b.id = o.branch_id
                           where b.center_id = p_center_id and bk.status = 'confirmed' and p.ends_on >= today),
    'registrations_active', (select count(*) from public.registrations r
                              where r.center_id = p_center_id and r.status in ('pending', 'confirmed')),
    'lectures_next_30_days', (select count(*) from public.period_sessions s join public.booking_periods p on p.id = s.period_id
                               join public.offerings o on o.id = p.offering_id join public.branches b on b.id = o.branch_id
                              where b.center_id = p_center_id and s.session_date between today and today + 30),
    'members', (select count(*) from public.role_grants r where r.center_id = p_center_id and r.status = 'active'));
end;
$$;

create function public.admin_center_detail(p_center_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  now_at timestamptz := public.app_now();
  v jsonb;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  select jsonb_build_object(
    'id', c.id, 'name', c.name, 'description', c.description, 'cover_path', c.cover_path,
    'status', c.status, 'verification', c.verification_status, 'verification_note', c.verification_note,
    'verified_at', c.verified_at, 'suspended_at', c.suspended_at, 'suspension_reason', c.suspension_reason,
    'is_demo', c.is_demo, 'created_at', c.created_at,
    'branches', coalesce((select jsonb_agg(jsonb_build_object('id', b.id, 'name', b.name, 'area', a.name,
        'address', b.address, 'status', b.status) order by b.name)
      from public.branches b join public.areas a on a.id = b.area_id where b.center_id = c.id), '[]'::jsonb),
    'members', coalesce((select jsonb_agg(jsonb_build_object('grant_id', r.id, 'email', u.email, 'role', r.role,
        'since', r.created_at) order by r.role, r.created_at)
      from public.role_grants r join auth.users u on u.id = r.account_id
     where r.center_id = c.id and r.status = 'active'), '[]'::jsonb),
    'teachers', coalesce((select jsonb_agg(jsonb_build_object('teacher_id', t.id, 'name', t.name,
        'status', af.status, 'since', af.created_at, 'decided_at', af.decided_at) order by t.name)
      from public.teacher_center_affiliations af join public.teachers t on t.id = af.teacher_id
     where af.center_id = c.id), '[]'::jsonb),
    'classes', coalesce((select jsonb_agg(jsonb_build_object('id', o.id, 'title', public.class_title(o),
        'branch', b.name, 'status', o.status,
        'confirmed', (select count(*) from public.bookings bk join public.booking_periods p on p.id = bk.period_id
                       where p.offering_id = o.id and bk.status = 'confirmed'),
        'waiting', (select count(*) from public.bookings bk join public.booking_periods p on p.id = bk.period_id
                     where p.offering_id = o.id and bk.status = 'pending' and now_at < bk.hold_ends_at))
        order by o.status, public.class_title(o))
      from public.offerings o join public.branches b on b.id = o.branch_id where b.center_id = c.id), '[]'::jsonb),
    'contacts', coalesce((select jsonb_agg(jsonb_build_object('id', ch.id, 'kind', ch.kind,
        'phone', ch.phone_number, 'verified_on', ch.verified_on))
      from public.contact_channels ch where ch.center_id = c.id), '[]'::jsonb),
    'invitations', coalesce((select jsonb_agg(jsonb_build_object('id', i.id, 'email', i.email, 'role', i.role,
        'status', case when i.status = 'pending' and i.expires_at <= now_at then 'expired' else i.status end,
        'expires_at', i.expires_at) order by i.created_at desc)
      from public.role_invitations i where i.center_id = c.id), '[]'::jsonb))
    into v
    from public.centers c where c.id = p_center_id;
  if v is null then return jsonb_build_object('reason', 'not_found'); end if;
  return jsonb_build_object('outcome', 'center', 'center', v,
                            'impact', public.admin_center_impact(p_center_id));
end;
$$;

-- Creates a draft center (p_center_id null) or edits its name and description.
create function public.admin_save_center(p_center_id text, p_name text, p_description text, p_is_demo boolean)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  v_name text := btrim(coalesce(p_name, ''));
  v_desc text := nullif(btrim(coalesce(p_description, '')), '');
  v_id text;
  v_before jsonb;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if char_length(v_name) not between 2 and 120 then
    return jsonb_build_object('reason', 'invalid_name');
  end if;
  if v_desc is not null and char_length(v_desc) > 1000 then
    return jsonb_build_object('reason', 'invalid_description');
  end if;
  if p_center_id is null then
    insert into public.centers (name, description, status, is_demo)
    values (v_name, v_desc, 'draft', coalesce(p_is_demo, false))
    returning id into v_id;
    perform public.admin_audit('create', 'center', v_id, v_id, null,
                               jsonb_build_object('name', v_name, 'is_demo', coalesce(p_is_demo, false)));
    return jsonb_build_object('outcome', 'saved', 'center_id', v_id);
  end if;
  select jsonb_build_object('name', c.name, 'description', c.description) into v_before
    from public.centers c where c.id = p_center_id for update;
  if v_before is null then return jsonb_build_object('reason', 'not_found'); end if;
  update public.centers c set name = v_name, description = v_desc, updated_at = now() where c.id = p_center_id;
  perform public.admin_audit('update', 'center', p_center_id, p_center_id, null,
                             jsonb_build_object('before', v_before,
                                                'after', jsonb_build_object('name', v_name, 'description', v_desc)));
  return jsonb_build_object('outcome', 'saved', 'center_id', p_center_id);
end;
$$;

-- verify | reject | publish | unlist | suspend | reactivate (the last two for
-- platform owners).
create function public.admin_set_center_state(p_center_id text, p_action text, p_reason text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate(p_action in ('suspend', 'reactivate'));
  c public.centers%rowtype;
  v_reason text := nullif(btrim(coalesce(p_reason, '')), '');
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  select * into c from public.centers x where x.id = p_center_id for update;
  if c.id is null then return jsonb_build_object('reason', 'not_found'); end if;
  if p_action in ('reject', 'unlist', 'suspend', 'reactivate') and (v_reason is null or char_length(v_reason) < 3) then
    return jsonb_build_object('reason', 'reason_required');
  end if;
  if p_action = 'verify' then
    update public.centers x set verification_status = 'verified', verification_note = v_reason,
           verified_at = now(), verified_by = auth.uid(), updated_at = now() where x.id = c.id;
  elsif p_action = 'reject' then
    if c.status = 'published' then return jsonb_build_object('reason', 'unlist_first'); end if;
    update public.centers x set verification_status = 'rejected', verification_note = v_reason,
           verified_at = null, verified_by = auth.uid(), updated_at = now() where x.id = c.id;
  elsif p_action = 'publish' then
    if c.suspended_at is not null then return jsonb_build_object('reason', 'suspended'); end if;
    if c.verification_status <> 'verified' and not c.is_demo then
      return jsonb_build_object('reason', 'not_verified');
    end if;
    update public.centers x set status = 'published', updated_at = now() where x.id = c.id;
  elsif p_action = 'unlist' then
    if c.suspended_at is not null then return jsonb_build_object('reason', 'suspended'); end if;
    update public.centers x set status = 'unlisted', updated_at = now() where x.id = c.id;
  elsif p_action = 'suspend' then
    if c.suspended_at is not null then return jsonb_build_object('reason', 'already_suspended'); end if;
    update public.centers x set status_before_suspension = c.status, status = 'unlisted',
           suspended_at = now(), suspension_reason = v_reason, updated_at = now() where x.id = c.id;
  elsif p_action = 'reactivate' then
    if c.suspended_at is null then return jsonb_build_object('reason', 'not_suspended'); end if;
    update public.centers x set status = coalesce(c.status_before_suspension, 'unlisted'),
           status_before_suspension = null, suspended_at = null, suspension_reason = null, updated_at = now()
     where x.id = c.id;
  else
    return jsonb_build_object('reason', 'invalid_action');
  end if;
  perform public.admin_audit(p_action, 'center', c.id, c.id, v_reason,
                             jsonb_build_object('status_before', c.status,
                                                'verification_before', c.verification_status,
                                                'impact', public.admin_center_impact(c.id) - 'outcome'));
  return jsonb_build_object('outcome', 'saved');
end;
$$;

-- The cover must be a file of the center's own folder in center-photos.
create function public.admin_set_center_cover(p_center_id text, p_path text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  v_path text := nullif(btrim(coalesce(p_path, '')), '');
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if not exists (select 1 from public.centers c where c.id = p_center_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if v_path is not null and (split_part(v_path, '/', 1) <> p_center_id or v_path like '%..%'
       or not exists (select 1 from storage.objects o where o.bucket_id = 'center-photos' and o.name = v_path)) then
    return jsonb_build_object('reason', 'invalid_photo');
  end if;
  update public.centers c set cover_path = v_path, updated_at = now() where c.id = p_center_id;
  perform public.admin_audit('set_cover', 'center', p_center_id, p_center_id, null,
                             jsonb_build_object('photo', v_path is not null));
  return jsonb_build_object('outcome', 'saved');
end;
$$;

-- A center's or a teacher's phone (verified by the administrator, today).
-- Removing one is not offered yet: it needs a reviewed retire flow.
create function public.admin_add_contact(p_owner_kind text, p_owner_id text, p_kind text, p_phone text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  v_phone text := regexp_replace(coalesce(p_phone, ''), '[\s-]', '', 'g');
  v_id uuid;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if p_kind not in ('call', 'whatsapp') or v_phone !~ '^\+[1-9][0-9]{7,14}$' then
    return jsonb_build_object('reason', 'invalid_phone');
  end if;
  if p_owner_kind = 'center' and exists (select 1 from public.centers c where c.id = p_owner_id) then
    insert into public.contact_channels (center_id, kind, phone_number, verified_on)
    values (p_owner_id, p_kind, v_phone, public.cairo_today(public.app_now())) returning id into v_id;
  elsif p_owner_kind = 'teacher' and exists (select 1 from public.teachers t where t.id = p_owner_id) then
    insert into public.contact_channels (teacher_id, kind, phone_number, verified_on)
    values (p_owner_id, p_kind, v_phone, public.cairo_today(public.app_now())) returning id into v_id;
  else
    return jsonb_build_object('reason', 'not_found');
  end if;
  perform public.admin_audit('add_contact', p_owner_kind, p_owner_id,
                             case when p_owner_kind = 'center' then p_owner_id end, null,
                             jsonb_build_object('kind', p_kind));
  return jsonb_build_object('outcome', 'saved', 'contact_id', v_id);
end;
$$;

create function public.admin_branches(p_search text, p_center_id text, p_offset integer, p_limit integer)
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
     where (p_center_id is null or b.center_id = p_center_id)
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

-- ---------------------------------------------------------------------------
-- Teachers
-- ---------------------------------------------------------------------------
create function public.admin_teachers(p_search text, p_filter text, p_offset integer, p_limit integer)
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
     where btrim(coalesce(p_search, '')) = '' or t.name ilike public.like_pattern(p_search)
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

create function public.admin_teacher_detail(p_teacher_id text)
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
  select jsonb_build_object(
    'id', t.id, 'name', t.name, 'subject_id', t.main_subject_id, 'subject', s.name, 'about', t.about,
    'photo_path', t.photo_path, 'status', t.status, 'verification', t.verification_status,
    'verification_note', t.verification_note, 'verified_at', t.verified_at,
    'suspended_at', t.suspended_at, 'suspension_reason', t.suspension_reason,
    'is_demo', t.is_demo, 'created_at', t.created_at,
    'account', (select jsonb_build_object('grant_id', r.id, 'email', u.email, 'since', r.created_at)
                  from public.role_grants r join auth.users u on u.id = r.account_id
                 where r.teacher_id = t.id and r.role = 'teacher' and r.status = 'active' limit 1),
    'centers', coalesce((select jsonb_agg(jsonb_build_object('center_id', c.id, 'name', c.name,
        'status', af.status, 'since', af.created_at, 'decided_at', af.decided_at) order by c.name)
      from public.teacher_center_affiliations af join public.centers c on c.id = af.center_id
     where af.teacher_id = t.id), '[]'::jsonb),
    'classes', coalesce((select jsonb_agg(jsonb_build_object('id', o.id, 'title', public.class_title(o),
        'center', c.name, 'status', o.status,
        'confirmed', (select count(*) from public.bookings bk join public.booking_periods p on p.id = bk.period_id
                       where p.offering_id = o.id and bk.status = 'confirmed' and p.ends_on >= today))
        order by c.name)
      from public.offerings o left join public.branches b on b.id = o.branch_id
      left join public.centers c on c.id = b.center_id where o.teacher_id = t.id), '[]'::jsonb),
    'contacts', coalesce((select jsonb_agg(jsonb_build_object('id', ch.id, 'kind', ch.kind,
        'phone', ch.phone_number, 'verified_on', ch.verified_on))
      from public.contact_channels ch where ch.teacher_id = t.id), '[]'::jsonb),
    'invitations', coalesce((select jsonb_agg(jsonb_build_object('id', i.id, 'email', i.email,
        'status', case when i.status = 'pending' and i.expires_at <= now_at then 'expired' else i.status end,
        'expires_at', i.expires_at) order by i.created_at desc)
      from public.role_invitations i where i.teacher_id = t.id), '[]'::jsonb))
    into v
    from public.teachers t join public.subjects s on s.id = t.main_subject_id
   where t.id = p_teacher_id;
  if v is null then return jsonb_build_object('reason', 'not_found'); end if;
  return jsonb_build_object('outcome', 'teacher', 'teacher', v);
end;
$$;

create function public.admin_save_teacher(p_teacher_id text, p_name text, p_subject_id text, p_about text,
                                          p_is_demo boolean)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  v_name text := btrim(coalesce(p_name, ''));
  v_about text := nullif(btrim(coalesce(p_about, '')), '');
  v_id text;
  v_before jsonb;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if char_length(v_name) not between 2 and 120 then
    return jsonb_build_object('reason', 'invalid_name');
  end if;
  if v_about is not null and char_length(v_about) > 1200 then
    return jsonb_build_object('reason', 'invalid_description');
  end if;
  if not exists (select 1 from public.subjects s where s.id = p_subject_id and s.active) then
    return jsonb_build_object('reason', 'invalid_subject');
  end if;
  if p_teacher_id is null then
    insert into public.teachers (name, main_subject_id, about, status, is_demo)
    values (v_name, p_subject_id, v_about, 'draft', coalesce(p_is_demo, false))
    returning id into v_id;
    perform public.admin_audit('create', 'teacher', v_id, null, null,
                               jsonb_build_object('name', v_name, 'subject', p_subject_id,
                                                  'is_demo', coalesce(p_is_demo, false)));
    return jsonb_build_object('outcome', 'saved', 'teacher_id', v_id);
  end if;
  select jsonb_build_object('name', t.name, 'subject', t.main_subject_id) into v_before
    from public.teachers t where t.id = p_teacher_id for update;
  if v_before is null then return jsonb_build_object('reason', 'not_found'); end if;
  update public.teachers t set name = v_name, main_subject_id = p_subject_id, about = v_about, updated_at = now()
   where t.id = p_teacher_id;
  perform public.admin_audit('update', 'teacher', p_teacher_id, null, null,
                             jsonb_build_object('before', v_before,
                                                'after', jsonb_build_object('name', v_name, 'subject', p_subject_id)));
  return jsonb_build_object('outcome', 'saved', 'teacher_id', p_teacher_id);
end;
$$;

create function public.admin_set_teacher_state(p_teacher_id text, p_action text, p_reason text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate(p_action in ('suspend', 'reactivate'));
  t public.teachers%rowtype;
  v_reason text := nullif(btrim(coalesce(p_reason, '')), '');
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  select * into t from public.teachers x where x.id = p_teacher_id for update;
  if t.id is null then return jsonb_build_object('reason', 'not_found'); end if;
  if p_action in ('reject', 'unlist', 'suspend', 'reactivate') and (v_reason is null or char_length(v_reason) < 3) then
    return jsonb_build_object('reason', 'reason_required');
  end if;
  if p_action = 'verify' then
    update public.teachers x set verification_status = 'verified', verification_note = v_reason,
           verified_at = now(), verified_by = auth.uid(), updated_at = now() where x.id = t.id;
  elsif p_action = 'reject' then
    if t.status = 'published' then return jsonb_build_object('reason', 'unlist_first'); end if;
    update public.teachers x set verification_status = 'rejected', verification_note = v_reason,
           verified_at = null, verified_by = auth.uid(), updated_at = now() where x.id = t.id;
  elsif p_action = 'publish' then
    if t.suspended_at is not null then return jsonb_build_object('reason', 'suspended'); end if;
    if t.verification_status <> 'verified' and not t.is_demo then
      return jsonb_build_object('reason', 'not_verified');
    end if;
    update public.teachers x set status = 'published', updated_at = now() where x.id = t.id;
  elsif p_action = 'unlist' then
    if t.suspended_at is not null then return jsonb_build_object('reason', 'suspended'); end if;
    update public.teachers x set status = 'unlisted', updated_at = now() where x.id = t.id;
  elsif p_action = 'suspend' then
    if t.suspended_at is not null then return jsonb_build_object('reason', 'already_suspended'); end if;
    update public.teachers x set status_before_suspension = t.status, status = 'unlisted',
           suspended_at = now(), suspension_reason = v_reason, updated_at = now() where x.id = t.id;
  elsif p_action = 'reactivate' then
    if t.suspended_at is null then return jsonb_build_object('reason', 'not_suspended'); end if;
    update public.teachers x set status = coalesce(t.status_before_suspension, 'unlisted'),
           status_before_suspension = null, suspended_at = null, suspension_reason = null, updated_at = now()
     where x.id = t.id;
  else
    return jsonb_build_object('reason', 'invalid_action');
  end if;
  perform public.admin_audit(p_action, 'teacher', t.id, null, v_reason,
                             jsonb_build_object('status_before', t.status,
                                                'verification_before', t.verification_status));
  return jsonb_build_object('outcome', 'saved');
end;
$$;

create function public.admin_set_teacher_photo(p_teacher_id text, p_path text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  v_path text := nullif(btrim(coalesce(p_path, '')), '');
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if not exists (select 1 from public.teachers t where t.id = p_teacher_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if v_path is not null and (split_part(v_path, '/', 1) <> p_teacher_id or v_path like '%..%'
       or not exists (select 1 from storage.objects o where o.bucket_id = 'teacher-photos' and o.name = v_path)) then
    return jsonb_build_object('reason', 'invalid_photo');
  end if;
  update public.teachers t set photo_path = v_path, updated_at = now() where t.id = p_teacher_id;
  perform public.admin_audit('set_photo', 'teacher', p_teacher_id, null, null,
                             jsonb_build_object('photo', v_path is not null));
  return jsonb_build_object('outcome', 'saved');
end;
$$;

-- ---------------------------------------------------------------------------
-- Invitations (owners, teachers, administrator staff)
-- ---------------------------------------------------------------------------
create function public.admin_invite(p_role text, p_target_id text, p_email text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate(p_role = 'thanawia_admin');
  v_email text := lower(btrim(coalesce(p_email, '')));
  v_now timestamptz := public.app_now();
  v_center text;
  v_teacher text;
  v_raw text;
  v_code text;
  v_id uuid;
  v_expires timestamptz := public.app_now() + interval '7 days';
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' or length(v_email) > 254 then
    return jsonb_build_object('reason', 'invalid_email');
  end if;
  if p_role = 'center_owner' then
    select c.id into v_center from public.centers c where c.id = p_target_id and c.suspended_at is null;
    if v_center is null then return jsonb_build_object('reason', 'not_found'); end if;
  elsif p_role = 'teacher' then
    select t.id into v_teacher from public.teachers t where t.id = p_target_id and t.suspended_at is null;
    if v_teacher is null then return jsonb_build_object('reason', 'not_found'); end if;
    if exists (select 1 from public.role_grants r where r.teacher_id = v_teacher and r.role = 'teacher'
                 and r.status = 'active') then
      return jsonb_build_object('reason', 'teacher_already_linked');
    end if;
  elsif p_role <> 'thanawia_admin' then
    return jsonb_build_object('reason', 'invalid_role');
  end if;
  update public.role_invitations i set status = 'revoked', revoked_at = v_now
   where i.role = p_role and i.email = v_email and i.status = 'pending'
     and i.center_id is not distinct from v_center and i.teacher_id is not distinct from v_teacher;
  if (select count(*) from public.role_invitations i
       where i.status = 'pending' and i.expires_at > v_now) >= 200 then
    return jsonb_build_object('reason', 'too_many_invitations');
  end if;
  v_raw := upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 20));
  v_code := substr(v_raw, 1, 5) || '-' || substr(v_raw, 6, 5) || '-'
         || substr(v_raw, 11, 5) || '-' || substr(v_raw, 16, 5);
  insert into public.role_invitations (role, center_id, teacher_id, email, code_hash, invited_by, created_at, expires_at)
  values (p_role, v_center, v_teacher, v_email, public.invitation_code_hash(v_code), auth.uid(), v_now, v_expires)
  returning id into v_id;
  perform public.admin_audit('invite', 'role_invitation', v_id::text, v_center, null,
                             jsonb_build_object('role', p_role, 'email', v_email, 'teacher_id', v_teacher));
  return jsonb_build_object('outcome', 'invited', 'invitation_id', v_id, 'code', v_code, 'expires_at', v_expires);
end;
$$;

create function public.admin_revoke_invitation(p_invitation_id uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  i public.role_invitations%rowtype;
  g text;
begin
  select * into i from public.role_invitations x where x.id = p_invitation_id for update;
  g := public.admin_gate(coalesce(i.role, '') = 'thanawia_admin');
  if g is not null then return jsonb_build_object('reason', g); end if;
  if i.id is null then return jsonb_build_object('reason', 'not_found'); end if;
  if i.status <> 'pending' then return jsonb_build_object('reason', 'not_pending'); end if;
  update public.role_invitations x set status = 'revoked', revoked_at = public.app_now() where x.id = i.id;
  perform public.admin_audit('revoke', 'role_invitation', i.id::text, i.center_id, null,
                             jsonb_build_object('role', i.role));
  return jsonb_build_object('outcome', 'revoked');
end;
$$;

-- Role invitations and the centers' staff invitations (read only here).
create function public.admin_invitations(p_status text, p_role text, p_offset integer, p_limit integer)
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
  with all_inv as (
    select i.id, i.role, i.email, i.created_at, i.expires_at, coalesce(i.accepted_at, i.revoked_at) as decided_at,
           case when i.status = 'pending' and i.expires_at <= now_at then 'expired' else i.status end as state,
           coalesce((select c.name from public.centers c where c.id = i.center_id),
                    (select t.name from public.teachers t where t.id = i.teacher_id), 'Thanawia') as target,
           (select u.email from auth.users u where u.id = i.invited_by) as invited_by, true as revocable
      from public.role_invitations i
    union all
    select s.id, 'center_staff', s.email, s.created_at, s.expires_at, coalesce(s.accepted_at, s.revoked_at),
           case when s.status = 'pending' and s.expires_at <= now_at then 'expired' else s.status end,
           (select c.name from public.centers c where c.id = s.center_id),
           (select u.email from auth.users u where u.id = s.invited_by), false
      from public.staff_invitations s
  ), filtered as (
    select * from all_inv
     where (coalesce(p_status, 'all') = 'all' or state = p_status)
       and (coalesce(p_role, 'all') = 'all' or role = p_role)
  )
  select (select count(*) from filtered),
         coalesce((select jsonb_agg(jsonb_build_object('id', f.id, 'role', f.role, 'email', f.email,
             'target', f.target, 'status', f.state, 'created_at', f.created_at, 'expires_at', f.expires_at,
             'decided_at', f.decided_at, 'invited_by', f.invited_by, 'revocable', f.revocable and f.state = 'pending')
             order by f.created_at desc)
           from (select * from filtered order by created_at desc offset greatest(coalesce(p_offset, 0), 0)
                  limit public.page_limit(p_limit)) f), '[]'::jsonb)
    into v_total, v;
  return jsonb_build_object('outcome', 'page', 'total', v_total, 'rows', v);
end;
$$;

-- ---------------------------------------------------------------------------
-- Classes, registrations, bookings
-- ---------------------------------------------------------------------------
create function public.admin_classes(p_search text, p_center_id text, p_status text, p_offset integer, p_limit integer)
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
     where (p_center_id is null or c.id = p_center_id)
       and (coalesce(p_status, 'all') = 'all' or o.status = p_status)
       and (btrim(coalesce(p_search, '')) = '' or (public.class_title(o) || ' ' || coalesce(c.name, ''))
                                                    ilike public.like_pattern(p_search))
  )
  select (select count(*) from filtered),
         coalesce((select jsonb_agg(jsonb_build_object('id', f.id, 'title', f.title, 'center_id', f.center_id,
             'center_name', f.center_name, 'branch', f.branch_name, 'status', f.status,
             'bookings_enabled', f.bookings_enabled, 'is_demo', f.is_demo,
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

create function public.admin_registrations(p_search text, p_status text, p_center_id text, p_offset integer, p_limit integer)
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
     where (p_center_id is null or c.id = p_center_id)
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

create function public.admin_bookings(p_search text, p_status text, p_center_id text, p_offset integer, p_limit integer)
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
     where (p_center_id is null or c.id = p_center_id)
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

-- One booking with its history. The view is audited.
create function public.admin_booking_detail(p_booking_id uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  now_at timestamptz := public.app_now();
  v jsonb;
  v_center text;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  select c.id, jsonb_build_object(
    'id', b.id, 'student_name', sp.first_name || ' ' || sp.last_name, 'student_id', b.student_id,
    'class_title', public.class_title(o), 'center_name', c.name, 'branch', br.name, 'period', p.label,
    'period_starts', p.starts_on, 'period_ends', p.ends_on, 'status', public.booking_outcome(b, now_at),
    'requested_at', b.requested_at, 'hold_ends_at', b.hold_ends_at, 'decided_at', b.decided_at,
    'decided_by', (select u.email from auth.users u where u.id = b.decided_by),
    'reason', b.reason, 'ended_by', b.ended_by, 'payment_status', b.payment_status,
    'seats', (select jsonb_build_object('code', a.code, 'seats_left', a.seats_left, 'quota', p.quota)
                from public.period_availability(p.id) a),
    'history', coalesce((select jsonb_agg(jsonb_build_object('at', a.at, 'action', a.action, 'reason', a.reason,
        'actor', (select u.email from auth.users u where u.id = a.actor)) order by a.at)
      from public.audit_log a where a.entity = 'booking' and a.entity_id = b.id::text), '[]'::jsonb))
    into v_center, v
    from public.bookings b
    join public.student_profiles sp on sp.id = b.student_id
    join public.booking_periods p on p.id = b.period_id
    join public.offerings o on o.id = p.offering_id
    left join public.branches br on br.id = o.branch_id
    left join public.centers c on c.id = br.center_id
   where b.id = p_booking_id;
  if v is null then return jsonb_build_object('reason', 'not_found'); end if;
  perform public.admin_audit('view', 'booking', p_booking_id::text, v_center, null, '{}'::jsonb);
  return jsonb_build_object('outcome', 'booking', 'booking', v);
end;
$$;

-- The exceptional intervention: a platform owner cancels a booking, with a
-- reason, under the same period lock as every booking change.
create function public.admin_cancel_booking(p_booking_id uuid, p_reason text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate(true);
  b public.bookings%rowtype;
  v_center text;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if char_length(btrim(coalesce(p_reason, ''))) < 10 then
    return jsonb_build_object('reason', 'reason_required');
  end if;
  select * into b from public.bookings x where x.id = p_booking_id;
  if b.id is null then return jsonb_build_object('reason', 'not_found'); end if;
  perform 1 from public.booking_periods p where p.id = b.period_id for update;
  select * into b from public.bookings x where x.id = p_booking_id for update;
  if b.status not in ('pending', 'confirmed') then
    return jsonb_build_object('reason', 'not_cancelable');
  end if;
  select br.center_id into v_center from public.booking_periods p
    join public.offerings o on o.id = p.offering_id left join public.branches br on br.id = o.branch_id
   where p.id = b.period_id;
  update public.bookings x
     set status = 'canceled', ended_by = 'system', reason = btrim(p_reason),
         decided_at = public.app_now(), decided_by = auth.uid()
   where x.id = b.id;
  perform public.admin_audit('cancel', 'booking', b.id::text, v_center, p_reason,
                             jsonb_build_object('status_before', b.status));
  return jsonb_build_object('outcome', 'canceled');
end;
$$;

-- ---------------------------------------------------------------------------
-- Catalog (platform owners change it; items are deactivated, never deleted)
-- ---------------------------------------------------------------------------
create function public.admin_catalog()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  return jsonb_build_object(
    'outcome', 'catalog',
    'areas', coalesce((select jsonb_agg(jsonb_build_object('id', a.id, 'name', a.name, 'governorate', a.governorate,
        'sort_order', a.sort_order, 'active', a.active,
        'used', (select count(*) from public.student_profiles p where p.area_id = a.id)
              + (select count(*) from public.branches b where b.area_id = a.id)) order by a.sort_order)
      from public.areas a), '[]'::jsonb),
    'systems', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name, 'active', s.active,
        'used', (select count(*) from public.student_profiles p where p.system_id = s.id)) order by s.name)
      from public.education_systems s), '[]'::jsonb),
    'grades', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'name', x.name, 'level', x.level,
        'active', x.active,
        'used', (select count(*) from public.student_profiles p where p.grade_id = x.id)
              + (select count(*) from public.offering_grades og where og.grade_id = x.id)) order by x.level)
      from public.grades x), '[]'::jsonb),
    'tracks', coalesce((select jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'system_id', t.system_id,
        'active', t.active,
        'used', (select count(*) from public.student_profiles p where p.track_id = t.id)) order by t.system_id, t.name)
      from public.academic_tracks t), '[]'::jsonb),
    'track_options', coalesce((select jsonb_agg(jsonb_build_object('system_id', o.system_id, 'grade_id', o.grade_id,
        'track_id', o.track_id, 'active', o.active) order by o.system_id, o.grade_id, o.track_id)
      from public.track_options o), '[]'::jsonb),
    'subjects', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name,
        'curriculum_order', s.curriculum_order, 'active', s.active,
        'used', (select count(*) from public.offerings o where o.subject_id = s.id)
              + (select count(*) from public.teachers t where t.main_subject_id = s.id)) order by s.curriculum_order)
      from public.subjects s), '[]'::jsonb),
    'track_subjects', coalesce((select jsonb_agg(jsonb_build_object('track_id', x.track_id, 'subject_id', x.subject_id,
        'active', x.active) order by x.track_id, x.subject_id)
      from public.track_subjects x), '[]'::jsonb),
    'years', coalesce((select jsonb_agg(jsonb_build_object('id', y.id, 'label', y.label, 'starts_on', y.starts_on,
        'ends_on', y.ends_on, 'active', y.active,
        'used', (select count(*) from public.registrations r where r.academic_year_id = y.id)) order by y.starts_on)
      from public.academic_years y), '[]'::jsonb));
end;
$$;

-- Creates (p_id null: the id is made from the name) or renames a catalog item.
create function public.admin_save_catalog(p_kind text, p_id text, p_data jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate(true);
  v_name text := btrim(coalesce(p_data ->> 'name', p_data ->> 'label', ''));
  v_id text := p_id;
  v_new boolean := p_id is null;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if p_kind not in ('track_option', 'track_subject') and char_length(v_name) not between 1 and 60 then
    return jsonb_build_object('reason', 'invalid_name');
  end if;
  if v_new and p_kind not in ('track_option', 'track_subject') then
    v_id := trim(both '-' from regexp_replace(lower(v_name), '[^a-z0-9]+', '-', 'g'));
    if v_id = '' then v_id := 'item'; end if;
    v_id := v_id || '-' || substr(md5(gen_random_uuid()::text), 1, 6);
  end if;
  begin
    case p_kind
      when 'area' then
        if v_new then
          insert into public.areas (id, name, governorate, sort_order)
          values (v_id, v_name, coalesce(nullif(btrim(p_data ->> 'governorate'), ''), 'Cairo'),
                  coalesce((p_data ->> 'sort_order')::int, (select coalesce(max(sort_order), 0) + 1 from public.areas)));
        else
          update public.areas set name = v_name,
                 governorate = coalesce(nullif(btrim(p_data ->> 'governorate'), ''), governorate) where id = v_id;
        end if;
      when 'system' then
        if v_new then insert into public.education_systems (id, name) values (v_id, v_name);
        else update public.education_systems set name = v_name where id = v_id; end if;
      when 'grade' then
        if v_new then
          insert into public.grades (id, name, level) values (v_id, v_name, (p_data ->> 'level')::int);
        else update public.grades set name = v_name where id = v_id; end if;
      when 'track' then
        if v_new then
          insert into public.academic_tracks (id, system_id, name) values (v_id, p_data ->> 'system_id', v_name);
        else update public.academic_tracks set name = v_name where id = v_id; end if;
      when 'subject' then
        if v_new then
          insert into public.subjects (id, name, curriculum_order)
          values (v_id, v_name, coalesce((p_data ->> 'curriculum_order')::int,
                                         (select coalesce(max(curriculum_order), 0) + 1 from public.subjects)));
        else update public.subjects set name = v_name where id = v_id; end if;
      when 'year' then
        if v_new then
          insert into public.academic_years (id, label, starts_on, ends_on)
          values (v_id, v_name, (p_data ->> 'starts_on')::date, (p_data ->> 'ends_on')::date);
        else update public.academic_years set label = v_name where id = v_id; end if;
      when 'track_option' then
        insert into public.track_options (system_id, grade_id, track_id)
        values (p_data ->> 'system_id', p_data ->> 'grade_id', p_data ->> 'track_id')
        on conflict (system_id, grade_id, track_id) do update set active = true;
        v_id := concat_ws('|', p_data ->> 'system_id', p_data ->> 'grade_id', p_data ->> 'track_id');
      when 'track_subject' then
        insert into public.track_subjects (track_id, subject_id)
        values (p_data ->> 'track_id', p_data ->> 'subject_id')
        on conflict (track_id, subject_id) do update set active = true;
        v_id := concat_ws('|', p_data ->> 'track_id', p_data ->> 'subject_id');
      else
        return jsonb_build_object('reason', 'invalid_kind');
    end case;
  exception when others then
    return jsonb_build_object('reason', 'invalid_values');
  end;
  if not found and not v_new and p_kind not in ('track_option', 'track_subject') then
    return jsonb_build_object('reason', 'not_found');
  end if;
  perform public.admin_audit(case when v_new then 'create' else 'update' end, 'catalog_' || p_kind, v_id,
                             null, null, p_data);
  return jsonb_build_object('outcome', 'saved', 'id', v_id);
end;
$$;

-- Turns a catalog item on or off. Links use "a|b" or "a|b|c" ids.
create function public.admin_set_catalog_active(p_kind text, p_id text, p_active boolean)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate(true);
  parts text[] := string_to_array(coalesce(p_id, ''), '|');
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  case p_kind
    when 'area' then update public.areas set active = p_active where id = p_id;
    when 'system' then update public.education_systems set active = p_active where id = p_id;
    when 'grade' then update public.grades set active = p_active where id = p_id;
    when 'track' then update public.academic_tracks set active = p_active where id = p_id;
    when 'subject' then update public.subjects set active = p_active where id = p_id;
    when 'year' then update public.academic_years set active = p_active where id = p_id;
    when 'track_option' then
      update public.track_options set active = p_active
       where system_id = parts[1] and grade_id = parts[2] and track_id = parts[3];
    when 'track_subject' then
      update public.track_subjects set active = p_active where track_id = parts[1] and subject_id = parts[2];
    else return jsonb_build_object('reason', 'invalid_kind');
  end case;
  if not found then return jsonb_build_object('reason', 'not_found'); end if;
  perform public.admin_audit(case when p_active then 'activate' else 'deactivate' end, 'catalog_' || p_kind,
                             p_id, null, null, '{}'::jsonb);
  return jsonb_build_object('outcome', 'saved');
end;
$$;

-- ---------------------------------------------------------------------------
-- Permissions
-- ---------------------------------------------------------------------------
create function public.admin_grants(p_role text, p_status text, p_search text, p_offset integer, p_limit integer)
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
    select r.*, u.email, c.name as center_name, t.name as teacher_name,
           (select x.email from auth.users x where x.id = r.granted_by) as granted_by_email,
           public.is_suspended(r.account_id) as suspended
      from public.role_grants r
      join auth.users u on u.id = r.account_id
      left join public.centers c on c.id = r.center_id
      left join public.teachers t on t.id = r.teacher_id
     where (coalesce(p_role, 'all') = 'all' or r.role = p_role)
       and (coalesce(p_status, 'all') = 'all' or r.status = p_status)
       and (btrim(coalesce(p_search, '')) = ''
            or (u.email || ' ' || coalesce(c.name, '') || ' ' || coalesce(t.name, '')) ilike public.like_pattern(p_search))
  )
  select (select count(*) from filtered),
         coalesce((select jsonb_agg(jsonb_build_object('id', f.id, 'account_id', f.account_id, 'email', f.email,
             'role', f.role, 'admin_level', f.admin_level, 'center_name', f.center_name,
             'teacher_name', f.teacher_name, 'status', f.status, 'created_at', f.created_at,
             'revoked_at', f.revoked_at, 'granted_by', f.granted_by_email, 'suspended', f.suspended,
             'is_me', f.account_id = auth.uid()) order by f.status, f.role, f.email)
           from (select * from filtered order by status, role, email offset greatest(coalesce(p_offset, 0), 0)
                  limit public.page_limit(p_limit)) f), '[]'::jsonb)
    into v_total, v;
  return jsonb_build_object('outcome', 'page', 'total', v_total, 'rows', v);
end;
$$;

create function public.admin_revoke_grant(p_grant_id uuid, p_reason text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  r public.role_grants%rowtype;
  g text;
begin
  select * into r from public.role_grants x where x.id = p_grant_id for update;
  g := public.admin_gate(coalesce(r.role, '') = 'thanawia_admin');
  if g is not null then return jsonb_build_object('reason', g); end if;
  if r.id is null or r.status <> 'active' then return jsonb_build_object('reason', 'not_found'); end if;
  if char_length(btrim(coalesce(p_reason, ''))) < 3 then
    return jsonb_build_object('reason', 'reason_required');
  end if;
  if r.account_id = auth.uid() then
    return jsonb_build_object('reason', 'not_yourself');
  end if;
  if r.role = 'thanawia_admin' and r.admin_level = 'owner'
     and (select count(*) from public.role_grants x where x.status = 'active' and x.role = 'thanawia_admin'
            and x.admin_level = 'owner') <= 1 then
    return jsonb_build_object('reason', 'last_owner');
  end if;
  update public.role_grants x set status = 'revoked', revoked_at = now() where x.id = r.id;
  if r.role = 'teacher' then
    update public.teachers t set account_id = null, updated_at = now()
     where t.id = r.teacher_id and t.account_id = r.account_id;
  end if;
  perform public.admin_audit('revoke', 'role_grant', r.id::text, r.center_id, p_reason,
                             jsonb_build_object('role', r.role, 'admin_level', r.admin_level,
                                                'teacher_id', r.teacher_id));
  return jsonb_build_object('outcome', 'revoked');
end;
$$;

-- Raises administrator staff to platform owner, or the reverse.
create function public.admin_set_admin_level(p_grant_id uuid, p_level text, p_reason text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate(true);
  r public.role_grants%rowtype;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if p_level not in ('owner', 'staff') then return jsonb_build_object('reason', 'invalid_level'); end if;
  if char_length(btrim(coalesce(p_reason, ''))) < 3 then
    return jsonb_build_object('reason', 'reason_required');
  end if;
  select * into r from public.role_grants x
   where x.id = p_grant_id and x.role = 'thanawia_admin' and x.status = 'active' for update;
  if r.id is null then return jsonb_build_object('reason', 'not_found'); end if;
  if r.account_id = auth.uid() then return jsonb_build_object('reason', 'not_yourself'); end if;
  if r.admin_level = p_level then return jsonb_build_object('reason', 'unchanged'); end if;
  if r.admin_level = 'owner' and (select count(*) from public.role_grants x where x.status = 'active'
        and x.role = 'thanawia_admin' and x.admin_level = 'owner') <= 1 then
    return jsonb_build_object('reason', 'last_owner');
  end if;
  update public.role_grants x set admin_level = p_level where x.id = r.id;
  perform public.admin_audit('set_level', 'role_grant', r.id::text, null, p_reason,
                             jsonb_build_object('before', r.admin_level, 'after', p_level));
  return jsonb_build_object('outcome', 'saved');
end;
$$;

-- ---------------------------------------------------------------------------
-- Audit log (read)
-- ---------------------------------------------------------------------------
create function public.admin_audit_log(p_search text, p_action text, p_entity text, p_from date, p_to date,
                                       p_offset integer, p_limit integer)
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
    select a.*, u.email as actor_email, c.name as center_name
      from public.audit_log a
      left join auth.users u on u.id = a.actor
      left join public.centers c on c.id = a.center_id
     where (coalesce(p_action, 'all') = 'all' or a.action = p_action)
       and (coalesce(p_entity, 'all') = 'all' or a.entity = p_entity)
       and (p_from is null or (a.at at time zone 'Africa/Cairo')::date >= p_from)
       and (p_to is null or (a.at at time zone 'Africa/Cairo')::date <= p_to)
       and (btrim(coalesce(p_search, '')) = ''
            or (coalesce(u.email, '') || ' ' || coalesce(a.entity_id, '') || ' ' || coalesce(c.name, '') || ' '
                || coalesce(a.reason, '')) ilike public.like_pattern(p_search))
  )
  select (select count(*) from filtered),
         coalesce((select jsonb_agg(jsonb_build_object('id', f.id, 'at', f.at, 'actor', f.actor_email,
             'action', f.action, 'entity', f.entity, 'entity_id', f.entity_id, 'center_name', f.center_name,
             'reason', f.reason, 'outcome', f.outcome, 'details', f.details) order by f.at desc, f.id desc)
           from (select * from filtered order by at desc, id desc offset greatest(coalesce(p_offset, 0), 0)
                  limit public.page_limit(p_limit)) f), '[]'::jsonb)
    into v_total, v;
  return jsonb_build_object('outcome', 'page', 'total', v_total, 'rows', v);
end;
$$;

-- ---------------------------------------------------------------------------
-- Analytics
-- ---------------------------------------------------------------------------
-- Definitions: students are student accounts (migration 16 note); an
-- enrollment is a confirmed booking of a period that has not ended; the
-- approval rate is confirmed / (confirmed + rejected) among requests made in
-- the range; the cancellation rate is canceled (by a student, a center or an
-- administrator, not expired holds) / requests made in the range.
create function public.admin_report(p_from date, p_to date, p_center_id text, p_area_id text)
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
         limit 200) q), '[]'::jsonb));
end;
$$;

-- ---------------------------------------------------------------------------
-- Privileges: signed-in accounts call; every function checks admin_gate().
-- ---------------------------------------------------------------------------
do $$
declare
  f text;
begin
  for f in select p.oid::regprocedure::text from pg_proc p
            where p.pronamespace = 'public'::regnamespace and p.proname like 'admin\_%'
              and p.proname not in ('admin_gate', 'admin_audit') loop
    execute format('revoke all on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end;
$$;

commit;
