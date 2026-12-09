-- SYNTHETIC DEVELOPMENT DATA for registration and booking. Run AFTER
-- dev_demo_catalog.sql and the registration/booking migration. Every row belongs to
-- a demo center or a demo group (is_demo = true): nothing here is a real policy,
-- fee, quota or date, and nothing here may be run on a production database.
-- Re-running replaces the demo rows only (safe to repeat).
--
-- What it creates, relative to TODAY (so it never goes stale):
--   * a registration policy for each demo center, for the academic year that
--     contains today: open from 30 days ago for 60 days;
--   * booking settings for each in-person demo group (bookings enabled: demo
--     groups need no written agreement; registration required);
--   * one "next month" period per in-person demo group, its sessions generated from
--     the group's weekly slots, with a demo quota of 10 confirmed today.

begin;

delete from public.booking_periods where is_demo;
delete from public.group_booking_settings where is_demo;
delete from public.registration_policies where is_demo;

insert into public.registration_policies
  (center_id, academic_year_id, enabled, opens_on, closes_on, fee_piasters,
   submission_limit, hold_hours, cancel_notice_hours, is_demo)
select c.id, y.id, true, current_date - 30, current_date + 30, 10000, 3, 48, 24, true
  from public.centers c
  join public.academic_years y on current_date between y.starts_on and y.ends_on
 where c.is_demo;

insert into public.group_booking_settings (offering_id, bookings_enabled, requires_registration, is_demo)
select o.id, true, true, true
  from public.offerings o
 where o.is_demo and o.branch_id is not null and o.status = 'published';

with months as (
  select date_trunc('month', current_date + interval '1 month')::date as first_day
), periods as (
  insert into public.booking_periods
    (id, offering_id, kind, label, starts_on, ends_on, opens_on, price_piasters,
     quota, quota_confirmed_on, is_demo)
  select 'demo-period-' || o.id || '-' || to_char(m.first_day, 'YYYY-MM'),
         o.id, 'month', to_char(m.first_day, 'FMMonth YYYY'),
         m.first_day, (m.first_day + interval '1 month - 1 day')::date,
         current_date - 1,
         -- The group's per-session price times the lectures this month really has
         -- (never "four": a month can have four or five of the same weekday).
         coalesce(o.price_piasters, 0) * (
           select count(*) from public.schedule_slots w
             join generate_series(m.first_day, (m.first_day + interval '1 month - 1 day')::date,
                                  interval '1 day') g
               on lower(to_char(g, 'FMDay')) = w.day
            where w.offering_id = o.id),
         10, current_date, true
    from public.offerings o cross join months m
   where o.is_demo and o.branch_id is not null and o.status = 'published'
  returning id, offering_id, starts_on, ends_on
)
insert into public.period_sessions (period_id, session_date, start_time, end_time)
select p.id, d::date, s.start_time, s.end_time
  from periods p
  join public.schedule_slots s on s.offering_id = p.offering_id
  join generate_series(p.starts_on, p.ends_on, interval '1 day') d
    on lower(to_char(d, 'FMDay')) = s.day;

commit;
