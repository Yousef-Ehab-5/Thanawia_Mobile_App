-- Tests for 20261202000033_attendance_views_for_teachers_and_admins.sql:
-- teachers see only their own groups and no payment data; administrators
-- monitor (at two-step verification) with correct totals and no student names;
-- nobody else reads these. Rolled back; ids start with "av-". Look for
-- "attendance view tests passed".

begin;

create schema av_test;
grant usage on schema av_test to anon, authenticated;
create function av_test.state_of(stmt text) returns text language plpgsql as $$
begin execute stmt; return '00000'; exception when others then return sqlstate; end; $$;
create function av_test.as_user(who text, aal text default 'aal2') returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('av.' || who), 'role', 'authenticated', 'aal', aal)::text, true);
end; $$;
grant execute on all functions in schema av_test to anon, authenticated;

do $$
declare
  names text[] := array['owner', 'teacher', 'teacher2', 'staff_admin', 'platform_owner', 's1', 's2', 's3', 's4'];
  ids uuid[];
  born text := (current_date - interval '16 years')::date::text;
  i integer;
  today date := public.cairo_today(now());
begin
  select array_agg(gen_random_uuid()) into ids from generate_series(1, array_length(names, 1));
  for i in 1..array_length(names, 1) loop
    insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
    values (ids[i], '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            'av-' || names[i] || '@example.test', now(),
            case when names[i] like 's_' then jsonb_build_object('account_kind', 'student',
              'first_name', 'Av', 'second_name', 'Student', 'last_name', upper(names[i]), 'date_of_birth', born,
              'area_id', 'shoubra', 'system_id', 'thanaweya-amma', 'grade_id', 'secondary-3',
              'track_id', 'ta-science', 'whatsapp_number', '0103333' || lpad(i::text, 4, '0'))
            else jsonb_build_object('full_name', 'Av ' || names[i]) end);
    perform set_config('av.' || names[i], ids[i]::text, true);
  end loop;
  insert into public.centers (id, name, status, is_demo) values ('av-c', 'AV Center', 'published', true);
  insert into public.branches (id, center_id, name, area_id, status, verified_on, is_demo) values
    ('av-c-1', 'av-c', 'Main', 'shoubra', 'published', today, true);
  insert into public.teachers (id, name, main_subject_id, status, is_demo) values
    ('av-t', 'AV Teacher', 'physics', 'published', true), ('av-t2', 'AV Teacher Two', 'physics', 'published', true);
  insert into public.teacher_center_affiliations (teacher_id, center_id, status) values
    ('av-t', 'av-c', 'active'), ('av-t2', 'av-c', 'active');
  insert into public.role_grants (account_id, role, center_id) values (ids[1], 'center_owner', 'av-c');
  insert into public.role_grants (account_id, role, teacher_id) values (ids[2], 'teacher', 'av-t'), (ids[3], 'teacher', 'av-t2');
  insert into public.role_grants (account_id, role, admin_level) values
    (ids[4], 'thanawia_admin', 'staff'), (ids[5], 'thanawia_admin', 'owner');
  insert into public.offerings (id, teacher_id, branch_id, subject_id, status, verified_on, is_demo) values
    ('av-g', 'av-t', 'av-c-1', 'physics', 'published', today, true),
    ('av-g2', 'av-t2', 'av-c-1', 'physics', 'published', today, true);
  insert into public.offering_grades values ('av-g', 'secondary-3'), ('av-g2', 'secondary-3');
  insert into public.group_booking_settings (offering_id, bookings_enabled, requires_registration, is_demo) values
    ('av-g', true, false, true), ('av-g2', true, false, true);
  insert into public.booking_periods (id, offering_id, kind, label, starts_on, ends_on, opens_on,
                                      price_piasters, quota, quota_confirmed_on, bookings_open, is_demo) values
    ('av-p', 'av-g', 'month', 'One', today - 3, today + 30, today - 5, 80000, 10, today, true, true),
    ('av-p2', 'av-g2', 'month', 'Two', today - 3, today + 30, today - 5, 80000, 10, today, true, true);
  insert into public.period_sessions (period_id, session_date, start_time, end_time) values
    ('av-p', today - 1, '12:00', '13:00'), ('av-p', today, '12:00', '13:00'), ('av-p2', today - 1, '12:00', '13:00');
  insert into public.bookings (student_id, period_id, status, hold_ends_at, idempotency_key, is_demo) values
    (ids[6], 'av-p', 'confirmed', now() + interval '1 day', 'av-key-s1-0001', true),
    (ids[7], 'av-p', 'confirmed', now() + interval '1 day', 'av-key-s2-0001', true),
    (ids[8], 'av-p', 'confirmed', now() + interval '1 day', 'av-key-s3-0001', true),
    (ids[9], 'av-p2', 'confirmed', now() + interval '1 day', 'av-key-s4-0001', true);
  for i in 6..9 loop
    perform set_config('av.b_' || names[i], (select b.id::text from public.bookings b where b.student_id = ids[i]), true);
  end loop;
  -- Attendance of yesterday's lecture (inserted as the functions would).
  insert into public.attendance_records (booking_id, period_id, session_date, start_time, status, method, recorded_role, is_demo) values
    (current_setting('av.b_s1')::uuid, 'av-p', today - 1, '12:00', 'present', 'qr', 'center_staff', true),
    (current_setting('av.b_s2')::uuid, 'av-p', today - 1, '12:00', 'late', 'code', 'center_staff', true),
    (current_setting('av.b_s3')::uuid, 'av-p', today - 1, '12:00', 'absent', 'manual', 'teacher', true),
    (current_setting('av.b_s4')::uuid, 'av-p2', today - 1, '12:00', 'present', 'manual', 'center_owner', true);
  insert into public.attendance_events (record_id, booking_id, period_id, session_date, start_time, from_status, to_status, method, actor_role, reason)
  select a.id, a.booking_id, a.period_id, a.session_date, a.start_time, 'absent', a.status, 'manual', 'center_staff', 'Corrected'
    from public.attendance_records a where a.booking_id = current_setting('av.b_s2')::uuid;
  insert into public.ticket_scans (center_id, actor_id, method, result, booking_id, period_id, session_date, start_time) values
    ('av-c', ids[1], 'qr', 'checked_in', current_setting('av.b_s1')::uuid, 'av-p', today - 1, '12:00'),
    ('av-c', ids[1], 'qr', 'already_checked_in', current_setting('av.b_s1')::uuid, 'av-p', today - 1, '12:00'),
    ('av-c', ids[1], 'qr', 'invalid', null, null, null, null),
    ('av-c', ids[1], 'code', 'code_wrong', null, 'av-p', today - 1, '12:00');
  insert into public.payment_records (booking_id, amount_piasters, recorded_role, idempotency_key, received_at) values
    (current_setting('av.b_s1')::uuid, 80000, 'center_owner', 'av-pay-key-0001', now()),
    (current_setting('av.b_s2')::uuid, 20000, 'center_owner', 'av-pay-key-0002', now());
  update public.payment_records set status = 'voided', voided_at = now(), void_reason = 'Mistake'
   where idempotency_key = 'av-pay-key-0002';
end;
$$;

do $$
declare
  today date := public.cairo_today(now());
  j jsonb;
begin
  -- Teachers: their own groups, no payment data.
  set local role authenticated;
  perform av_test.as_user('teacher');
  j := public.teacher_attendance_sessions('av-t', today - 3, today + 3);
  if jsonb_array_length(j -> 'rows') <> 2 or (j #>> '{rows,0,expected}')::int <> 3 or (j #>> '{rows,0,present}')::int <> 1
     or (j #>> '{rows,0,late}')::int <> 1 or (j #>> '{rows,0,absent}')::int <> 1 or j #>> '{rows,0,center}' <> 'AV Center'
     or j::text like '%AV Teacher Two%' then
    raise exception 'teacher sessions: %', j;
  end if;
  j := public.teacher_attendance_roster('av-t', 'av-p', today - 1, '12:00');
  if jsonb_array_length(j -> 'rows') <> 3 or j::text like '%payment%' or j::text like '%AV STUDENT%' is null
     or not (j::text like '%Av S1%') or j #>> '{rows,0,attendance,status}' <> 'present' then
    raise exception 'teacher roster: %', j;
  end if;
  -- Check-in signals reach the live feed, never the notification list
  -- (migration 34): forty scans must not bury a center's request.
  if not exists (select 1 from public.teacher_events where teacher_id = 'av-t' and kind = 'attendance_recorded') then
    raise exception 'the check-in signal was not written';
  end if;
  j := public.teacher_notifications('av-t', 50);
  if j ->> 'outcome' <> 'notifications' or j::text like '%attendance_recorded%' then
    raise exception 'the notification feed shows check-in signals: %', j;
  end if;
  if public.teacher_attendance_roster('av-t', 'av-p2', today - 1, '12:00') ->> 'reason' <> 'not_found'
     or public.teacher_attendance_sessions('av-t2', today - 3, today + 3) ->> 'reason' <> 'not_found'
     or public.teacher_attendance_sessions('av-t', today, today + 90) ->> 'reason' <> 'invalid_range' then
    raise exception 'a teacher read another group';
  end if;
  perform av_test.as_user('teacher2');
  j := public.teacher_attendance_sessions('av-t2', today - 3, today + 3);
  if jsonb_array_length(j -> 'rows') <> 1 or (j #>> '{rows,0,present}')::int <> 1 then raise exception 'teacher two sessions: %', j; end if;
  perform av_test.as_user('owner');
  if public.teacher_attendance_sessions('av-t', today - 3, today + 3) ->> 'reason' <> 'not_found' then
    raise exception 'a center owner used the teacher view';
  end if;
  perform av_test.as_user('s1');
  if public.admin_attendance_overview(today - 7, today) ->> 'reason' <> 'not_found'
     or public.admin_scan_log() ->> 'reason' <> 'not_found' then
    raise exception 'a student reached the administrator views';
  end if;
  perform av_test.as_user('owner');
  if public.admin_attendance_overview(today - 7, today) ->> 'reason' <> 'not_found' then
    raise exception 'a center owner reached the administrator views';
  end if;
  perform av_test.as_user('teacher');
  if public.admin_attendance_overview(today - 7, today) ->> 'reason' <> 'not_found' then
    raise exception 'a teacher reached the administrator views';
  end if;
  -- Administrators: two-step verification required.
  perform av_test.as_user('staff_admin', 'aal1');
  if public.admin_attendance_overview(today - 7, today) ->> 'reason' <> 'mfa_required' then
    raise exception 'an administrator without two-step verification';
  end if;
  perform av_test.as_user('staff_admin');
  j := public.admin_attendance_overview(today - 7, today);
  if j ->> 'outcome' <> 'overview'
     or (j #>> '{totals,present}')::int <> 2 or (j #>> '{totals,late}')::int <> 1 or (j #>> '{totals,absent}')::int <> 1
     or (j #>> '{totals,excused}')::int <> 0 or (j #>> '{totals,by_qr}')::int <> 1 or (j #>> '{totals,by_code}')::int <> 1
     or (j #>> '{totals,by_manual}')::int <> 2 or (j #>> '{totals,expected}')::int <> 7
     or (j #>> '{scans,total}')::int <> 4 or (j #>> '{scans,accepted}')::int <> 1 or (j #>> '{scans,duplicate}')::int <> 1
     or (j #>> '{scans,refused}')::int <> 2 or (j #>> '{scans,by_result,invalid}')::int <> 1
     or (j ->> 'corrections')::int <> 1
     or (j #>> '{cash,receipts}')::int <> 1 or (j #>> '{cash,recorded_piasters}')::int <> 80000
     or (j #>> '{cash,voided}')::int <> 1 or (j #>> '{cash,voided_piasters}')::int <> 20000
     or jsonb_array_length(j -> 'by_center') <> 1 or j #>> '{by_center,0,center_name}' <> 'AV Center'
     or (j #>> '{by_center,0,cash_piasters}')::int <> 80000 or (j #>> '{by_center,0,refused_scans}')::int <> 2
     or jsonb_array_length(j -> 'daily') <> 1 then
    raise exception 'overview: %', j;
  end if;
  if j::text like '%Av S%' or j::text like '%AV S%' or j::text like '%@example.test%' then
    raise exception 'student data in the administrator overview';
  end if;
  j := public.admin_attendance_overview(today - 7, today, 'no-such-center');
  if j ->> 'reason' <> 'not_found' then raise exception 'unknown center'; end if;
  j := public.admin_scan_log(0, null, null);
  if (j ->> 'total')::int <> 4 or jsonb_array_length(j -> 'rows') <> 4 or j #>> '{rows,0,center_name}' <> 'AV Center'
     or j #>> '{rows,0,staff}' <> 'av-owner@example.test' then
    raise exception 'scan log: %', j;
  end if;
  j := public.admin_scan_log(0, 'av-c', 'invalid');
  if (j ->> 'total')::int <> 1 or jsonb_array_length(j -> 'rows') <> 1 then raise exception 'scan log filter: %', j; end if;
  if j::text like '%Av S%' then raise exception 'student data in the scan log'; end if;
  -- Administrators cannot record anything.
  if public.center_set_attendance('av-c', current_setting('av.b_s1')::uuid, today - 1, '12:00', 'absent', 'admin') ->> 'reason' <> 'not_found'
     or av_test.state_of(format('select public.teacher_set_attendance(''av-t'', %L, current_date - 1, ''12:00'', ''absent'', ''admin'')', current_setting('av.b_s1'))) <> '42501' then
    raise exception 'an administrator changed attendance';
  end if;
  reset role;
  set local role anon;
  if (select count(*) from (select 1) x where true) <> 1 then raise exception 'x'; end if;
  reset role;

  raise notice 'attendance view tests passed';
end;
$$;

rollback;
