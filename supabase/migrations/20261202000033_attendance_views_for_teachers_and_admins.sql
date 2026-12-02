-- Thanawia: attendance views for teachers and administrators (2 Dec 2026).
--
-- * Teachers see, for their OWN groups only, the lectures with their counts
--   and each lecture's roster (names, grade, attendance and how it was
--   recorded). They see no payment information. They can record and correct
--   attendance for their own groups with teacher_set_attendance (migration 31).
-- * Administrators MONITOR: totals, rates, a per-center table, a daily series,
--   scan results (how many accepted, duplicated, refused and why), manual
--   corrections and the cash totals centers recorded. They see no student name,
--   no ticket and no receipt line, and they cannot record or change anything.
--   Every function requires an active administrator at two-step verification
--   (admin_gate). The scan log shows the staff member (email), the center, the
--   method and the result.
--
-- "Expected" counts the confirmed bookings of each lecture up to today; a
-- booking canceled since is not counted (an approximation, stated on screen).
--
-- Non-destructive: only new functions.

begin;

-- ---------------------------------------------------------------------------
-- Teacher
-- ---------------------------------------------------------------------------
create function public.teacher_attendance_sessions(p_teacher_id text, p_from date, p_to date)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not public.is_teacher_account(p_teacher_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if p_from is null or p_to is null or p_to < p_from or p_to - p_from > 31 then
    return jsonb_build_object('reason', 'invalid_range');
  end if;
  return jsonb_build_object('outcome', 'sessions', 'rows', coalesce((
    select jsonb_agg(row order by (row ->> 'date'), (row ->> 'start'))
      from (
        select jsonb_build_object(
          'period_id', p.id, 'offering_id', o.id, 'class_title', public.teacher_class_title(o),
          'center', c.name, 'branch', br.name,
          'date', s.session_date, 'start', to_char(s.start_time, 'HH24:MI'), 'end', to_char(s.end_time, 'HH24:MI'),
          'expected', (select count(*) from public.bookings b where b.period_id = p.id and b.status = 'confirmed'),
          'present', (select count(*) from public.attendance_records a where a.period_id = p.id
                        and a.session_date = s.session_date and a.start_time = s.start_time and a.status = 'present'),
          'late', (select count(*) from public.attendance_records a where a.period_id = p.id
                     and a.session_date = s.session_date and a.start_time = s.start_time and a.status = 'late'),
          'absent', (select count(*) from public.attendance_records a where a.period_id = p.id
                       and a.session_date = s.session_date and a.start_time = s.start_time and a.status = 'absent'),
          'excused', (select count(*) from public.attendance_records a where a.period_id = p.id
                        and a.session_date = s.session_date and a.start_time = s.start_time and a.status = 'excused')) as row
          from public.period_sessions s
          join public.booking_periods p on p.id = s.period_id
          join public.offerings o on o.id = p.offering_id and o.teacher_id = p_teacher_id
          join public.centers c on c.id = public.offering_center(o.id)
          left join public.branches br on br.id = o.branch_id
         where s.session_date between p_from and p_to
         limit 300) x), '[]'::jsonb));
end;
$$;

create function public.teacher_attendance_roster(p_teacher_id text, p_period_id text, p_date date, p_start time)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not public.is_teacher_account(p_teacher_id)
     or not exists (select 1 from public.booking_periods p join public.offerings o on o.id = p.offering_id
                     where p.id = p_period_id and o.teacher_id = p_teacher_id)
     or not exists (select 1 from public.period_sessions s
                     where s.period_id = p_period_id and s.session_date = p_date and s.start_time = p_start) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  return jsonb_build_object('outcome', 'roster', 'rows', coalesce((
    select jsonb_agg(jsonb_build_object(
        'booking_id', b.id,
        'student_name', sp.first_name || ' ' || sp.last_name,
        'grade', g.name,
        'attendance', (select jsonb_build_object('status', a.status, 'method', a.method, 'at', a.recorded_at,
                                                 'role', a.recorded_role)
                         from public.attendance_records a
                        where a.booking_id = b.id and a.session_date = p_date and a.start_time = p_start))
      order by sp.first_name, sp.last_name)
      from public.bookings b
      left join public.student_profiles sp on sp.id = b.student_id
      left join public.grades g on g.id = sp.grade_id
     where b.period_id = p_period_id and b.status = 'confirmed'), '[]'::jsonb));
end;
$$;

-- ---------------------------------------------------------------------------
-- Administrators
-- ---------------------------------------------------------------------------
create function public.admin_attendance_overview(p_from date, p_to date, p_center_id text default null)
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
           and (p_center_id is null or public.offering_center(p.offering_id) = p_center_id)),
      att as (
        select a.status, a.method from public.attendance_records a
          join public.booking_periods p on p.id = a.period_id
         where a.session_date between p_from and p_to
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
               and (p_center_id is null or s2.center_id = p_center_id)
             group by s2.result) r), '{}'::jsonb))
        from public.ticket_scans s
       where public.cairo_today(s.at) between p_from and p_to
         and (p_center_id is null or s.center_id = p_center_id)),
    'corrections', (
      select count(*) from public.attendance_events e
        join public.booking_periods p on p.id = e.period_id
       where e.from_status is not null and public.cairo_today(e.at) between p_from and p_to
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
         where p_center_id is null or c.id = p_center_id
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
             and (p_center_id is null or public.offering_center(p.offering_id) = p_center_id)
           group by a.session_date) d), '[]'::jsonb));
end;
$$;

create function public.admin_scan_log(p_offset integer default 0, p_center_id text default null, p_result text default null)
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
               where (p_center_id is null or s.center_id = p_center_id)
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
           where (p_center_id is null or s.center_id = p_center_id)
             and (p_result is null or s.result = p_result)
           order by s.id desc
           offset greatest(coalesce(p_offset, 0), 0) limit 25) x), '[]'::jsonb));
end;
$$;

revoke all on function public.teacher_attendance_sessions(text, date, date) from public, anon;
revoke all on function public.teacher_attendance_roster(text, text, date, time) from public, anon;
revoke all on function public.admin_attendance_overview(date, date, text) from public, anon;
revoke all on function public.admin_scan_log(integer, text, text) from public, anon;
grant execute on function public.teacher_attendance_sessions(text, date, date) to authenticated;
grant execute on function public.teacher_attendance_roster(text, text, date, time) to authenticated;
grant execute on function public.admin_attendance_overview(date, date, text) to authenticated;
grant execute on function public.admin_scan_log(integer, text, text) to authenticated;

commit;
