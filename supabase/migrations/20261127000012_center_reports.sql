-- Thanawia: the Center Dashboard's reports (Phase 4E).
--
-- center_report(center, from, to) answers, for one center and a range of
-- Cairo dates (at most 366 days), from the server's own rows:
--   * booking requests made in the range by outcome (confirmed, rejected,
--     waiting, expired, canceled by the student, canceled by the center),
--     and the median time the center took to decide;
--   * registrations sent in the range by status;
--   * the seat fill of each booking period that overlaps the range
--     (confirmed and live holds against the Thanawia quota);
--   * the number of distinct students with a confirmed booking.
-- An expired hold counts as expired at read time (app_now()), never as
-- waiting. Only members of the center get an answer; nothing is written.

begin;

create function public.center_report(p_center_id text, p_from date, p_to date)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  now_at timestamptz := public.app_now();
  v_bookings jsonb;
  v_registrations jsonb;
  v_periods jsonb;
  v_students integer;
begin
  if auth.uid() is null or not public.is_center_member(p_center_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if p_from is null or p_to is null or p_to < p_from or p_to - p_from > 366 then
    return jsonb_build_object('reason', 'invalid_range');
  end if;

  with b as (
    select bk.*,
           case
             when bk.status = 'pending' and now_at >= bk.hold_ends_at then 'expired'
             when bk.status = 'pending' then 'waiting'
             when bk.status = 'canceled' and bk.expired_hold then 'expired'
             when bk.status = 'canceled' and bk.ended_by = 'student' then 'canceled_by_student'
             when bk.status = 'canceled' then 'canceled_by_center'
             else bk.status
           end as outcome
      from public.bookings bk
      join public.booking_periods p on p.id = bk.period_id
      join public.offerings o on o.id = p.offering_id
      join public.branches br on br.id = o.branch_id
     where br.center_id = p_center_id
       and (bk.requested_at at time zone 'Africa/Cairo')::date between p_from and p_to
  )
  select jsonb_build_object(
           'total', count(*),
           'confirmed', count(*) filter (where outcome = 'confirmed'),
           'rejected', count(*) filter (where outcome = 'rejected'),
           'waiting', count(*) filter (where outcome = 'waiting'),
           'expired', count(*) filter (where outcome = 'expired'),
           'canceled_by_student', count(*) filter (where outcome = 'canceled_by_student'),
           'canceled_by_center', count(*) filter (where outcome = 'canceled_by_center'),
           'median_decision_hours',
             round((percentile_cont(0.5) within group (
               order by extract(epoch from (decided_at - requested_at)) / 3600.0)
               filter (where decided_by is not null and decided_at is not null
                         and (status in ('confirmed', 'rejected'))))::numeric, 1)
         ),
         count(distinct student_id) filter (where outcome = 'confirmed')
    into v_bookings, v_students
    from b;

  select jsonb_build_object(
           'total', count(*),
           'pending', count(*) filter (where r.status = 'pending'),
           'confirmed', count(*) filter (where r.status = 'confirmed'),
           'rejected', count(*) filter (where r.status = 'rejected'),
           'canceled', count(*) filter (where r.status = 'canceled')
         )
    into v_registrations
    from public.registrations r
   where r.center_id = p_center_id
     and (r.submitted_at at time zone 'Africa/Cairo')::date between p_from and p_to;

  select coalesce(jsonb_agg(row_to_json(x) order by x.starts_on, x.class_title), '[]'::jsonb)
    into v_periods
    from (
      select p.id as period_id, p.label, p.starts_on, p.ends_on, p.quota,
             s.name || ' · ' || t.name || coalesce(' · ' || o.group_label, '') as class_title,
             br.name as branch_name,
             (select count(*) from public.bookings bk
               where bk.period_id = p.id and bk.status = 'confirmed')::int as confirmed,
             (select count(*) from public.bookings bk
               where bk.period_id = p.id and bk.status = 'pending' and now_at < bk.hold_ends_at)::int as held
        from public.booking_periods p
        join public.offerings o on o.id = p.offering_id
        join public.branches br on br.id = o.branch_id
        join public.teachers t on t.id = o.teacher_id
        join public.subjects s on s.id = o.subject_id
       where br.center_id = p_center_id
         and p.starts_on <= p_to and p.ends_on >= p_from
       order by p.starts_on
       limit 200
    ) x;

  return jsonb_build_object(
    'outcome', 'report',
    'from', p_from,
    'to', p_to,
    'bookings', v_bookings,
    'registrations', v_registrations,
    'periods', v_periods,
    'students_confirmed', coalesce(v_students, 0)
  );
end;
$$;

revoke all on function public.center_report(text, date, date) from public, anon;
grant execute on function public.center_report(text, date, date) to authenticated;

commit;
