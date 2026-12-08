-- Tests for 20261128000015_teacher_dashboard.sql. Everything is rolled back;
-- ids start with "td-". Look for the notice "teacher dashboard tests passed".

begin;

create schema td_test;
grant usage on schema td_test to authenticated;
create function td_test.call(stmt text) returns jsonb language plpgsql as $$
declare j jsonb; begin execute stmt into j; return j; end; $$;
create function td_test.state_of(stmt text) returns text language plpgsql as $$
begin execute stmt; return '00000'; exception when others then return sqlstate; end; $$;
create function td_test.count_of(stmt text) returns bigint language plpgsql as $$
declare n bigint; begin execute stmt into n; return n; end; $$;
create function td_test.as_user(who text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('td.' || who), 'role', 'authenticated')::text, true);
end; $$;
grant execute on all functions in schema td_test to authenticated;

do $$
declare
  ids uuid[] := array[gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid(),
                      gen_random_uuid(), gen_random_uuid()];
  names text[] := array['teacher1', 'teacher2', 'owner_a', 'owner_b', 's1', 's2'];
  born text := (current_date - interval '16 years')::date::text;
  first_names text[] := array['Tamer', 'Hoda', 'Owner', 'Owner', 'Salma', 'Karim'];
  i integer;
  d date;
begin
  for i in 1..6 loop
    insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
    values (ids[i], '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            'td-' || names[i] || '@example.test', now(),
            jsonb_build_object('first_name', first_names[i], 'second_name', 'Middle', 'last_name', 'Family',
              'date_of_birth', born, 'area_id', 'shoubra', 'system_id', 'thanaweya-amma',
              'grade_id', 'secondary-3', 'track_id', 'ta-science'));
    perform set_config('td.' || names[i], ids[i]::text, true);
  end loop;
  insert into public.centers (id, name, status, is_demo) values
    ('td-a', 'TD A', 'published', true), ('td-b', 'TD B', 'published', true);
  insert into public.branches (id, center_id, name, area_id, status, verified_on, is_demo) values
    ('td-a-1', 'td-a', 'A one', 'shoubra', 'published', current_date, true),
    ('td-b-1', 'td-b', 'B one', 'ain-shams', 'published', current_date, true);
  insert into public.teachers (id, name, main_subject_id, status, is_demo) values
    ('td-t1', 'TD One', 'physics', 'published', true), ('td-t2', 'TD Two', 'math', 'published', true);
  insert into public.teacher_center_affiliations (teacher_id, center_id, status) values
    ('td-t1', 'td-a', 'active'), ('td-t2', 'td-b', 'active');
  insert into public.offerings (id, teacher_id, branch_id, subject_id, group_label, status, verified_on, is_demo) values
    ('td-o1', 'td-t1', 'td-a-1', 'physics', 'G1', 'published', current_date, true),
    ('td-o2', 'td-t2', 'td-b-1', 'math', null, 'published', current_date, true);
  insert into public.offering_grades values ('td-o1', 'secondary-3'), ('td-o2', 'secondary-3');
  insert into public.schedule_slots (offering_id, day, start_time, end_time) values
    ('td-o1', 'sunday', '18:00', '20:00'), ('td-o2', 'monday', '18:00', '20:00');
  insert into public.group_booking_settings (offering_id, bookings_enabled, requires_registration, is_demo)
  values ('td-o1', true, false, true), ('td-o2', true, false, true);
  insert into public.booking_periods (id, offering_id, kind, label, starts_on, ends_on, opens_on,
                                      price_piasters, quota, quota_confirmed_on, is_demo) values
    ('td-p1', 'td-o1', 'month', 'TD month', current_date + 7, current_date + 34, current_date - 1, 80000, 5, current_date, true),
    ('td-p2', 'td-o2', 'month', 'TD B month', current_date + 7, current_date + 34, current_date - 1, 80000, 5, current_date, true);
  for d in select generate_series(current_date + 7, current_date + 34, interval '7 days')::date loop
    insert into public.period_sessions (period_id, session_date, start_time, end_time) values
      ('td-p1', d, '18:00', '20:00'), ('td-p2', d, '18:00', '20:00');
  end loop;
  insert into public.role_grants (account_id, role, teacher_id) values
    (ids[1], 'teacher', 'td-t1'), (ids[2], 'teacher', 'td-t2');
  insert into public.role_grants (account_id, role, center_id) values
    (ids[3], 'center_owner', 'td-a'), (ids[4], 'center_owner', 'td-b');
  insert into storage.objects (bucket_id, name) values
    ('teacher-photos', 'td-t1/me.png'), ('teacher-photos', 'td-t2/me.png');
end;
$$;

do $$
declare
  j jsonb;
  b1 text;
  b2 text;
  fn text;
  p jsonb;
begin
  set local role authenticated;

  -- Students book; the center confirms s1; s2 stays pending (a hold).
  perform td_test.as_user('s1');
  j := td_test.call($q$select public.request_booking('td-p1', 'td-key-0001')$q$);
  if j ->> 'outcome' is distinct from 'requested' then raise exception 's1 request: %', j; end if;
  b1 := j ->> 'booking_id';
  perform set_config('td.b1', b1, true);
  perform td_test.as_user('s2');
  j := td_test.call($q$select public.request_booking('td-p1', 'td-key-0002')$q$);
  b2 := j ->> 'booking_id';
  perform td_test.as_user('owner_a');
  j := td_test.call(format('select public.decide_booking(%L, true)', b1));
  if j ->> 'status' is distinct from 'confirmed' then raise exception 'confirm: %', j; end if;

  -- Only the teacher's own account (another teacher, a center owner and a
  -- student get "not_found" from every function).
  foreach fn in array array[
    $q$select public.teacher_classes('td-t1')$q$,
    $q$select public.teacher_schedule('td-t1', current_date, current_date + 40)$q$,
    $q$select public.teacher_roster('td-t1')$q$,
    $q$select public.teacher_affiliations('td-t1')$q$,
    $q$select public.teacher_report('td-t1', current_date - 30, current_date)$q$,
    $q$select public.teacher_overview('td-t1')$q$,
    $q$select public.teacher_notifications('td-t1')$q$,
    $q$select public.teacher_save_profile('td-t1', 'x', null)$q$] loop
    foreach p in array array['"teacher2"'::jsonb, '"owner_a"'::jsonb, '"s1"'::jsonb] loop
      perform td_test.as_user(p #>> '{}');
      j := td_test.call(fn);
      if j ->> 'reason' is distinct from 'not_found' then raise exception '% as %: %', fn, p, j; end if;
    end loop;
  end loop;

  -- Classes: counts come from the bookings; prices and quota are shown.
  perform td_test.as_user('teacher1');
  j := td_test.call($q$select public.teacher_classes('td-t1')$q$);
  if jsonb_array_length(j -> 'classes') <> 1 then raise exception 'classes: %', j; end if;
  p := j -> 'classes' -> 0 -> 'periods' -> 0;
  if (p ->> 'confirmed')::int <> 1 or (p ->> 'held')::int <> 1 or (p ->> 'quota')::int <> 5
     or (p ->> 'seats_left')::int <> 3 or (p ->> 'lectures')::int <> 4
     or j -> 'classes' -> 0 ->> 'center_name' <> 'TD A' or j -> 'classes' -> 0 -> 'grades' ->> 0 <> 'Secondary 3' then
    raise exception 'class row: %', j;
  end if;

  -- Roster: the confirmed student only, with the minimum fields.
  j := td_test.call($q$select public.teacher_roster('td-t1')$q$);
  if jsonb_array_length(j -> 'students') <> 1
     or j -> 'students' -> 0 ->> 'student_name' <> 'Salma Family'
     or j -> 'students' -> 0 ->> 'grade' <> 'Secondary 3' then
    raise exception 'roster: %', j;
  end if;
  if (select array_agg(k order by k) from jsonb_object_keys(j -> 'students' -> 0) k)
     <> array['center_name', 'class_title', 'confirmed_at', 'grade', 'offering_id', 'period_id',
              'period_label', 'status', 'student_name'] then
    raise exception 'roster fields: %', j -> 'students' -> 0;
  end if;
  j := td_test.call($q$select public.teacher_roster('td-t1', 'td-o2')$q$);
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'roster of another class: %', j; end if;

  -- No table access beyond the teacher's own classes; no decisions.
  if td_test.count_of('select count(*) from public.bookings') <> 0
     or td_test.count_of('select count(*) from public.registrations') <> 0
     or td_test.count_of('select count(*) from public.session_changes') <> 0
     or td_test.count_of($q$select count(*) from public.student_profiles where id <> auth.uid()$q$) <> 0 then
    raise exception 'teacher reads private tables';
  end if;
  j := td_test.call(format('select public.decide_booking(%L, true)', b2));
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'teacher decided a booking: %', j; end if;
  j := td_test.call(format('select public.cancel_booking_by_center(%L, %L)', b1, 'x'));
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'teacher canceled a booking: %', j; end if;
  j := td_test.call($q$select public.center_save_period('td-o1', 'td-p1', 'month', 'TD month', current_date + 7, current_date + 34, current_date - 1, 1, 50)$q$);
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'teacher changed the quota: %', j; end if;
  j := td_test.call($q$select public.center_set_booking_settings('td-o1', false, false)$q$);
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'teacher changed settings: %', j; end if;
  if td_test.state_of($q$update public.offerings set price_piasters = 1 where id = 'td-o1'$q$) <> '42501'
     or td_test.state_of($q$update public.booking_periods set quota = 50 where id = 'td-p1'$q$) <> '42501' then
    raise exception 'teacher wrote a class directly';
  end if;
  if td_test.state_of(format($q$insert into public.role_grants (account_id, role) values (%L, 'thanawia_admin')$q$,
                             current_setting('td.teacher1'))) <> '42501'
     or td_test.state_of(format($q$insert into public.role_grants (account_id, role, teacher_id) values (%L, 'teacher', 'td-t2')$q$,
                             current_setting('td.teacher1'))) <> '42501' then
    raise exception 'teacher granted a role';
  end if;
  if td_test.state_of($q$insert into public.teacher_events (teacher_id, kind) values ('td-t1', 'class_times')$q$) <> '42501' then
    raise exception 'teacher wrote an event';
  end if;

  -- The confirmation reached the teacher's feed; teacher 2 reads none of it.
  if td_test.count_of($q$select count(*) from public.teacher_events where kind = 'enrollment_confirmed'$q$) <> 1 then
    raise exception 'enrollment event';
  end if;
  perform td_test.as_user('teacher2');
  if td_test.count_of($q$select count(*) from public.teacher_events where teacher_id = 'td-t1'$q$) <> 0 then
    raise exception 'teacher 2 reads teacher 1 events';
  end if;
  reset role;
end;
$$;

-- Lecture changes, affiliation, cancellation, profile and revocation.
do $$
declare
  j jsonb;
  l jsonb;
begin
  set local role authenticated;
  perform td_test.as_user('owner_a');
  j := td_test.call($q$select public.center_reschedule_session('td-p1', current_date + 14, '18:00', current_date + 15, '17:00', '19:00', 'Teacher travel')$q$);
  if j ->> 'outcome' is distinct from 'moved' then raise exception 'move: %', j; end if;
  j := td_test.call($q$select public.center_reschedule_session('td-p1', current_date + 21, '18:00', null, null, null, 'Holiday')$q$);
  if j ->> 'outcome' is distinct from 'canceled' then raise exception 'cancel lecture: %', j; end if;

  perform td_test.as_user('teacher1');
  j := td_test.call($q$select public.teacher_schedule('td-t1', current_date, current_date + 40)$q$);
  if jsonb_array_length(j -> 'lectures') <> 4 then raise exception 'schedule count: %', j; end if;
  select x into l from jsonb_array_elements(j -> 'lectures') x where x ->> 'state' = 'moved';
  if l ->> 'date' <> (current_date + 15)::text or l ->> 'start' <> '17:00' or l ->> 'reason' <> 'Teacher travel'
     or l ->> 'old_date' <> (current_date + 14)::text then
    raise exception 'moved lecture: %', l;
  end if;
  select x into l from jsonb_array_elements(j -> 'lectures') x where x ->> 'state' = 'canceled';
  if l ->> 'date' <> (current_date + 21)::text or l ->> 'reason' <> 'Holiday' then
    raise exception 'canceled lecture: %', l;
  end if;
  j := td_test.call($q$select public.teacher_schedule('td-t1', current_date, current_date + 100)$q$);
  if j ->> 'reason' is distinct from 'invalid_range' then raise exception 'range: %', j; end if;
  if td_test.count_of($q$select count(*) from public.teacher_events where kind in ('lecture_moved', 'lecture_canceled')$q$) <> 2 then
    raise exception 'lecture events';
  end if;

  -- Affiliation: center A asks teacher 2; teacher 1 cannot answer for them.
  perform td_test.as_user('owner_a');
  j := td_test.call($q$select public.center_request_teacher('td-a', 'td-t2')$q$);
  if j ->> 'outcome' is distinct from 'requested' then raise exception 'request: %', j; end if;
  perform td_test.as_user('teacher1');
  j := td_test.call($q$select public.decide_teacher_assignment('td-t2', 'td-a', true)$q$);
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'cross-teacher accept: %', j; end if;
  perform td_test.as_user('teacher2');
  j := td_test.call($q$select public.teacher_affiliations('td-t2')$q$);
  if j -> 'centers' -> 0 ->> 'status' <> 'pending' or j -> 'centers' -> 0 ->> 'center_name' <> 'TD A' then
    raise exception 'pending listed first: %', j;
  end if;
  if td_test.count_of($q$select count(*) from public.teacher_events where kind = 'affiliation_requested'$q$) <> 1 then
    raise exception 'request event';
  end if;
  j := td_test.call($q$select public.decide_teacher_assignment('td-t2', 'td-a', true)$q$);
  if j ->> 'outcome' is distinct from 'active' then raise exception 'accept: %', j; end if;
  j := td_test.call($q$select public.decide_teacher_assignment('td-t2', 'td-a', false)$q$);
  if j ->> 'reason' is distinct from 'not_pending' then raise exception 'decided twice: %', j; end if;
  j := td_test.call($q$select public.teacher_overview('td-t2')$q$);
  if (j ->> 'centers_active')::int <> 2 or (j ->> 'invitations_pending')::int <> 0 then
    raise exception 'overview centers: %', j;
  end if;

  -- The student cancels: the roster empties and the seat comes back.
  perform td_test.as_user('s1');
  j := td_test.call(format('select public.cancel_booking(%L)', current_setting('td.b1')));
  if j ->> 'outcome' is distinct from 'canceled' then raise exception 'student cancel: %', j; end if;
  perform td_test.as_user('teacher1');
  j := td_test.call($q$select public.teacher_roster('td-t1')$q$);
  if jsonb_array_length(j -> 'students') <> 0 then raise exception 'canceled still in roster: %', j; end if;
  j := td_test.call($q$select public.teacher_classes('td-t1')$q$);
  if (j -> 'classes' -> 0 -> 'periods' -> 0 ->> 'seats_left')::int <> 4 then
    raise exception 'seats after cancel: %', j;
  end if;
  j := td_test.call($q$select public.teacher_report('td-t1', current_date - 7, current_date)$q$);
  if (j ->> 'canceled_after_confirming')::int <> 1 or (j -> 'active' ->> 'enrollments')::int <> 0 then
    raise exception 'report after cancel: %', j;
  end if;
  j := td_test.call($q$select public.teacher_notifications('td-t1')$q$);
  if j -> 'events' -> 0 ->> 'kind' <> 'enrollment_canceled' or j -> 'events' -> 0 -> 'details' ->> 'by' <> 'student' then
    raise exception 'latest event: %', j -> 'events' -> 0;
  end if;

  -- Profile: own folder, existing file, bounded text; nothing else changes.
  j := td_test.call($q$select public.teacher_save_profile('td-t1', 'About me', 'td-t2/me.png')$q$);
  if j ->> 'reason' is distinct from 'invalid_photo' then raise exception 'other folder: %', j; end if;
  j := td_test.call($q$select public.teacher_save_profile('td-t1', 'About me', 'td-t1/missing.png')$q$);
  if j ->> 'reason' is distinct from 'invalid_photo' then raise exception 'missing photo: %', j; end if;
  j := td_test.call(format('select public.teacher_save_profile(%L, %L, null)', 'td-t1', repeat('x', 1201)));
  if j ->> 'reason' is distinct from 'invalid_description' then raise exception 'long text: %', j; end if;
  j := td_test.call($q$select public.teacher_save_profile('td-t1', '  About me  ', 'td-t1/me.png')$q$);
  if j ->> 'outcome' is distinct from 'saved' then raise exception 'profile: %', j; end if;
  if td_test.call($q$select jsonb_build_object('about', t.about) from public.teachers t where t.id = 'td-t1'$q$) ->> 'about' <> 'About me' then
    raise exception 'about not saved';
  end if;
  if td_test.state_of($q$update public.teachers set status = 'draft', name = 'X' where id = 'td-t1'$q$) <> '42501' then
    raise exception 'teacher wrote their record directly';
  end if;
  reset role;

  -- A revoked grant ends access at once.
  update public.role_grants set status = 'revoked', revoked_at = now()
   where account_id = current_setting('td.teacher1')::uuid and role = 'teacher';
  set local role authenticated;
  perform td_test.as_user('teacher1');
  j := td_test.call($q$select public.teacher_classes('td-t1')$q$);
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'revoked teacher: %', j; end if;
  if td_test.count_of('select count(*) from public.teacher_events') <> 0 then
    raise exception 'revoked teacher reads events';
  end if;
  reset role;
  raise notice 'teacher dashboard tests passed';
end;
$$;

rollback;
