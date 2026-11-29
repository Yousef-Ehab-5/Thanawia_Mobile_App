-- Hosted check of the maintenance jobs (migration 27). Everything happens in
-- one transaction that is ROLLED BACK: synthetic "mh-" records only, nothing
-- stays. Ends with the row "maintenance hosted checks passed" (or an error).
--
-- Checks: nobody but the service role or the owner can run or read the jobs
-- (student, center owner, administrator, visitor); a failure inside a job
-- (injected without changing any table: the run carries a suspended account's
-- identity, so migration 24's guard refuses the booking change) is recorded
-- and changes nothing; the next run recovers; a repeated run finds nothing;
-- the cleanup removes only signals older than 14 days; the administrator's
-- status view answers and a center owner is refused. Overlapping runs need two
-- connections: concurrency_test.py locally, and the scheduler itself on hosted
-- (checklist O).
--
-- Run in the SQL editor of the development project, or through the Supabase
-- connector. Ran on 30 Nov 2026: passed.

begin;

create schema mh_test;
grant usage on schema mh_test to anon, authenticated, service_role;
create function mh_test.state_of(stmt text) returns text language plpgsql as $$
begin execute stmt; return '00000'; exception when others then return sqlstate; end; $$;
create function mh_test.as_user(who text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('mh.' || who), 'role', 'authenticated', 'aal', 'aal2')::text, true);
end; $$;
grant execute on all functions in schema mh_test to anon, authenticated, service_role;

do $$
declare
  names text[] := array['s1', 'blocked', 'owner', 'admin'];
  ids uuid[] := array[gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid()];
  born text := (current_date - interval '16 years')::date::text;
  i integer;
begin
  for i in 1..4 loop
    insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
    values (ids[i], '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            'mh-' || names[i] || '@example.test', now(),
            jsonb_build_object('first_name', 'Mh', 'second_name', 'Test', 'last_name', initcap(names[i]),
              'date_of_birth', born, 'area_id', 'shoubra', 'system_id', 'thanaweya-amma',
              'grade_id', 'secondary-3', 'track_id', 'ta-science'));
    perform set_config('mh.' || names[i], ids[i]::text, true);
  end loop;
  insert into public.account_suspensions (account_id, reason) values (ids[2], 'Failure injection');
  insert into public.centers (id, name, status, is_demo) values ('mh-c', 'MH Center', 'published', true);
  insert into public.branches (id, center_id, name, area_id, status, verified_on, is_demo) values
    ('mh-c-1', 'mh-c', 'A', 'shoubra', 'published', current_date, true);
  insert into public.teachers (id, name, main_subject_id, status, is_demo)
  values ('mh-t', 'MH Teacher', 'physics', 'published', true);
  insert into public.teacher_center_affiliations (teacher_id, center_id, status) values ('mh-t', 'mh-c', 'active');
  insert into public.offerings (id, teacher_id, branch_id, subject_id, status, verified_on, is_demo)
  values ('mh-g', 'mh-t', 'mh-c-1', 'physics', 'published', current_date, true);
  insert into public.offering_grades values ('mh-g', 'secondary-3');
  insert into public.role_grants (account_id, role, center_id) values (ids[3], 'center_owner', 'mh-c');
  insert into public.role_grants (account_id, role, admin_level) values (ids[4], 'thanawia_admin', 'staff');
  insert into public.group_booking_settings (offering_id, bookings_enabled, requires_registration, is_demo)
  values ('mh-g', true, false, true);
  insert into public.booking_periods (id, offering_id, kind, label, starts_on, ends_on, opens_on,
                                      price_piasters, quota, quota_confirmed_on, bookings_open, is_demo) values
    ('mh-p', 'mh-g', 'month', 'One', current_date + 10, current_date + 40, current_date - 1, 80000, 5, current_date, true, true);
  insert into public.period_sessions (period_id, session_date, start_time, end_time) values
    ('mh-p', current_date + 10, '18:00', '19:30');
end;
$$;

do $$
declare
  j jsonb;
  b uuid;
  n integer;
begin
  set local role authenticated;
  perform mh_test.as_user('s1');
  b := (public.request_booking('mh-p', 'mh-key-0001') ->> 'booking_id')::uuid;
  foreach j in array array['"s1"', '"owner"', '"admin"']::jsonb[] loop
    perform mh_test.as_user(j #>> '{}');
    if mh_test.state_of($q$select public.run_maintenance('expire_holds')$q$) <> '42501'
       or mh_test.state_of($q$select public.run_maintenance('prune_signals')$q$) <> '42501'
       or mh_test.state_of('select public.expire_holds_batch(10)') <> '42501'
       or mh_test.state_of('select public.prune_signals_batch(10)') <> '42501'
       or mh_test.state_of('select count(*) from public.maintenance_runs') <> '42501' then
      raise exception 'an account could run or read the jobs: %', j;
    end if;
  end loop;
  reset role;
  set local role anon;
  if mh_test.state_of($q$select public.run_maintenance('expire_holds')$q$) <> '42501'
     or mh_test.state_of('select public.admin_maintenance_status()') <> '42501' then
    raise exception 'a visitor could run or read the jobs';
  end if;
  reset role;

  perform set_config('thanawia.clock_offset', '3 days', true);
  perform mh_test.as_user('blocked');
  j := public.run_maintenance('expire_holds');
  if j ->> 'outcome' <> 'failed' or (select status from public.bookings where id = b) <> 'pending'
     or not exists (select 1 from public.maintenance_runs where outcome = 'failed' and error like '23514:%') then
    raise exception 'failure handling: %', j;
  end if;
  perform set_config('request.jwt.claims', '', true);
  j := public.run_maintenance('expire_holds');
  if j ->> 'outcome' <> 'done' or (j ->> 'rows')::int < 1
     or (select status || '/' || expired_hold::text from public.bookings where id = b) <> 'canceled/true'
     or not exists (select 1 from public.lifecycle_events where booking_id = b and event = 'booking_hold_expired' and actor_role = 'system')
     or not exists (select 1 from public.student_events where ref_id = b::text and kind = 'booking_changed') then
    raise exception 'recovery: %', j;
  end if;
  j := public.run_maintenance('expire_holds');
  if (j ->> 'rows')::int <> 0
     or (select count(*) from public.lifecycle_events where booking_id = b and event = 'booking_hold_expired') <> 1 then
    raise exception 'not idempotent: %', j;
  end if;
  perform set_config('thanawia.clock_offset', '', true);

  insert into public.student_events (student_id, kind, ref_id, at)
  select current_setting('mh.s1')::uuid, 'booking_changed', 'old-' || g, now() - interval '15 days'
    from generate_series(1, 5) g;
  select count(*) into n from public.student_events;
  j := public.run_maintenance('prune_signals');
  if (j ->> 'rows')::int <> 5 or (select count(*) from public.student_events) <> n - 5
     or exists (select 1 from public.student_events where at < now() - interval '14 days') then
    raise exception 'prune: %', j;
  end if;
  if (public.run_maintenance('prune_signals') ->> 'rows')::int <> 0 then raise exception 'prune not idempotent'; end if;

  set local role authenticated;
  perform mh_test.as_user('admin');
  j := public.admin_maintenance_status();
  if j ->> 'outcome' <> 'maintenance'
     or not (j -> 'jobs') @> '[{"job": "expire_holds", "last_outcome": "done", "overdue": false, "backlog": 0},
                              {"job": "prune_signals", "last_outcome": "done", "overdue": false, "backlog": 0}]' then
    raise exception 'status: %', j;
  end if;
  perform mh_test.as_user('owner');
  if public.admin_maintenance_status() ->> 'outcome' is not null then raise exception 'owner read the status'; end if;
  reset role;
end;
$$;

select 'maintenance hosted checks passed' as result;
rollback;
