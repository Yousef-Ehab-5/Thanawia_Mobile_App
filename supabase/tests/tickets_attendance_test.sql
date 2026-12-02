-- Tests for 20261202000031_tickets_and_attendance.sql: dynamic tickets, scans,
-- the typed code, duplicates, expiry, windows, roles, manual recording and
-- correction, history, signals, RLS, and the agreement status label.
-- Rolled back; ids start with "tk-". Look for "ticket and attendance tests
-- passed".

begin;

create schema tk_test;
grant usage on schema tk_test to anon, authenticated;
create function tk_test.state_of(stmt text) returns text language plpgsql as $$
begin execute stmt; return '00000'; exception when others then return sqlstate; end; $$;
create function tk_test.call(stmt text) returns jsonb language plpgsql as $$
declare j jsonb; begin execute stmt into j; return j; end; $$;
create function tk_test.count_of(stmt text) returns bigint language plpgsql as $$
declare n bigint; begin execute stmt into n; return n; end; $$;
create function tk_test.as_user(who text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('tk.' || who), 'role', 'authenticated', 'aal', 'aal2')::text, true);
end; $$;
-- The server clock at hh:mm Cairo time today.
create function tk_test.at_cairo(hhmm text) returns void language plpgsql as $$
begin
  perform set_config('thanawia.clock_offset',
    extract(epoch from (public.cairo_instant(public.cairo_today(now()), hhmm::time) - now()))::text || ' seconds', true);
end; $$;
-- The QR text a student's app would show (clients cannot call ticket_token; this
-- helper stands in for "the student's phone" inside the test).
create function tk_test.token(b uuid, d date, s time) returns text language sql security definer set search_path = '' as $$
  select public.ticket_token(b, d, s) $$;
-- Recording takes two steps (migration 35): a preview, then the confirmation it
-- returned. These stand in for the dashboard, which does the same.
create function tk_test.scan(p_center text, p_token text, p_period text default null, p_date date default null,
                                  p_start time default null) returns jsonb language plpgsql as $$
declare j jsonb;
begin
  j := public.center_scan_ticket(p_center, p_token, null, p_period, p_date, p_start);
  if j ->> 'outcome' = 'ready' then
    return public.center_scan_ticket(p_center, p_token, j ->> 'confirm', p_period, p_date, p_start);
  end if;
  return j;
end; $$;
create function tk_test.code(p_center text, p_period text, p_date date, p_start time, p_code text) returns jsonb language plpgsql as $$
declare j jsonb;
begin
  j := public.center_verify_ticket_code(p_center, p_period, p_date, p_start, p_code, null);
  if j ->> 'outcome' = 'ready' then
    return public.center_verify_ticket_code(p_center, p_period, p_date, p_start, p_code, j ->> 'confirm');
  end if;
  return j;
end; $$;
grant execute on all functions in schema tk_test to anon, authenticated;

do $$
declare
  names text[] := array['owner', 'staff', 'other_staff', 'teacher', 'teacher2', 'platform_owner',
                        's1', 's2', 's3', 's4', 's5', 's6', 's7'];
  ids uuid[];
  born text := (current_date - interval '16 years')::date::text;
  i integer;
  today date := public.cairo_today(now());
  year_id text;
begin
  select array_agg(gen_random_uuid()) into ids from generate_series(1, array_length(names, 1));
  for i in 1..array_length(names, 1) loop
    insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
    values (ids[i], '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            'tk-' || names[i] || '@example.test', now(),
            case when names[i] like 's_' then jsonb_build_object('account_kind', 'student',
              'first_name', 'Tk', 'second_name', 'Student', 'last_name', upper(names[i]), 'date_of_birth', born,
              'area_id', 'shoubra', 'system_id', 'thanaweya-amma', 'grade_id', 'secondary-3',
              'track_id', 'ta-science', 'whatsapp_number', '0101111' || lpad(i::text, 4, '0'))
            else jsonb_build_object('full_name', 'Tk ' || names[i]) end);
    perform set_config('tk.' || names[i], ids[i]::text, true);
  end loop;
  insert into public.centers (id, name, status, is_demo) values
    ('tk-c', 'TK Center', 'published', true), ('tk-c2', 'TK Other Center', 'published', true);
  insert into public.branches (id, center_id, name, area_id, status, verified_on, is_demo, address) values
    ('tk-c-1', 'tk-c', 'Main', 'shoubra', 'published', today, true, '1 Test Street'),
    ('tk-c2-1', 'tk-c2', 'Main', 'shoubra', 'published', today, true, null);
  insert into public.teachers (id, name, main_subject_id, status, is_demo) values
    ('tk-t', 'TK Teacher', 'physics', 'published', true), ('tk-t2', 'TK Teacher Two', 'physics', 'published', true);
  insert into public.teacher_center_affiliations (teacher_id, center_id, status) values
    ('tk-t', 'tk-c', 'active'), ('tk-t2', 'tk-c2', 'active');
  insert into public.role_grants (account_id, role, center_id) values
    (ids[1], 'center_owner', 'tk-c'), (ids[2], 'center_staff', 'tk-c'), (ids[3], 'center_staff', 'tk-c2');
  insert into public.role_grants (account_id, role, teacher_id) values
    (ids[4], 'teacher', 'tk-t'), (ids[5], 'teacher', 'tk-t2');
  insert into public.role_grants (account_id, role, admin_level) values (ids[6], 'thanawia_admin', 'owner');
  insert into public.offerings (id, teacher_id, branch_id, subject_id, status, verified_on, is_demo) values
    ('tk-g', 'tk-t', 'tk-c-1', 'physics', 'published', today, true),
    ('tk-g2', 'tk-t2', 'tk-c2-1', 'physics', 'published', today, true);
  insert into public.offering_grades values ('tk-g', 'secondary-3'), ('tk-g2', 'secondary-3');
  insert into public.group_booking_settings (offering_id, bookings_enabled, requires_registration, is_demo) values
    ('tk-g', true, false, true), ('tk-g2', true, false, true);
  insert into public.booking_periods (id, offering_id, kind, label, starts_on, ends_on, opens_on,
                                      price_piasters, quota, quota_confirmed_on, bookings_open, is_demo) values
    ('tk-p', 'tk-g', 'month', 'One', today, today + 30, today - 1, 80000, 10, today, true, true),
    ('tk-p2', 'tk-g2', 'month', 'Two', today, today + 30, today - 1, 80000, 10, today, true, true);
  insert into public.period_sessions (period_id, session_date, start_time, end_time) values
    ('tk-p', today, '12:00', '13:00'), ('tk-p', today, '15:00', '16:00'), ('tk-p', today + 1, '12:00', '13:00'),
    ('tk-p2', today, '12:00', '13:00');
  -- Bookings (inserted directly: the booking engine is tested elsewhere).
  insert into public.bookings (id, student_id, period_id, status, hold_ends_at, idempotency_key, is_demo) values
    (gen_random_uuid(), ids[7],  'tk-p', 'confirmed', now() + interval '1 day', 'tk-key-s1-0001', true),
    (gen_random_uuid(), ids[8],  'tk-p', 'pending',   now() + interval '1 day', 'tk-key-s2-0001', true),
    (gen_random_uuid(), ids[9],  'tk-p', 'canceled',  now() + interval '1 day', 'tk-key-s3-0001', true),
    (gen_random_uuid(), ids[10], 'tk-p2', 'confirmed', now() + interval '1 day', 'tk-key-s4-0001', true),
    (gen_random_uuid(), ids[11], 'tk-p', 'confirmed', now() + interval '1 day', 'tk-key-s5-0001', true),
    (gen_random_uuid(), ids[12], 'tk-p', 'confirmed', now() + interval '1 day', 'tk-key-s6-0001', true),
    (gen_random_uuid(), ids[13], 'tk-p', 'confirmed', now() + interval '1 day', 'tk-key-s7-0001', true);
  for i in 7..13 loop
    perform set_config('tk.b_' || names[i], (select b.id::text from public.bookings b where b.student_id = ids[i]), true);
  end loop;
end;
$$;

do $$
declare
  today date := public.cairo_today(now());
  j jsonb;
  tok text;
  tok_old text;
  code text;
  bk text;
  n integer;
begin
  -- The lecture is 12:00 to 13:00; the clock reads 12:10 Cairo.
  perform tk_test.at_cairo('12:10');

  -- 1. The student's ticket.
  set local role authenticated;
  perform tk_test.as_user('s1');
  j := public.my_ticket(current_setting('tk.b_s1')::uuid, today, '12:00');
  if j ->> 'state' <> 'open' or j ->> 'token' is null or j ->> 'code' is null
     or j #>> '{detail,student_name}' <> 'Tk S1' or j #>> '{detail,session,start}' <> '12:00' then
    raise exception 'ticket: %', j;
  end if;
  tok := j ->> 'token';
  if tok !~ '^TQ1[.][0-9a-f]{32}[.][0-9]{8}[.]1200[.][0-9]+[.][A-Za-z0-9_-]{22}$' or tok like '%Tk%' then
    raise exception 'token format or personal data in the token: %', tok;
  end if;
  if j ->> 'code' !~ '^[A-Z2-9]{4}-[A-Z2-9]{4}$' then raise exception 'code format: %', j ->> 'code'; end if;
  perform tk_test.as_user('s2');
  if public.my_ticket(current_setting('tk.b_s2')::uuid, today, '12:00') ->> 'reason' <> 'not_confirmed' then
    raise exception 'a pending booking got a ticket';
  end if;
  if public.my_ticket(current_setting('tk.b_s1')::uuid, today, '12:00') ->> 'reason' <> 'not_found' then
    raise exception 'a student read another student''s ticket';
  end if;
  perform tk_test.as_user('s1');
  if public.my_ticket(current_setting('tk.b_s1')::uuid, today, '09:00') ->> 'reason' <> 'session_not_found' then
    raise exception 'a ticket for a lecture that does not exist';
  end if;
  -- Before the check-in window opens: no token.
  perform tk_test.at_cairo('10:30');
  j := public.my_ticket(current_setting('tk.b_s1')::uuid, today, '12:00');
  if j ->> 'state' <> 'not_open' or j ->> 'token' is not null then raise exception 'ticket too early: %', j; end if;
  perform tk_test.at_cairo('12:10');
  reset role;
  set local role anon;
  if tk_test.state_of(format('select public.my_ticket(%L, current_date, ''12:00'')', current_setting('tk.b_s1'))) <> '42501' then
    raise exception 'a visitor reached my_ticket';
  end if;
  reset role;

  -- 2. Scans: only members of the lecture's center.
  set local role authenticated;
  perform tk_test.as_user('s1');
  if tk_test.scan('tk-c', tok) ->> 'reason' <> 'not_found' then raise exception 'a student scanned'; end if;
  perform tk_test.as_user('teacher');
  if tk_test.scan('tk-c', tok) ->> 'reason' <> 'not_found' then raise exception 'a teacher scanned'; end if;
  perform tk_test.as_user('platform_owner');
  if tk_test.scan('tk-c', tok) ->> 'reason' <> 'not_found' then raise exception 'an administrator scanned'; end if;
  perform tk_test.as_user('other_staff');
  if tk_test.scan('tk-c', tok) ->> 'reason' <> 'not_found' then raise exception 'another center scanned here'; end if;
  j := tk_test.scan('tk-c2', tok);
  if j ->> 'reason' <> 'wrong_center' then raise exception 'a ticket of another center accepted: %', j; end if;
  perform tk_test.as_user('staff');
  j := tk_test.scan('tk-c', tok);
  if j ->> 'outcome' <> 'checked_in' or j ->> 'status' <> 'present' or j #>> '{detail,student_name}' <> 'Tk S1'
     or j #>> '{detail,payment,status}' <> 'not_applicable' then
    raise exception 'first scan: %', j;
  end if;
  -- The same ticket again: a duplicate, with the first check-in time.
  j := tk_test.scan('tk-c', tok);
  if j ->> 'outcome' <> 'already_checked_in' or j ->> 'checked_in_at' is null then raise exception 'duplicate scan: %', j; end if;
  perform tk_test.as_user('owner');
  if tk_test.scan('tk-c', tok) ->> 'outcome' <> 'already_checked_in' then raise exception 'duplicate by the owner'; end if;
  reset role;
  if (select count(*) from public.attendance_records where booking_id = current_setting('tk.b_s1')::uuid) <> 1
     or (select count(*) from public.attendance_events where booking_id = current_setting('tk.b_s1')::uuid) <> 1 then
    raise exception 'a duplicate scan created a second record';
  end if;
  -- The student's ticket now says checked in and gives no new QR.
  set local role authenticated;
  perform tk_test.as_user('s1');
  j := public.my_ticket(current_setting('tk.b_s1')::uuid, today, '12:00');
  if j ->> 'state' <> 'checked_in' or j ->> 'token' is not null then raise exception 'ticket after check-in: %', j; end if;
  reset role;

  -- 3. Bad tickets.
  tok := tk_test.token(current_setting('tk.b_s5')::uuid, today, '12:00');
  set local role authenticated;
  perform tk_test.as_user('staff');
  if tk_test.scan('tk-c', substr(tok, 1, length(tok) - 1) || case right(tok, 1) when 'A' then 'B' else 'A' end) ->> 'reason' <> 'invalid'
     or tk_test.scan('tk-c', 'TQ1.nonsense') ->> 'reason' <> 'invalid'
     or tk_test.scan('tk-c', '') ->> 'reason' <> 'invalid'
     or tk_test.scan('tk-c', replace(tok, '.1200.', '.1500.')) ->> 'reason' <> 'invalid' then
    raise exception 'a forged or malformed ticket was not refused as invalid';
  end if;
  reset role;
  -- Expired: a correctly signed token of an old window, and one from the future.
  tok_old := 'TQ1.' || replace(current_setting('tk.b_s5'), '-', '') || '.' || to_char(today, 'YYYYMMDD') || '.1200.'
             || ((floor(extract(epoch from public.app_now()) / 30))::bigint - 10)::text || '.'
             || public.ticket_mac_text(current_setting('tk.b_s5')::uuid, today, '12:00',
                                       (floor(extract(epoch from public.app_now()) / 30))::bigint - 10);
  set local role authenticated;
  perform tk_test.as_user('staff');
  if tk_test.scan('tk-c', tok_old) ->> 'reason' <> 'expired' then raise exception 'an old ticket was accepted'; end if;
  reset role;
  tok_old := 'TQ1.' || replace(current_setting('tk.b_s5'), '-', '') || '.' || to_char(today, 'YYYYMMDD') || '.1200.'
             || ((floor(extract(epoch from public.app_now()) / 30))::bigint + 6)::text || '.'
             || public.ticket_mac_text(current_setting('tk.b_s5')::uuid, today, '12:00',
                                       (floor(extract(epoch from public.app_now()) / 30))::bigint + 6);
  set local role authenticated;
  perform tk_test.as_user('staff');
  if tk_test.scan('tk-c', tok_old) ->> 'reason' <> 'expired' then raise exception 'a future ticket was accepted'; end if;
  reset role;
  -- A ticket of a canceled booking, a lecture that was moved, one too early, one after the end.
  tok_old := tk_test.token(current_setting('tk.b_s3')::uuid, today, '12:00');
  set local role authenticated;
  perform tk_test.as_user('staff');
  if tk_test.scan('tk-c', tok_old) ->> 'reason' <> 'not_confirmed' then raise exception 'canceled booking ticket'; end if;
  perform tk_test.at_cairo('10:30');
  j := tk_test.scan('tk-c', tk_test.token(current_setting('tk.b_s5')::uuid, today, '12:00'));
  if j ->> 'reason' <> 'too_early' or j ->> 'opens_at' is null then raise exception 'too early: %', j; end if;
  perform tk_test.at_cairo('13:05');
  if tk_test.scan('tk-c', tk_test.token(current_setting('tk.b_s5')::uuid, today, '12:00')) ->> 'reason' <> 'session_ended' then
    raise exception 'after the end';
  end if;
  perform tk_test.at_cairo('12:10');
  reset role;
  -- A lecture moved away: the old ticket no longer exists.
  perform set_config('tk.tok_move', tk_test.token(current_setting('tk.b_s5')::uuid, today + 1, '12:00'), true);
  delete from public.period_sessions where period_id = 'tk-p' and session_date = today + 1;
  set local role authenticated;
  perform tk_test.as_user('staff');
  if tk_test.scan('tk-c', current_setting('tk.tok_move')) ->> 'reason' <> 'session_not_found' then
    raise exception 'a moved lecture''s ticket was accepted';
  end if;
  reset role;

  -- 4. Late arrival: more than 15 minutes after the start.
  perform tk_test.at_cairo('12:20');
  set local role authenticated;
  perform tk_test.as_user('staff');
  j := tk_test.scan('tk-c', tk_test.token(current_setting('tk.b_s5')::uuid, today, '12:00'));
  if j ->> 'outcome' <> 'checked_in' or j ->> 'status' <> 'late' then raise exception 'late check-in: %', j; end if;
  reset role;
  perform tk_test.at_cairo('12:10');

  -- 5. The typed code: scoped to the lecture, one student, limited attempts.
  set local role authenticated;
  perform tk_test.as_user('s6');
  code := public.my_ticket(current_setting('tk.b_s6')::uuid, today, '12:00') ->> 'code';
  perform tk_test.as_user('other_staff');
  if tk_test.code('tk-c', 'tk-p', today, '12:00', code) ->> 'reason' <> 'not_found' then
    raise exception 'another center typed a code';
  end if;
  perform tk_test.as_user('staff');
  if tk_test.code('tk-c', 'tk-p2', today, '12:00', code) ->> 'reason' <> 'not_found' then
    raise exception 'a lecture of another center';
  end if;
  j := tk_test.code('tk-c', 'tk-p', today, '12:00', 'ZZZZ-ZZZZ');
  if j ->> 'reason' <> 'code_wrong' then raise exception 'a wrong code: %', j; end if;
  if tk_test.code('tk-c', 'tk-p', today, '12:00', 'abc') ->> 'reason' <> 'code_wrong' then
    raise exception 'a malformed code';
  end if;
  j := tk_test.code('tk-c', 'tk-p', today, '12:00', lower(replace(code, '-', ' ')));
  if j ->> 'outcome' <> 'checked_in' or j #>> '{detail,student_name}' <> 'Tk S6' then raise exception 'typed code: %', j; end if;
  if tk_test.code('tk-c', 'tk-p', today, '12:00', code) ->> 'outcome' <> 'already_checked_in' then
    raise exception 'a typed code twice';
  end if;
  reset role;
  if (select method from public.attendance_records where booking_id = current_setting('tk.b_s6')::uuid) <> 'code' then
    raise exception 'method of a typed code';
  end if;
  -- Too many wrong tries block the member for a while (then it clears).
  set local role authenticated;
  perform tk_test.as_user('staff');
  for n in 1..30 loop
    perform tk_test.code('tk-c', 'tk-p', today, '12:00', 'ZZZZ-ZZZZ');
  end loop;
  if tk_test.code('tk-c', 'tk-p', today, '12:00', 'ZZZZ-ZZZZ') ->> 'reason' <> 'too_many_attempts'
     or tk_test.scan('tk-c', 'x') ->> 'reason' <> 'too_many_attempts' then
    raise exception 'no rate limit';
  end if;
  perform tk_test.as_user('owner');
  if tk_test.scan('tk-c', 'x') ->> 'reason' <> 'invalid' then raise exception 'the limit is per member'; end if;
  reset role;
  perform tk_test.at_cairo('12:25');
  set local role authenticated;
  perform tk_test.as_user('staff');
  if tk_test.scan('tk-c', 'x') ->> 'reason' <> 'invalid' then raise exception 'the limit did not clear'; end if;
  reset role;

  -- 6. Manual recording and correction, with history.
  set local role authenticated;
  perform tk_test.as_user('staff');
  bk := current_setting('tk.b_s7');
  if public.center_set_attendance('tk-c', bk::uuid, today, '12:00', 'absent', '') ->> 'reason' <> 'reason_required'
     or public.center_set_attendance('tk-c', bk::uuid, today, '12:00', 'gone', 'x y z') ->> 'reason' <> 'invalid_status'
     or public.center_set_attendance('tk-c', current_setting('tk.b_s3')::uuid, today, '12:00', 'absent', 'canceled') ->> 'reason' <> 'not_confirmed'
     or public.center_set_attendance('tk-c2', bk::uuid, today, '12:00', 'absent', 'wrong center') ->> 'reason' <> 'not_found' then
    raise exception 'manual recording checks';
  end if;
  if public.center_set_attendance('tk-c', bk::uuid, today, '12:00', 'absent', 'Did not come') ->> 'outcome' <> 'saved'
     or public.center_set_attendance('tk-c', bk::uuid, today, '12:00', 'absent', 'Did not come') ->> 'outcome' <> 'unchanged' then
    raise exception 'absent';
  end if;
  -- A correction: absent -> excused -> present.
  if public.center_set_attendance('tk-c', bk::uuid, today, '12:00', 'excused', 'Medical note') ->> 'outcome' <> 'saved'
     or public.center_set_attendance('tk-c', bk::uuid, today, '12:00', 'present', 'Came late, was not scanned') ->> 'outcome' <> 'saved' then
    raise exception 'corrections';
  end if;
  -- Scanning a ticket of someone marked absent is an update, not a refusal.
  perform tk_test.as_user('owner');
  if public.center_set_attendance('tk-c', bk::uuid, today, '12:00', 'absent', 'Left at once') ->> 'outcome' <> 'saved' then
    raise exception 'absent again';
  end if;
  j := tk_test.scan('tk-c', tk_test.token(bk::uuid, today, '12:00'));
  if j ->> 'outcome' <> 'checked_in' then raise exception 'scan after absent: %', j; end if;
  reset role;
  if (select string_agg(coalesce(from_status, '-') || '>' || to_status || ':' || method || ':' || actor_role, ', ' order by id)
        from public.attendance_events where booking_id = bk::uuid)
     <> '->absent:manual:center_staff, absent>excused:manual:center_staff, excused>present:manual:center_staff, present>absent:manual:center_owner, absent>late:qr:center_owner' then
    raise exception 'history: %', (select string_agg(coalesce(from_status, '-') || '>' || to_status || ':' || method || ':' || actor_role, ', ' order by id)
                                      from public.attendance_events where booking_id = bk::uuid);
  end if;
  -- The teacher of the group may mark; another teacher may not.
  set local role authenticated;
  perform tk_test.as_user('teacher');
  -- Teachers are read-only (migration 35): the function is not executable.
  if tk_test.state_of(format('select public.teacher_set_attendance(''tk-t'', %L, current_date, ''12:00'', ''excused'', ''Parent called'')', bk)) <> '42501' then
    raise exception 'teacher marking is not disabled';
  end if;
  perform tk_test.as_user('teacher2');
  if tk_test.state_of(format('select public.teacher_set_attendance(''tk-t2'', %L, current_date, ''12:00'', ''present'', ''not mine'')', bk)) <> '42501' then
    raise exception 'another teacher marked attendance';
  end if;
  perform tk_test.as_user('platform_owner');
  if public.center_set_attendance('tk-c', bk::uuid, today, '12:00', 'present', 'admin') ->> 'reason' <> 'not_found' then
    raise exception 'an administrator recorded attendance';
  end if;
  perform tk_test.as_user('s7');
  if public.center_set_attendance('tk-c', bk::uuid, today, '12:00', 'present', 'self') ->> 'reason' <> 'not_found' then
    raise exception 'a student recorded their own attendance';
  end if;
  -- A lecture that has not opened cannot be marked.
  perform tk_test.as_user('staff');
  perform tk_test.at_cairo('09:00');
  if public.center_set_attendance('tk-c', bk::uuid, today, '15:00', 'absent', 'too soon') ->> 'reason' <> 'too_early' then
    raise exception 'marked a future lecture';
  end if;
  perform tk_test.at_cairo('12:25');
  reset role;

  -- 7. Reads.
  set local role authenticated;
  perform tk_test.as_user('staff');
  j := public.center_sessions('tk-c', today, today);
  if jsonb_array_length(j -> 'rows') <> 2 or (j #>> '{rows,0,expected}')::int <> 4
     or (j #>> '{rows,0,present}')::int <> 2 or (j #>> '{rows,0,late}')::int <> 2
     or (j #>> '{rows,0,excused}')::int <> 0 or (j #>> '{rows,0,absent}')::int <> 0 then
    raise exception 'sessions: %', j;
  end if;
  j := public.center_attendance_roster('tk-c', 'tk-p', today, '12:00');
  if jsonb_array_length(j -> 'rows') <> 4 or not (j::text like '%Tk S1%') or j::text like '%Tk S2%' then
    raise exception 'roster: %', j;
  end if;
  if public.center_attendance_roster('tk-c', 'tk-p2', today, '12:00') ->> 'reason' <> 'not_found'
     or public.center_sessions('tk-c', today, today + 90) ->> 'reason' <> 'invalid_range' then
    raise exception 'roster of another center';
  end if;
  perform tk_test.as_user('other_staff');
  if public.center_sessions('tk-c', today, today) ->> 'reason' <> 'not_found'
     or public.center_attendance_roster('tk-c', 'tk-p', today, '12:00') ->> 'reason' <> 'not_found' then
    raise exception 'another center read the roster';
  end if;
  perform tk_test.as_user('s1');
  j := public.my_tickets(today, today + 3);
  if jsonb_array_length(j -> 'rows') <> 2 or not (j::text like '%"attendance_status": "present"%') then
    raise exception 'my tickets: %', j;
  end if;
  reset role;

  -- 8. Row Level Security and privileges.
  set local role authenticated;
  perform tk_test.as_user('s1');
  if tk_test.count_of('select count(*) from public.attendance_records') <> 1 then raise exception 'a student saw other attendance'; end if;
  perform tk_test.as_user('staff');
  if tk_test.count_of('select count(*) from public.attendance_records') <> 4 then raise exception 'staff attendance rows'; end if;
  perform tk_test.as_user('other_staff');
  if tk_test.count_of('select count(*) from public.attendance_records') <> 0 then raise exception 'another center saw attendance'; end if;
  perform tk_test.as_user('teacher');
  if tk_test.count_of('select count(*) from public.attendance_records') <> 0 then raise exception 'a teacher read the table directly'; end if;
  if tk_test.state_of('insert into public.attendance_records (booking_id, period_id, session_date, start_time, status, method, recorded_role) values (gen_random_uuid(), ''tk-p'', current_date, ''12:00'', ''present'', ''manual'', ''teacher'')') <> '42501'
     or tk_test.state_of('update public.attendance_records set status = ''present''') <> '42501'
     or tk_test.state_of('delete from public.attendance_records') <> '42501'
     or tk_test.state_of('select * from public.ticket_keys') <> '42501'
     or tk_test.state_of('select * from public.ticket_scans') <> '42501'
     or tk_test.state_of('select * from public.attendance_events') <> '42501' then
    raise exception 'a client reached a protected table';
  end if;
  reset role;
  if tk_test.state_of('update public.attendance_events set reason = ''x''') <> '42501'
     or tk_test.state_of('delete from public.attendance_events') <> '42501' then
    raise exception 'the attendance history can be changed';
  end if;

  -- 9. Signals for the live apps.
  if not exists (select 1 from public.student_events where student_id = current_setting('tk.s1')::uuid
                    and kind = 'attendance_changed' and ref_id = current_setting('tk.b_s1'))
     or not exists (select 1 from public.teacher_events where teacher_id = 'tk-t' and kind = 'attendance_recorded'
                       and details ->> 'session_date' = today::text) then
    raise exception 'no signals';
  end if;

  -- 10. A deleted account takes its attendance with it (privacy).
  delete from auth.users where id = current_setting('tk.s1')::uuid;
  if exists (select 1 from public.attendance_records where booking_id = current_setting('tk.b_s1')::uuid)
     or exists (select 1 from public.attendance_events where booking_id = current_setting('tk.b_s1')::uuid) then
    raise exception 'attendance survived the account';
  end if;
  if not exists (select 1 from public.ticket_scans where result = 'checked_in') then
    raise exception 'scan log lost';
  end if;

  -- 11. The agreement status label: recorded, but not yet in effect.
  insert into public.centers (id, name, status, is_demo) values ('tk-real', 'TK Real Center', 'published', false);
  insert into public.center_agreements (center_id, reference, signed_on, effective_from, effective_until, recorded_by)
  values ('tk-real', 'TK-AGR', today - 5, today + 10, null, current_setting('tk.platform_owner')::uuid);
  insert into public.role_grants (account_id, role, center_id) values (current_setting('tk.owner')::uuid, 'center_owner', 'tk-real');
  set local role authenticated;
  perform tk_test.as_user('platform_owner');
  j := public.admin_center_agreements('tk-real');
  if j #>> '{rows,0,status}' <> 'scheduled' or not (j -> 'reasons') @> '["no_agreement_in_effect"]' then
    raise exception 'agreement label (scheduled): %', j;
  end if;
  perform tk_test.as_user('owner');
  j := public.center_booking_eligibility('tk-real');
  if j #>> '{agreement,status}' <> 'scheduled' or (j ->> 'eligible')::boolean then raise exception 'eligibility label: %', j; end if;
  reset role;
  update public.center_agreements set effective_from = today - 5, effective_until = today - 1 where center_id = 'tk-real';
  set local role authenticated;
  perform tk_test.as_user('platform_owner');
  if public.admin_center_agreements('tk-real') #>> '{rows,0,status}' <> 'expired' then raise exception 'agreement label (expired)'; end if;
  reset role;
  update public.center_agreements set effective_until = null where center_id = 'tk-real';
  set local role authenticated;
  perform tk_test.as_user('platform_owner');
  if public.admin_center_agreements('tk-real') #>> '{rows,0,status}' <> 'active' then raise exception 'agreement label (active)'; end if;
  reset role;

  raise notice 'ticket and attendance tests passed';
end;
$$;

rollback;
