-- Real-catalog statistics: no fictional record or test account is counted.
--
-- Migration 38 filtered the administrator lists and most counts. Still counted
-- in real mode: fictional teachers, centers and registrations in the weekly
-- figures; the whole attendance overview and scan log; invitations and recent
-- activity of fictional centers; and the test accounts among students.
--
-- Everything here only HIDES, and only for requests that ask for the real
-- catalog; the fixtures configuration counts as before. Nothing is changed or
-- deleted. The audit log, the security events and account permissions stay
-- complete on purpose: a security record is never hidden.
--
-- Function bodies are those of migrations 28, 33 and 38 with only the filters.

begin;

-- Whether a record belongs in the figures of this request. A null id (an item
-- with no center or teacher) is counted.
create function public.center_counted(p_center_id text)
returns boolean language sql stable security definer set search_path = ''
as $$
  select not public.catalog_real_only()
      or not exists (select 1 from public.centers c where c.id = p_center_id and c.is_demo)
$$;
create function public.teacher_counted(p_teacher_id text)
returns boolean language sql stable security definer set search_path = ''
as $$
  select not public.catalog_real_only()
      or not exists (select 1 from public.teachers t where t.id = p_teacher_id and t.is_demo)
$$;
create function public.offering_counted(p_offering_id text)
returns boolean language sql stable security definer set search_path = ''
as $$
  select not public.catalog_real_only()
      or not exists (select 1 from public.offerings o where o.id = p_offering_id and o.is_demo)
$$;
revoke all on function public.center_counted(text) from public, anon, authenticated;
revoke all on function public.teacher_counted(text) from public, anon, authenticated;
revoke all on function public.offering_counted(text) from public, anon, authenticated;

create or replace function public.student_account_ids()
returns table (account_id uuid)
language sql
stable
security definer
set search_path = ''
as $$
  select p.id from public.student_profiles p where p.status = 'active'
     and (not public.catalog_real_only()
          or not exists (select 1 from auth.users u
                          where u.id = p.id and public.is_reserved_test_email(u.email)))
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
           and public.center_counted(i.center_id) and public.teacher_counted(i.teacher_id)
        union all
        select jsonb_build_object('id', s.id, 'kind', 'center_staff', 'email', s.email, 'expires_at', s.expires_at,
               'target', (select c.name from public.centers c where c.id = s.center_id))
          from public.staff_invitations s
         where s.status = 'pending' and s.expires_at > now_at and s.expires_at <= now_at + interval '48 hours'
           and public.center_counted(s.center_id)) q), '[]'::jsonb),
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
    'invitations_pending', (select count(*) from public.role_invitations where status = 'pending' and expires_at > now_at
                              and public.center_counted(center_id) and public.teacher_counted(teacher_id))
                         + (select count(*) from public.staff_invitations where status = 'pending' and expires_at > now_at
                              and public.center_counted(center_id)),
    'accounts_suspended', (select count(*) from public.account_suspensions where lifted_at is null)
  ) into v;
  return jsonb_build_object(
    'outcome', 'overview', 'metrics', v,
    'attention', public.admin_queues(),
    'recent', coalesce((select jsonb_agg(jsonb_build_object('at', a.at, 'action', a.action, 'entity', a.entity,
        'entity_id', a.entity_id, 'reason', a.reason, 'center_name', c.name,
        'actor', (select u.email from auth.users u where u.id = a.actor)) order by a.at desc)
      from (select * from public.audit_log where public.center_counted(center_id)
             order by at desc, id desc limit 12) a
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
                      where public.teacher_counted(t.id)
                        and (t.created_at at time zone 'Africa/Cairo')::date between greatest(w.d, p_from) and least(w.d + 6, p_to)),
        'centers', (select count(*) from public.centers c
                      where public.center_counted(c.id)
                        and (c.created_at at time zone 'Africa/Cairo')::date between greatest(w.d, p_from) and least(w.d + 6, p_to)),
        'registrations', (select count(*) from public.registrations r
                           where (p_center_id is null or r.center_id = p_center_id)
                             and (not public.catalog_real_only() or not r.is_demo)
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

create or replace function public.admin_attendance_overview(p_from date, p_to date, p_center_id text default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  v_today date := public.cairo_today(public.app_now());
  v_to date;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if p_from is null or p_to is null or p_to < p_from or p_to - p_from > 92 then
    return jsonb_build_object('reason', 'invalid_range');
  end if;
  if p_center_id is not null and not exists (select 1 from public.centers c where c.id = p_center_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  v_to := least(p_to, v_today);
  return jsonb_build_object('outcome', 'overview',
    'from', p_from, 'to', p_to,
    'totals', (
      with sess as (
        select s.period_id, s.session_date, s.start_time, public.offering_center(p.offering_id) as center_id,
               (select count(*) from public.bookings b where b.period_id = p.id and b.status = 'confirmed') as expected
          from public.period_sessions s join public.booking_periods p on p.id = s.period_id
         where s.session_date between p_from and v_to
           and public.offering_counted(p.offering_id)
           and (p_center_id is null or public.offering_center(p.offering_id) = p_center_id)),
      att as (
        select a.status, a.method from public.attendance_records a
          join public.booking_periods p on p.id = a.period_id
         where a.session_date between p_from and p_to
           and public.offering_counted(p.offering_id)
           and (p_center_id is null or public.offering_center(p.offering_id) = p_center_id))
      select jsonb_build_object(
        'lectures', (select count(*) from sess where expected > 0),
        'expected', (select coalesce(sum(expected), 0) from sess),
        'present', (select count(*) from att where status = 'present'),
        'late', (select count(*) from att where status = 'late'),
        'absent', (select count(*) from att where status = 'absent'),
        'excused', (select count(*) from att where status = 'excused'),
        'by_qr', (select count(*) from att where method = 'qr'),
        'by_code', (select count(*) from att where method = 'code'),
        'by_manual', (select count(*) from att where method = 'manual'))),
    'scans', (
      select jsonb_build_object(
        'total', count(*),
        'accepted', count(*) filter (where s.result = 'checked_in'),
        'duplicate', count(*) filter (where s.result = 'already_checked_in'),
        'refused', count(*) filter (where s.result not in ('checked_in', 'already_checked_in')),
        'by_result', coalesce((select jsonb_object_agg(r.result, r.n) from (
            select s2.result, count(*) as n from public.ticket_scans s2
             where public.cairo_today(s2.at) between p_from and p_to
               and public.center_counted(s2.center_id)
               and (p_center_id is null or s2.center_id = p_center_id)
             group by s2.result) r), '{}'::jsonb))
        from public.ticket_scans s
       where public.cairo_today(s.at) between p_from and p_to
         and public.center_counted(s.center_id)
         and (p_center_id is null or s.center_id = p_center_id)),
    'corrections', (
      select count(*) from public.attendance_events e
        join public.booking_periods p on p.id = e.period_id
       where e.from_status is not null and public.cairo_today(e.at) between p_from and p_to
         and public.offering_counted(p.offering_id)
         and (p_center_id is null or public.offering_center(p.offering_id) = p_center_id)),
    'cash', (
      select jsonb_build_object(
        'receipts', count(*) filter (where r.status = 'recorded'),
        'recorded_piasters', coalesce(sum(r.amount_piasters) filter (where r.status = 'recorded'), 0),
        'voided', count(*) filter (where r.status = 'voided'),
        'voided_piasters', coalesce(sum(r.amount_piasters) filter (where r.status = 'voided'), 0))
        from public.payment_records r
        join public.bookings b on b.id = r.booking_id
        join public.booking_periods p on p.id = b.period_id
       where public.cairo_today(r.received_at) between p_from and p_to
         and public.offering_counted(p.offering_id)
         and (p_center_id is null or public.offering_center(p.offering_id) = p_center_id)),
    'by_center', coalesce((
      select jsonb_agg(row order by (row ->> 'center_name')) from (
        select jsonb_build_object(
          'center_id', c.id, 'center_name', c.name, 'is_demo', c.is_demo,
          'present', count(a.id) filter (where a.status = 'present'),
          'late', count(a.id) filter (where a.status = 'late'),
          'absent', count(a.id) filter (where a.status = 'absent'),
          'excused', count(a.id) filter (where a.status = 'excused'),
          'scans', (select count(*) from public.ticket_scans s where s.center_id = c.id
                      and public.cairo_today(s.at) between p_from and p_to),
          'refused_scans', (select count(*) from public.ticket_scans s where s.center_id = c.id
                              and s.result not in ('checked_in', 'already_checked_in')
                              and public.cairo_today(s.at) between p_from and p_to),
          'cash_piasters', (select coalesce(sum(r.amount_piasters), 0) from public.payment_records r
                              join public.bookings b on b.id = r.booking_id
                              join public.booking_periods p2 on p2.id = b.period_id
                             where r.status = 'recorded' and public.offering_center(p2.offering_id) = c.id
                               and public.cairo_today(r.received_at) between p_from and p_to)) as row
          from public.centers c
          left join public.booking_periods p on public.offering_center(p.offering_id) = c.id
          left join public.attendance_records a on a.period_id = p.id and a.session_date between p_from and p_to
         where (p_center_id is null or c.id = p_center_id) and public.center_counted(c.id)
         group by c.id, c.name, c.is_demo
         having count(a.id) > 0
             or exists (select 1 from public.ticket_scans s where s.center_id = c.id
                          and public.cairo_today(s.at) between p_from and p_to)) x), '[]'::jsonb),
    'daily', coalesce((
      select jsonb_agg(jsonb_build_object('date', d.day, 'present', d.present, 'late', d.late,
                                          'absent', d.absent, 'excused', d.excused) order by d.day)
        from (
          select a.session_date as day,
                 count(*) filter (where a.status = 'present') as present,
                 count(*) filter (where a.status = 'late') as late,
                 count(*) filter (where a.status = 'absent') as absent,
                 count(*) filter (where a.status = 'excused') as excused
            from public.attendance_records a join public.booking_periods p on p.id = a.period_id
           where a.session_date between p_from and p_to
             and public.offering_counted(p.offering_id)
             and (p_center_id is null or public.offering_center(p.offering_id) = p_center_id)
           group by a.session_date) d), '[]'::jsonb));
end;
$$;

create or replace function public.admin_scan_log(p_offset integer default 0, p_center_id text default null, p_result text default null)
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
  return jsonb_build_object('outcome', 'scans',
    'total', (select count(*) from public.ticket_scans s
               where public.center_counted(s.center_id)
                 and (p_center_id is null or s.center_id = p_center_id)
                 and (p_result is null or s.result = p_result)),
    'rows', coalesce((
      select jsonb_agg(jsonb_build_object(
          'id', x.id, 'at', x.at, 'center_name', x.center_name, 'staff', x.staff, 'method', x.method,
          'result', x.result, 'class_title', x.class_title, 'session_date', x.session_date) order by x.id desc)
        from (
          select s.id, s.at, c.name as center_name, (select u.email from auth.users u where u.id = s.actor_id) as staff,
                 s.method, s.result, s.session_date,
                 (select public.class_title(o) from public.booking_periods p join public.offerings o on o.id = p.offering_id
                   where p.id = s.period_id) as class_title
            from public.ticket_scans s join public.centers c on c.id = s.center_id
           where public.center_counted(s.center_id)
             and (p_center_id is null or s.center_id = p_center_id)
             and (p_result is null or s.result = p_result)
           order by s.id desc
           offset greatest(coalesce(p_offset, 0), 0) limit 25) x), '[]'::jsonb));
end;
$$;

commit;
