-- Tests for 20261127000012_center_reports.sql. Everything is rolled back; ids
-- start with "cr-". Look for the notice "center report tests passed".

begin;

create schema cr_test;
grant usage on schema cr_test to authenticated;
create function cr_test.call(stmt text) returns jsonb language plpgsql as $$
declare j jsonb; begin execute stmt into j; return j; end; $$;
create function cr_test.as_user(who text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('cr.' || who), 'role', 'authenticated')::text, true);
end; $$;
grant execute on all functions in schema cr_test to authenticated;

do $$
declare
  ids uuid[] := array[gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid(),
                      gen_random_uuid(), gen_random_uuid(), gen_random_uuid()];
  names text[] := array['staff_a', 'owner_b', 's1', 's2', 's3', 's4', 's5'];
  born text := (current_date - interval '16 years')::date::text;
  i integer;
  today date := (now() at time zone 'Africa/Cairo')::date;
begin
  for i in 1..7 loop
    insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data)
    values (ids[i], '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            'cr-' || names[i] || '@example.test',
            jsonb_build_object('first_name', 'Test', 'second_name', 'Report', 'last_name', 'Person', 'date_of_birth', born,
              'area_id', 'shoubra', 'system_id', 'thanaweya-amma', 'grade_id', 'secondary-3', 'track_id', 'ta-science'));
    perform set_config('cr.' || names[i], ids[i]::text, true);
  end loop;
  insert into public.centers (id, name, status, is_demo) values
    ('cr-a', 'CR A', 'published', true), ('cr-b', 'CR B', 'published', true);
  insert into public.branches (id, center_id, name, area_id, status, verified_on, is_demo) values
    ('cr-a-1', 'cr-a', 'A one', 'shoubra', 'published', current_date, true),
    ('cr-b-1', 'cr-b', 'B one', 'shoubra', 'published', current_date, true);
  insert into public.teachers (id, name, main_subject_id, status, is_demo) values
    ('cr-t', 'CR Teacher', 'physics', 'published', true);
  insert into public.teacher_center_affiliations (teacher_id, center_id, status) values
    ('cr-t', 'cr-a', 'active'), ('cr-t', 'cr-b', 'active');
  insert into public.offerings (id, teacher_id, branch_id, subject_id, group_label, status, is_demo) values
    ('cr-o', 'cr-t', 'cr-a-1', 'physics', 'G1', 'published', true),
    ('cr-ob', 'cr-t', 'cr-b-1', 'physics', null, 'published', true);
  insert into public.booking_periods (id, offering_id, kind, label, starts_on, ends_on, opens_on, price_piasters, quota, is_demo) values
    ('cr-p', 'cr-o', 'month', 'This month', today, today + 27, today - 5, 80000, 10, true),
    ('cr-pb', 'cr-ob', 'month', 'B month', today, today + 27, today - 5, 80000, 5, true),
    -- Next month at A, and a period of A that ended long ago.
    ('cr-p2', 'cr-o', 'month', 'Next month', today + 40, today + 67, today, 80000, 8, true),
    ('cr-p0', 'cr-o', 'month', 'Old month', today - 120, today - 93, today - 130, 80000, 8, true);
  -- At A: confirmed (decided 4 h after the request), confirmed (2 h), rejected
  -- (6 h), a live hold, an expired hold, a student cancellation.
  insert into public.bookings (student_id, period_id, status, requested_at, hold_ends_at, idempotency_key,
                               decided_at, decided_by, ended_by, expired_hold, is_demo) values
    (ids[3], 'cr-p', 'confirmed', now() - interval '10 hours', now() + interval '1 day', 'cr-key-0001',
     now() - interval '6 hours', ids[1], null, false, true),
    (ids[4], 'cr-p', 'confirmed', now() - interval '10 hours', now() + interval '1 day', 'cr-key-0002',
     now() - interval '8 hours', ids[1], null, false, true),
    (ids[5], 'cr-p', 'rejected', now() - interval '10 hours', now() + interval '1 day', 'cr-key-0003',
     now() - interval '4 hours', ids[1], 'center', false, true),
    (ids[6], 'cr-p', 'pending', now() - interval '1 hours', now() + interval '1 day', 'cr-key-0004',
     null, null, null, false, true),
    (ids[7], 'cr-p', 'pending', now() - interval '3 hours', now() - interval '1 minute', 'cr-key-0005',
     null, null, null, false, true),
    (ids[5], 'cr-p', 'canceled', now() - interval '2 hours', now() + interval '1 day', 'cr-key-0006',
     now() - interval '1 hours', ids[5], 'student', false, true),
    -- At B, never counted for A.
    (ids[3], 'cr-pb', 'confirmed', now() - interval '2 hours', now() + interval '1 day', 'cr-key-0007',
     now() - interval '1 hours', ids[2], null, false, true);
  insert into public.role_grants (account_id, role, center_id) values
    (ids[1], 'center_staff', 'cr-a'), (ids[2], 'center_owner', 'cr-b');
end;
$$;

do $$
declare
  j jsonb;
  today date := (now() at time zone 'Africa/Cairo')::date;
  p jsonb;
begin
  set local role authenticated;

  -- Only members; ranges are checked.
  perform cr_test.as_user('owner_b');
  j := cr_test.call(format('select public.center_report(%L, %L, %L)', 'cr-a', today - 1, today));
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'B read A report: %', j; end if;
  perform cr_test.as_user('s1');
  j := cr_test.call(format('select public.center_report(%L, %L, %L)', 'cr-a', today - 1, today));
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'student read report: %', j; end if;
  perform cr_test.as_user('staff_a');
  j := cr_test.call(format('select public.center_report(%L, %L, %L)', 'cr-a', today, today - 1));
  if j ->> 'reason' is distinct from 'invalid_range' then raise exception 'reversed range: %', j; end if;
  j := cr_test.call(format('select public.center_report(%L, %L, %L)', 'cr-a', today - 400, today));
  if j ->> 'reason' is distinct from 'invalid_range' then raise exception 'long range: %', j; end if;

  j := cr_test.call(format('select public.center_report(%L, %L, %L)', 'cr-a', today - 1, today));
  if j ->> 'outcome' is distinct from 'report' then raise exception 'report: %', j; end if;
  if (j -> 'bookings' ->> 'total')::int <> 6
     or (j -> 'bookings' ->> 'confirmed')::int <> 2
     or (j -> 'bookings' ->> 'rejected')::int <> 1
     or (j -> 'bookings' ->> 'waiting')::int <> 1
     or (j -> 'bookings' ->> 'expired')::int <> 1
     or (j -> 'bookings' ->> 'canceled_by_student')::int <> 1
     or (j -> 'bookings' ->> 'canceled_by_center')::int <> 0 then
    raise exception 'booking counts: %', j -> 'bookings';
  end if;
  -- Decisions took 4, 2 and 6 hours: median 4.
  if (j -> 'bookings' ->> 'median_decision_hours')::numeric <> 4.0 then
    raise exception 'median: %', j -> 'bookings';
  end if;
  if (j ->> 'students_confirmed')::int <> 2 then raise exception 'students: %', j; end if;
  -- This month and next month (upcoming), not the one that ended.
  if jsonb_array_length(j -> 'periods') <> 2
     or j -> 'periods' -> 1 ->> 'label' <> 'Next month' then
    raise exception 'periods: %', j -> 'periods';
  end if;
  p := j -> 'periods' -> 0;
  if (p ->> 'confirmed')::int <> 2 or (p ->> 'held')::int <> 1 or (p ->> 'quota')::int <> 10
     or p ->> 'class_title' <> 'Physics · CR Teacher · G1' then
    raise exception 'period row: %', p;
  end if;

  -- A range before the requests counts none of them.
  j := cr_test.call(format('select public.center_report(%L, %L, %L)', 'cr-a', today - 30, today - 20));
  if (j -> 'bookings' ->> 'total')::int <> 0 then raise exception 'old range: %', j; end if;

  reset role;
  raise notice 'center report tests passed';
end;
$$;

rollback;
