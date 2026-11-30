-- Tests for 20261127000009_center_management.sql. Everything is rolled back;
-- ids start with "cm-". Look for the notice "center management tests passed".

begin;

create schema cm_test;
grant usage on schema cm_test to authenticated;
create function cm_test.call(stmt text) returns jsonb language plpgsql as $$
declare j jsonb; begin execute stmt into j; return j; end; $$;
create function cm_test.state_of(stmt text) returns text language plpgsql as $$
begin execute stmt; return '00000'; exception when others then return sqlstate; end; $$;
create function cm_test.count_of(stmt text) returns bigint language plpgsql as $$
declare n bigint; begin execute stmt into n; return n; end; $$;
create function cm_test.as_user(who text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('cm.' || who), 'role', 'authenticated')::text, true);
end; $$;
grant execute on all functions in schema cm_test to authenticated;

do $$
declare
  ids uuid[] := array[gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid()];
  names text[] := array['owner_a', 'staff_a', 'owner_b', 'student', 'other'];
  born text := (current_date - interval '16 years')::date::text;
  i integer;
begin
  for i in 1..5 loop
    insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data)
    values (ids[i], '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            'cm-' || names[i] || '@example.test',
            jsonb_build_object('first_name', 'Test', 'second_name', 'Center', 'last_name', 'Person', 'date_of_birth', born,
              'area_id', 'shoubra', 'system_id', 'thanaweya-amma', 'grade_id', 'secondary-3', 'track_id', 'ta-science'));
    perform set_config('cm.' || names[i], ids[i]::text, true);
  end loop;
  insert into public.centers (id, name, status, is_demo) values
    ('cm-a', 'CM A', 'published', true), ('cm-b', 'CM B', 'published', false);
  insert into public.branches (id, center_id, name, area_id, status, verified_on, is_demo) values
    ('cm-a-1', 'cm-a', 'A one', 'shoubra', 'published', current_date, true),
    ('cm-b-1', 'cm-b', 'B one', 'ain-shams', 'published', current_date, false);
  -- Demo teachers for the demo center A, a real teacher for the real center B
  -- (demo and real records never mix, migration 29).
  insert into public.teachers (id, name, main_subject_id, status, is_demo) values
    ('cm-t1', 'CM Teacher', 'physics', 'published', true), ('cm-t2', 'CM Other', 'math', 'published', true),
    ('cm-t3', 'CM Real Teacher', 'physics', 'published', false);
  insert into public.teacher_center_affiliations (teacher_id, center_id, status) values
    ('cm-t1', 'cm-a', 'active'), ('cm-t3', 'cm-b', 'active');
  insert into public.role_grants (account_id, role, center_id) values
    (ids[1], 'center_owner', 'cm-a'), (ids[2], 'center_staff', 'cm-a'), (ids[3], 'center_owner', 'cm-b');
end;
$$;

do $$
declare
  j jsonb;
  off_id text;
  other_id text;
  b_off text;
  period text;
  first_day date;
begin
  set local role authenticated;

  -- Create a class at A (staff may), refuse B's branch and an unassigned teacher.
  perform cm_test.as_user('staff_a');
  j := cm_test.call($q$select public.center_save_offering('cm-a', null, 'cm-t1', 'cm-b-1', 'physics', 'G1', 20000, 'per_session', array['secondary-3'])$q$);
  if j ->> 'reason' is distinct from 'invalid_branch' then raise exception 'branch of B: %', j; end if;
  j := cm_test.call($q$select public.center_save_offering('cm-a', null, 'cm-t2', 'cm-a-1', 'math', 'G1', 20000, 'per_session', array['secondary-3'])$q$);
  if j ->> 'reason' is distinct from 'teacher_not_assigned' then raise exception 'teacher: %', j; end if;
  j := cm_test.call($q$select public.center_save_offering('cm-a', null, 'cm-t1', 'cm-a-1', 'physics', 'G1', 20000, 'per_session', array['bogus'])$q$);
  if j ->> 'reason' is distinct from 'invalid_grades' then raise exception 'grades: %', j; end if;
  j := cm_test.call($q$select public.center_save_offering('cm-a', null, 'cm-t1', 'cm-a-1', 'physics', 'Group 1', 20000, 'per_session', array['secondary-3', 'secondary-2'])$q$);
  if j ->> 'outcome' is distinct from 'saved' then raise exception 'create: %', j; end if;
  off_id := j ->> 'offering_id';
  perform set_config('cm.off', off_id, true);
  if cm_test.count_of(format('select count(*) from public.offering_grades where offering_id = %L', off_id)) <> 2 then
    raise exception 'grades not saved';
  end if;

  -- Center B cannot see or change it, even by calling the functions directly.
  perform cm_test.as_user('owner_b');
  j := cm_test.call(format('select public.center_set_offering_status(%L, %L)', off_id, 'published'));
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'B published A: %', j; end if;
  j := cm_test.call(format($q$select public.center_save_offering('cm-a', %L, 'cm-t1', 'cm-a-1', 'physics', 'X', 1, 'per_session', array['secondary-3'])$q$, off_id));
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'B edited A: %', j; end if;
  j := cm_test.call(format($q$select public.center_set_slots(%L, '[{"day":"sunday","start":"10:00","end":"11:00"}]')$q$, off_id));
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'B set times: %', j; end if;
  -- B's own class for the same teacher, to test the teacher's timetable.
  j := cm_test.call($q$select public.center_save_offering('cm-b', null, 'cm-t3', 'cm-b-1', 'physics', null, 15000, 'per_session', array['secondary-3'])$q$);
  b_off := j ->> 'offering_id';
  j := cm_test.call(format($q$select public.center_set_slots(%L, '[{"day":"monday","start":"18:00","end":"20:00"}]')$q$, b_off));
  if j ->> 'outcome' is distinct from 'saved' then raise exception 'B times: %', j; end if;
  -- The same teacher's other class (a second demo group at A), to test the
  -- teacher's timetable across classes.
  perform cm_test.as_user('owner_a');
  j := cm_test.call($q$select public.center_save_offering('cm-a', null, 'cm-t1', 'cm-a-1', 'physics', 'G2', 15000, 'per_session', array['secondary-3'])$q$);
  j := cm_test.call(format($q$select public.center_set_slots(%L, '[{"day":"monday","start":"18:00","end":"20:00"}]')$q$, j ->> 'offering_id'));
  if j ->> 'outcome' is distinct from 'saved' then raise exception 'second class times: %', j; end if;

  -- Times: overlapping slots, the teacher busy elsewhere, then valid times.
  perform cm_test.as_user('staff_a');
  j := cm_test.call(format('select public.center_set_offering_status(%L, %L)', off_id, 'published'));
  if j ->> 'reason' is distinct from 'times_missing' then raise exception 'publish early: %', j; end if;
  j := cm_test.call(format($q$select public.center_set_slots(%L, '[{"day":"sunday","start":"18:00","end":"20:00"},{"day":"sunday","start":"19:00","end":"21:00"}]')$q$, off_id));
  if j ->> 'reason' is distinct from 'times_overlap' then raise exception 'overlap: %', j; end if;
  j := cm_test.call(format($q$select public.center_set_slots(%L, '[{"day":"monday","start":"19:00","end":"21:00"}]')$q$, off_id));
  if j ->> 'reason' is distinct from 'teacher_busy' then raise exception 'teacher busy: %', j; end if;
  j := cm_test.call(format($q$select public.center_set_slots(%L, '[{"day":"sunday","start":"25:00","end":"20:00"}]')$q$, off_id));
  if j ->> 'reason' is distinct from 'invalid_times' then raise exception 'bad time: %', j; end if;
  j := cm_test.call(format($q$select public.center_set_slots(%L, '[{"day":"sunday","start":"18:00","end":"20:00"},{"day":"tuesday","start":"17:00","end":"19:00"}]')$q$, off_id));
  if j ->> 'outcome' is distinct from 'saved' then raise exception 'times: %', j; end if;
  -- Listing needs an education classification (migration 21).
  j := cm_test.call(format('select public.center_set_offering_status(%L, %L)', off_id, 'published'));
  if j ->> 'reason' is distinct from 'not_classified' then raise exception 'publish unclassified: %', j; end if;
  j := cm_test.call(format($q$select public.center_save_class('cm-a', %L, 'cm-t1', 'cm-a-1', 'physics', 'Group 1', 20000,
         'per_session', array['secondary-3', 'secondary-2'], 'thanaweya-amma', 'listed',
         array['ta-science', 'ta-scientific'], (select id from public.academic_years where ends_on >= current_date
         order by starts_on limit 1))$q$, off_id));
  if j ->> 'outcome' is distinct from 'saved' then raise exception 'classify: %', j; end if;
  j := cm_test.call(format('select public.center_set_offering_status(%L, %L)', off_id, 'published'));
  if j ->> 'outcome' is distinct from 'saved' then raise exception 'publish: %', j; end if;

  -- Booking settings: a demo center may open; B (real) needs an agreement.
  j := cm_test.call(format('select public.center_set_booking_settings(%L, true, true)', off_id));
  if j ->> 'outcome' is distinct from 'saved' then raise exception 'settings: %', j; end if;
  perform cm_test.as_user('owner_b');
  j := cm_test.call(format('select public.center_set_booking_settings(%L, true, true)', b_off));
  if j ->> 'reason' is distinct from 'agreement_required' then raise exception 'real group opened: %', j; end if;

  -- A period with generated sessions; invalid dates refused.
  perform cm_test.as_user('staff_a');
  first_day := current_date + 14;
  j := cm_test.call(format($q$select public.center_save_period(%L, null, 'month', 'Test month', %L, %L, %L, 80000, 2)$q$,
                           off_id, first_day + 10, first_day, current_date));
  if j ->> 'reason' is distinct from 'invalid_dates' then raise exception 'dates: %', j; end if;
  j := cm_test.call(format($q$select public.center_save_period(%L, null, 'month', 'Test month', %L, %L, %L, 80000, 2)$q$,
                           off_id, first_day, first_day + 27, current_date));
  if j ->> 'outcome' is distinct from 'saved' then raise exception 'period: %', j; end if;
  period := j ->> 'period_id';
  perform set_config('cm.period', period, true);
  if cm_test.count_of(format('select count(*) from public.period_sessions where period_id = %L', period)) <> 8 then
    raise exception 'expected 8 generated sessions';
  end if;
  reset role;
end;
$$;

-- A student holds a seat; the quota cannot go below it; sessions move.
do $$
declare
  j jsonb;
  s record;
begin
  insert into public.registration_policies (center_id, academic_year_id, enabled, opens_on, closes_on)
  select 'cm-a', y.id, true, current_date - 1, current_date + 30 from public.academic_years y
   where current_date between y.starts_on and y.ends_on limit 1;
  set local role authenticated;
  perform cm_test.as_user('student');
  j := cm_test.call($q$select public.submit_registration('cm-a', '{"student_name":"T S","grade_id":"secondary-3","area_id":"shoubra","guardian_name":"G","guardian_phone":"01012345678"}'::jsonb, 'v1', gen_random_uuid()::text)$q$);
  perform cm_test.as_user('staff_a');
  perform cm_test.call(format('select public.decide_registration(%L, true, 1)', j ->> 'registration_id'));
  perform cm_test.as_user('student');
  j := cm_test.call(format('select public.request_booking(%L, %L)', current_setting('cm.period'), 'cm-key-0001'));
  if j ->> 'outcome' is distinct from 'requested' then raise exception 'request: %', j; end if;

  perform cm_test.as_user('staff_a');
  j := cm_test.call(format($q$select public.center_save_period(%L, %L, 'month', 'Test month', %L, %L, %L, 80000, 0)$q$,
     current_setting('cm.off'), current_setting('cm.period'), current_date + 14, current_date + 41, current_date));
  if j ->> 'reason' is distinct from 'quota_below_used' then raise exception 'quota: %', j; end if;
  j := cm_test.call(format($q$select public.center_save_period(%L, %L, 'month', 'Test month', %L, %L, %L, 80000, 5)$q$,
     current_setting('cm.off'), current_setting('cm.period'), current_date + 14, current_date + 41, current_date));
  if j ->> 'outcome' is distinct from 'saved' then raise exception 'quota up: %', j; end if;

  select session_date, start_time into s from public.period_sessions
   where period_id = current_setting('cm.period') order by session_date limit 1;
  j := cm_test.call(format('select public.center_reschedule_session(%L, %L, %L, %L, %L, %L, %L)',
     current_setting('cm.period'), s.session_date, s.start_time, s.session_date + 1, '18:00', '20:00', ''));
  if j ->> 'reason' is distinct from 'reason_required' then raise exception 'reason: %', j; end if;
  j := cm_test.call(format('select public.center_reschedule_session(%L, %L, %L, %L, %L, %L, %L)',
     current_setting('cm.period'), s.session_date, s.start_time, s.session_date + 1, '18:00', '20:00', 'Teacher travel'));
  if j ->> 'outcome' is distinct from 'moved' then raise exception 'move: %', j; end if;
  perform cm_test.as_user('owner_b');
  j := cm_test.call(format('select public.center_reschedule_session(%L, %L, %L, null, null, null, %L)',
     current_setting('cm.period'), s.session_date + 1, '18:00', 'x'));
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'B moved A: %', j; end if;

  -- The booked student sees the change; another student does not.
  perform cm_test.as_user('student');
  if cm_test.count_of('select count(*) from public.session_changes') <> 1 then raise exception 'student misses the change'; end if;
  perform cm_test.as_user('other');
  if cm_test.count_of('select count(*) from public.session_changes') <> 0 then raise exception 'another student sees it'; end if;
  -- Members of the period's center see it (owner and staff); another center does not.
  perform cm_test.as_user('owner_a');
  if cm_test.count_of('select count(*) from public.session_changes') <> 1 then raise exception 'owner misses the change'; end if;
  perform cm_test.as_user('staff_a');
  if cm_test.count_of('select count(*) from public.session_changes') <> 1 then raise exception 'staff misses the change'; end if;
  perform cm_test.as_user('owner_b');
  if cm_test.count_of('select count(*) from public.session_changes') <> 0 then raise exception 'another center sees it'; end if;

  -- Branches and the policy are owner-only; archiving under listed classes is refused.
  perform cm_test.as_user('staff_a');
  j := cm_test.call($q$select public.center_save_branch('cm-a', null, 'Staff branch', 'shoubra', null, null, 'draft')$q$);
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'staff saved a branch: %', j; end if;
  perform cm_test.as_user('owner_b');
  j := cm_test.call($q$select public.center_save_branch('cm-a', 'cm-a-1', 'Hijacked', 'shoubra', null, null, 'published')$q$);
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'B saved A branch: %', j; end if;
  perform cm_test.as_user('owner_a');
  j := cm_test.call($q$select public.center_save_branch('cm-a', 'cm-a-1', 'A one', 'shoubra', null, null, 'unlisted')$q$);
  if j ->> 'reason' is distinct from 'branch_has_classes' then raise exception 'archive: %', j; end if;
  j := cm_test.call($q$select public.center_save_branch('cm-a', null, 'A two', 'ain-shams', 'Street 1', 'Daily 9-9', 'published')$q$);
  if j ->> 'outcome' is distinct from 'saved' then raise exception 'new branch: %', j; end if;
  perform cm_test.as_user('staff_a');
  j := cm_test.call($q$select public.center_set_registration_policy('cm-a', (select id from public.academic_years limit 1), true, current_date, current_date + 10, null, 3, 48, 24)$q$);
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'staff set policy: %', j; end if;
  perform cm_test.as_user('owner_a');
  j := cm_test.call($q$select public.center_set_registration_policy('cm-a', (select id from public.academic_years limit 1), true, current_date, current_date + 10, null, 3, 48, 24)$q$);
  if j ->> 'outcome' is distinct from 'saved' then raise exception 'owner policy: %', j; end if;

  -- Audit: A's owner reads A's entries; A's staff and B's owner read none.
  if cm_test.count_of($q$select count(*) from public.audit_log where center_id = 'cm-a'$q$) < 6 then
    raise exception 'owner cannot read the audit log';
  end if;
  perform cm_test.as_user('staff_a');
  if cm_test.count_of('select count(*) from public.audit_log') <> 0 then raise exception 'staff reads the audit log'; end if;
  perform cm_test.as_user('owner_b');
  if cm_test.count_of($q$select count(*) from public.audit_log where center_id = 'cm-a'$q$) <> 0 then
    raise exception 'B reads A audit';
  end if;

  -- Still no direct writes.
  if cm_test.state_of($q$update public.offerings set status = 'unlisted' where id = 'x'$q$) <> '42501' then
    raise exception 'direct write allowed';
  end if;
  if cm_test.state_of($q$select public.audit('cm-a', 'x', 'y', null, '{}')$q$) <> '42501' then
    raise exception 'audit callable by clients';
  end if;
  reset role;
  raise notice 'center management tests passed';
end;
$$;

rollback;
