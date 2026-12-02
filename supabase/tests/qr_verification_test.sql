-- Verification of the QR / check-in / attendance / cash work against the
-- owner's review list of 2 Dec 2026 (migrations 31 to 35). Each numbered block
-- answers one requirement. Rolled back; ids start with "qv-". Look for
-- "qr verification tests passed".
--
-- 1 student attendance history        2 audited corrections
-- 3 staff confirmation before record  4 per-lecture and monthly payments
-- 5 duplicate cash receipts           6 wrong center / branch / lecture
-- 7 invalidation after cancellations  8 no extra seat use
-- 10 suspended and revoked staff      11 manual codes and rate limits
-- 13 teacher and admin statistics     14 token contents
-- (9 concurrent scans: supabase/local-postgres/concurrency_test.py;
--  12 offline: the dashboard widget tests.)

begin;

create schema qv_test;
grant usage on schema qv_test to anon, authenticated;
create function qv_test.state_of(stmt text) returns text language plpgsql as $$
begin execute stmt; return '00000'; exception when others then return sqlstate; end; $$;
create function qv_test.count_of(stmt text) returns bigint language plpgsql as $$
declare n bigint; begin execute stmt into n; return n; end; $$;
create function qv_test.as_user(who text, aal text default 'aal2') returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('qv.' || who), 'role', 'authenticated', 'aal', aal)::text, true);
end; $$;
create function qv_test.at_cairo(hhmm text) returns void language plpgsql as $$
begin
  perform set_config('thanawia.clock_offset',
    extract(epoch from (public.cairo_instant(public.cairo_today(now()), hhmm::time) - now()))::text || ' seconds', true);
end; $$;
create function qv_test.token(b uuid, d date, s time) returns text language sql security definer set search_path = '' as $$
  select public.ticket_token(b, d, s) $$;
create function qv_test.code(b uuid, d date, s time) returns text language sql security definer set search_path = '' as $$
  select public.ticket_code(b, d, s, (floor(extract(epoch from public.app_now()) / 60))::bigint) $$;
-- Recording takes two steps (migration 35): a preview, then the confirmation it
-- returned. These stand in for the dashboard, which does the same.
create function qv_test.scan(p_center text, p_token text, p_period text default null, p_date date default null,
                                  p_start time default null) returns jsonb language plpgsql as $$
declare j jsonb;
begin
  j := public.center_scan_ticket(p_center, p_token, null, p_period, p_date, p_start);
  if j ->> 'outcome' = 'ready' then
    return public.center_scan_ticket(p_center, p_token, j ->> 'confirm', p_period, p_date, p_start);
  end if;
  return j;
end; $$;
create function qv_test.code(p_center text, p_period text, p_date date, p_start time, p_code text) returns jsonb language plpgsql as $$
declare j jsonb;
begin
  j := public.center_verify_ticket_code(p_center, p_period, p_date, p_start, p_code, null);
  if j ->> 'outcome' = 'ready' then
    return public.center_verify_ticket_code(p_center, p_period, p_date, p_start, p_code, j ->> 'confirm');
  end if;
  return j;
end; $$;
grant execute on all functions in schema qv_test to anon, authenticated;

-- ---------------------------------------------------------------------------
-- Setup: two centers; center qv-c has two branches (qv-c-1, qv-c-2).
-- ---------------------------------------------------------------------------
do $$
declare
  names text[] := array['owner', 'staff', 'other_staff', 'teacher', 'teacher2', 'platform_owner',
                        's1', 's2', 's3', 's4', 's5', 's6', 's7', 's8'];
  ids uuid[];
  born text := (current_date - interval '16 years')::date::text;
  i integer;
  today date := public.cairo_today(now());
begin
  select array_agg(gen_random_uuid()) into ids from generate_series(1, array_length(names, 1));
  for i in 1..array_length(names, 1) loop
    insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
    values (ids[i], '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            'qv-' || names[i] || '@example.test', now(),
            case when names[i] ~ '^s[0-9]$' then jsonb_build_object('account_kind', 'student',
              'first_name', 'Qv', 'second_name', 'Student', 'last_name', upper(names[i]), 'date_of_birth', born,
              'area_id', 'shoubra', 'system_id', 'thanaweya-amma', 'grade_id', 'secondary-3',
              'track_id', 'ta-science', 'whatsapp_number', '0104444' || lpad(i::text, 4, '0'))
            else jsonb_build_object('full_name', 'Qv ' || names[i]) end);
    perform set_config('qv.' || names[i], ids[i]::text, true);
  end loop;
  insert into public.centers (id, name, status, is_demo) values
    ('qv-c', 'QV Center', 'published', true), ('qv-c2', 'QV Other Center', 'published', true);
  insert into public.branches (id, center_id, name, area_id, status, verified_on, is_demo, address) values
    ('qv-c-1', 'qv-c', 'Branch One', 'shoubra', 'published', today, true, '1 Test Street'),
    ('qv-c-2', 'qv-c', 'Branch Two', 'shoubra', 'published', today, true, '2 Test Street'),
    ('qv-c2-1', 'qv-c2', 'Main', 'shoubra', 'published', today, true, null);
  insert into public.teachers (id, name, main_subject_id, status, is_demo) values
    ('qv-t', 'QV Teacher', 'physics', 'published', true), ('qv-t2', 'QV Teacher Two', 'physics', 'published', true);
  insert into public.teacher_center_affiliations (teacher_id, center_id, status) values
    ('qv-t', 'qv-c', 'active'), ('qv-t2', 'qv-c2', 'active');
  insert into public.role_grants (account_id, role, center_id) values
    (ids[1], 'center_owner', 'qv-c'), (ids[2], 'center_staff', 'qv-c'), (ids[3], 'center_staff', 'qv-c2');
  insert into public.role_grants (account_id, role, teacher_id) values (ids[4], 'teacher', 'qv-t'), (ids[5], 'teacher', 'qv-t2');
  insert into public.role_grants (account_id, role, admin_level) values (ids[6], 'thanawia_admin', 'owner');
  insert into public.offerings (id, teacher_id, branch_id, subject_id, status, verified_on, is_demo) values
    ('qv-g1', 'qv-t', 'qv-c-1', 'physics', 'published', today, true),
    ('qv-g2', 'qv-t', 'qv-c-2', 'physics', 'published', today, true),
    ('qv-g3', 'qv-t2', 'qv-c2-1', 'physics', 'published', today, true);
  insert into public.offering_grades values ('qv-g1', 'secondary-3'), ('qv-g2', 'secondary-3'), ('qv-g3', 'secondary-3');
  insert into public.group_booking_settings (offering_id, bookings_enabled, requires_registration, is_demo) values
    ('qv-g1', true, false, true), ('qv-g2', true, false, true), ('qv-g3', true, false, true);
  -- pm: a monthly period (100 EGP... 1000.00) at branch one; pm2: the next month's
  -- period of the same group; pl: a single-lecture period (200.00) at branch two;
  -- pc: another center's period.
  insert into public.booking_periods (id, offering_id, kind, label, starts_on, ends_on, opens_on,
                                      price_piasters, quota, quota_confirmed_on, bookings_open, is_demo) values
    ('qv-pm',  'qv-g1', 'month',   'This month', today - 5, today + 25, today - 10, 100000, 10, today, true, true),
    ('qv-pm2', 'qv-g1', 'month',   'Next month', today + 26, today + 56, today - 10, 100000, 10, today, true, true),
    ('qv-pl',  'qv-g2', 'lecture', 'One lecture', today, today, today - 10, 20000, 10, today, true, true),
    ('qv-pc',  'qv-g3', 'month',   'Other center', today - 5, today + 25, today - 10, 90000, 10, today, true, true);
  insert into public.period_sessions (period_id, session_date, start_time, end_time) values
    ('qv-pm', today, '12:00', '13:00'), ('qv-pm', today, '15:00', '16:00'), ('qv-pm', today + 1, '12:00', '13:00'),
    ('qv-pm', today - 1, '12:00', '13:00'), ('qv-pm', today - 3, '12:00', '13:00'),
    ('qv-pm2', today + 30, '12:00', '13:00'),
    ('qv-pl', today, '12:00', '13:00'),
    ('qv-pc', today, '12:00', '13:00');
  -- s1 month, s2 month (will cancel), s3 month (center cancels), s4 month (suspended later),
  -- s5 lecture + month, s6 month (lecture will move), s7 other center, s8 month (typed code).
  insert into public.bookings (student_id, period_id, status, hold_ends_at, idempotency_key, is_demo) values
    (ids[7],  'qv-pm', 'confirmed', now() + interval '1 day', 'qv-key-s1-pm', true),
    (ids[8],  'qv-pm', 'confirmed', now() + interval '1 day', 'qv-key-s2-pm', true),
    (ids[9],  'qv-pm', 'confirmed', now() + interval '1 day', 'qv-key-s3-pm', true),
    (ids[10], 'qv-pm', 'confirmed', now() + interval '1 day', 'qv-key-s4-pm', true),
    (ids[11], 'qv-pl', 'confirmed', now() + interval '1 day', 'qv-key-s5-pl', true),
    (ids[11], 'qv-pm', 'confirmed', now() + interval '1 day', 'qv-key-s5-pm', true),
    (ids[11], 'qv-pm2', 'confirmed', now() + interval '1 day', 'qv-key-s5-pm2', true),
    (ids[12], 'qv-pm', 'confirmed', now() + interval '1 day', 'qv-key-s6-pm', true),
    (ids[13], 'qv-pc', 'confirmed', now() + interval '1 day', 'qv-key-s7-pc', true),
    (ids[14], 'qv-pm', 'confirmed', now() + interval '1 day', 'qv-key-s8-pm', true);
  perform set_config('qv.b_s1', (select id::text from public.bookings where idempotency_key = 'qv-key-s1-pm'), true);
  perform set_config('qv.b_s2', (select id::text from public.bookings where idempotency_key = 'qv-key-s2-pm'), true);
  perform set_config('qv.b_s3', (select id::text from public.bookings where idempotency_key = 'qv-key-s3-pm'), true);
  perform set_config('qv.b_s4', (select id::text from public.bookings where idempotency_key = 'qv-key-s4-pm'), true);
  perform set_config('qv.b_s5l', (select id::text from public.bookings where idempotency_key = 'qv-key-s5-pl'), true);
  perform set_config('qv.b_s5m', (select id::text from public.bookings where idempotency_key = 'qv-key-s5-pm'), true);
  perform set_config('qv.b_s5n', (select id::text from public.bookings where idempotency_key = 'qv-key-s5-pm2'), true);
  perform set_config('qv.b_s6', (select id::text from public.bookings where idempotency_key = 'qv-key-s6-pm'), true);
  perform set_config('qv.b_s7', (select id::text from public.bookings where idempotency_key = 'qv-key-s7-pc'), true);
  perform set_config('qv.b_s8', (select id::text from public.bookings where idempotency_key = 'qv-key-s8-pm'), true);
end;
$$;

do $$
declare
  today date := public.cairo_today(now());
  j jsonb;
  b1 uuid := current_setting('qv.b_s1')::uuid;
  b2 uuid := current_setting('qv.b_s2')::uuid;
  b3 uuid := current_setting('qv.b_s3')::uuid;
  b4 uuid := current_setting('qv.b_s4')::uuid;
  b5l uuid := current_setting('qv.b_s5l')::uuid;
  b5m uuid := current_setting('qv.b_s5m')::uuid;
  b5n uuid := current_setting('qv.b_s5n')::uuid;
  b6 uuid := current_setting('qv.b_s6')::uuid;
  b7 uuid := current_setting('qv.b_s7')::uuid;
  b8 uuid := current_setting('qv.b_s8')::uuid;
  tok text;
  n_before integer;
  n_events integer;
  seats_before jsonb;
  seats_after jsonb;
  v_used_before integer;
  v_used_after integer;
  c1 text;
  c8 text;
  j2 jsonb;
begin
  perform qv_test.at_cairo('12:10');

  ---------------------------------------------------------------------------
  -- 3. Staff confirm before anything is recorded
  ---------------------------------------------------------------------------
  tok := qv_test.token(b1, today, '12:00');
  select count(*) into n_events from public.student_events where student_id = current_setting('qv.s1')::uuid;
  set local role authenticated;
  perform qv_test.as_user('staff');
  j := public.center_scan_ticket('qv-c', tok, null, 'qv-pm', today, '12:00');
  if j ->> 'outcome' <> 'ready' or j ->> 'status' <> 'present' or j #>> '{detail,student_name}' <> 'Qv S1'
     or j ->> 'was_marked' is not null then
    raise exception 'preview of a scan: %', j;
  end if;
  reset role;
  if exists (select 1 from public.attendance_records where booking_id = b1)
     or exists (select 1 from public.attendance_events where booking_id = b1)
     or exists (select 1 from public.ticket_scans where booking_id = b1 and result = 'checked_in')
     or (select count(*) from public.student_events where student_id = current_setting('qv.s1')::uuid) <> n_events then
    raise exception 'a preview wrote something';
  end if;
  -- Confirmation cannot be bypassed by calling the server directly: a call
  -- without a valid confirmation never records; a confirmation belongs to the
  -- person who previewed, the method, and the one ticket, and lasts 2 minutes.
  set local role authenticated;
  perform qv_test.as_user('staff');
  j := public.center_scan_ticket('qv-c', tok, null, 'qv-pm', today, '12:00');
  c1 := j ->> 'confirm';
  j2 := public.center_scan_ticket('qv-c', qv_test.token(b8, today, '12:00'), null, 'qv-pm', today, '12:00');
  c8 := j2 ->> 'confirm';
  if c1 is null or c8 is null or c1 = c8 or c1 !~ '^[0-9]{9,12}[.][A-Za-z0-9_-]{22}$' then raise exception 'confirmation tokens: % %', c1, c8; end if;
  if public.center_scan_ticket('qv-c', tok, 'garbage', 'qv-pm', today, '12:00') ->> 'reason' <> 'confirmation_invalid'
     or public.center_scan_ticket('qv-c', tok, '', 'qv-pm', today, '12:00') ->> 'reason' <> 'confirmation_invalid'
     or public.center_scan_ticket('qv-c', tok, '999999999999.' || repeat('A', 22), 'qv-pm', today, '12:00') ->> 'reason' <> 'confirmation_invalid'
     or public.center_scan_ticket('qv-c', tok, c8, 'qv-pm', today, '12:00') ->> 'reason' <> 'confirmation_invalid'
     or public.center_scan_ticket('qv-c', tok, left(c1, length(c1) - 1) || case right(c1, 1) when 'A' then 'B' else 'A' end, 'qv-pm', today, '12:00') ->> 'reason' <> 'confirmation_invalid'
     or public.center_scan_ticket('qv-c', tok, split_part(c1, '.', 1) || '0.' || split_part(c1, '.', 2), 'qv-pm', today, '12:00') ->> 'reason' <> 'confirmation_invalid' then
    raise exception 'a forged or foreign confirmation was accepted';
  end if;
  -- A QR confirmation does not confirm a typed code, and the other way round.
  if public.center_verify_ticket_code('qv-c', 'qv-pm', today, '12:00', qv_test.code(b1, today, '12:00'), c1) ->> 'reason' <> 'confirmation_invalid' then
    raise exception 'a QR confirmation confirmed a typed code';
  end if;
  -- Someone else's confirmation is refused.
  perform qv_test.as_user('owner');
  if public.center_scan_ticket('qv-c', tok, c1, 'qv-pm', today, '12:00') ->> 'reason' <> 'confirmation_invalid' then
    raise exception 'another staff member used a confirmation';
  end if;
  perform qv_test.as_user('staff');
  -- A confirmation expires: preview a typed code, wait three minutes, confirm.
  j := public.center_verify_ticket_code('qv-c', 'qv-pm', today, '12:00', qv_test.code(b1, today, '12:00'), null);
  c1 := j ->> 'confirm';
  reset role;
  perform qv_test.at_cairo('12:13');
  set local role authenticated;
  perform qv_test.as_user('staff');
  if public.center_verify_ticket_code('qv-c', 'qv-pm', today, '12:00', qv_test.code(b1, today, '12:00'), c1) ->> 'reason' <> 'confirmation_expired' then
    raise exception 'an old confirmation was accepted';
  end if;
  reset role;
  perform qv_test.at_cairo('12:10');
  if exists (select 1 from public.attendance_records where booking_id in (b1, b8)) then raise exception 'a bypass attempt recorded attendance'; end if;
  if (select count(*) from public.ticket_scans where left(result, 13) = 'confirmation_') < 6 then raise exception 'bad confirmations were not logged'; end if;
  -- Confirming records it, once.
  set local role authenticated;
  perform qv_test.as_user('staff');
  j := qv_test.scan('qv-c', tok, 'qv-pm', today, '12:00');
  if j ->> 'outcome' <> 'checked_in' or j ->> 'status' <> 'present' then raise exception 'confirmed scan: %', j; end if;
  j := public.center_scan_ticket('qv-c', tok, null, 'qv-pm', today, '12:00');
  if j ->> 'outcome' <> 'already_checked_in' then raise exception 'preview of a checked-in ticket: %', j; end if;
  -- A preview shows "late" when the check-in would be late; typed code too.
  perform qv_test.at_cairo('12:20');
  j := public.center_scan_ticket('qv-c', qv_test.token(b8, today, '12:00'), null, 'qv-pm', today, '12:00');
  if j ->> 'outcome' <> 'ready' or j ->> 'status' <> 'late' then raise exception 'late preview: %', j; end if;
  j := public.center_verify_ticket_code('qv-c', 'qv-pm', today, '12:00', qv_test.code(b8, today, '12:00'), null);
  if j ->> 'outcome' <> 'ready' or j #>> '{detail,student_name}' <> 'Qv S8' then raise exception 'code preview: %', j; end if;
  reset role;
  if exists (select 1 from public.attendance_records where booking_id = b8) then raise exception 'a code preview wrote attendance'; end if;
  set local role authenticated;
  perform qv_test.as_user('staff');
  j := qv_test.code('qv-c', 'qv-pm', today, '12:00', qv_test.code(b8, today, '12:00'));
  if j ->> 'outcome' <> 'checked_in' or j ->> 'status' <> 'late' then raise exception 'confirmed code: %', j; end if;
  reset role;
  perform qv_test.at_cairo('12:10');
  -- A preview of a refused ticket is refused, logged, and counts toward the limit.
  set local role authenticated;
  perform qv_test.as_user('staff');
  j := public.center_scan_ticket('qv-c', 'TQ1.nonsense', null, 'qv-pm', today, '12:00');
  if j ->> 'reason' <> 'invalid' then raise exception 'preview of a bad ticket: %', j; end if;
  reset role;
  if not exists (select 1 from public.ticket_scans where result = 'invalid' and center_id = 'qv-c') then
    raise exception 'a refused preview was not logged';
  end if;

  ---------------------------------------------------------------------------
  -- 6. Wrong center, branch and lecture
  ---------------------------------------------------------------------------
  set local role authenticated;
  perform qv_test.as_user('staff');
  -- Another lecture of the same group (15:00) and another branch at the same hour.
  j := qv_test.scan('qv-c', qv_test.token(b5l, today, '12:00'), 'qv-pm', today, '12:00');
  if j ->> 'reason' <> 'wrong_lecture' or j #>> '{detail,branch_name}' <> 'Branch Two' then
    raise exception 'ticket of another branch: %', j;
  end if;
  j := qv_test.scan('qv-c', qv_test.token(b5m, today, '15:00'), 'qv-pm', today, '12:00');
  if j ->> 'reason' <> 'wrong_lecture' then raise exception 'ticket of another time: %', j; end if;
  j := qv_test.scan('qv-c', qv_test.token(b5m, today + 1, '12:00'), 'qv-pm', today, '12:00');
  if j ->> 'reason' <> 'wrong_lecture' then raise exception 'ticket of another day: %', j; end if;
  j := qv_test.scan('qv-c', qv_test.token(b5n, today + 30, '12:00'), 'qv-pm', today, '12:00');
  if j ->> 'reason' <> 'wrong_lecture' then raise exception 'ticket of another period: %', j; end if;
  -- Another center's ticket: wrong_center, and no student detail is returned.
  j := qv_test.scan('qv-c', qv_test.token(b7, today, '12:00'), 'qv-pm', today, '12:00');
  if j ->> 'reason' <> 'wrong_center' or j::text like '%Qv S7%' or j ? 'detail' then raise exception 'another center''s ticket: %', j; end if;
  -- The scanner of the lecture that belongs to the ticket works at the right place.
  j := public.center_scan_ticket('qv-c', qv_test.token(b5l, today, '12:00'), null, 'qv-pl', today, '12:00');
  if j ->> 'outcome' <> 'ready' then raise exception 'the right scanner: %', j; end if;
  -- Typed code of another lecture of the same center is not accepted here.
  j := public.center_verify_ticket_code('qv-c', 'qv-pm', today, '12:00', qv_test.code(b5l, today, '12:00'), null);
  if j ->> 'reason' <> 'code_wrong' then raise exception 'a code of another branch: %', j; end if;
  perform qv_test.as_user('other_staff');
  if qv_test.scan('qv-c', qv_test.token(b2, today, '12:00'), 'qv-pm', today, '12:00') ->> 'reason' <> 'not_found' then
    raise exception 'staff of another center scanned here';
  end if;
  reset role;
  if exists (select 1 from public.attendance_records where booking_id in (b5l, b5m, b5n, b7, b2)) then
    raise exception 'a refused scan recorded attendance';
  end if;
  if (select count(*) from public.ticket_scans where result = 'wrong_lecture') <> 4 then raise exception 'wrong_lecture not logged'; end if;

  ---------------------------------------------------------------------------
  -- 8. Check-in does not use seats or change the booking
  ---------------------------------------------------------------------------
  v_used_before := public.period_seats_used('qv-pm');
  seats_before := (select jsonb_agg(to_jsonb(g) order by g.period_id) from public.group_availability('qv-g1') g);
  set local role authenticated;
  perform qv_test.as_user('staff');
  perform qv_test.scan('qv-c', qv_test.token(b2, today, '12:00'), 'qv-pm', today, '12:00');
  perform public.center_set_attendance('qv-c', b3, today, '12:00', 'absent', 'Did not come');
  perform public.center_record_cash_payment('qv-c', b2, 10000, null, 'qv-pay-seat-0001');
  reset role;
  v_used_after := public.period_seats_used('qv-pm');
  if v_used_before <> v_used_after then raise exception 'check-in changed the seats used: % -> %', v_used_before, v_used_after; end if;
  if (select count(*) from public.bookings where period_id = 'qv-pm' and status = 'confirmed') <> 7 then
    raise exception 'check-in changed the bookings';
  end if;
  seats_after := (select jsonb_agg(to_jsonb(g) order by g.period_id) from public.group_availability('qv-g1') g);
  if seats_before is distinct from seats_after then raise exception 'availability changed: % vs %', seats_before, seats_after; end if;

  ---------------------------------------------------------------------------
  -- 2. Audited corrections (centers, teachers, scans after "absent")
  ---------------------------------------------------------------------------
  set local role authenticated;
  perform qv_test.as_user('staff');
  perform public.center_set_attendance('qv-c', b3, today, '12:00', 'excused', 'Medical note');
  -- Teachers cannot record or correct attendance (read-only, migration 35).
  perform qv_test.as_user('teacher');
  if qv_test.state_of(format('select public.teacher_set_attendance(''qv-t'', %L, current_date, ''12:00'', ''present'', ''Was in the room'')', b3)) <> '42501' then
    raise exception 'a teacher can still record attendance';
  end if;
  perform qv_test.as_user('owner');
  perform public.center_set_attendance('qv-c', b3, today, '12:00', 'absent', 'Left at once');
  perform qv_test.scan('qv-c', qv_test.token(b3, today, '12:00'), 'qv-pm', today, '12:00');
  reset role;
  if (select string_agg(coalesce(e.from_status, '-') || '>' || e.to_status || ':' || e.method || ':' || e.actor_role
                        || ':' || coalesce(e.reason, ''), ' | ' order by e.id)
        from public.attendance_events e where e.booking_id = b3)
     <> '->absent:manual:center_staff:Did not come | absent>excused:manual:center_staff:Medical note | excused>absent:manual:center_owner:Left at once | absent>present:qr:center_owner:Ticket scanned after being marked absent' then
    raise exception 'the attendance history: %', (select string_agg(e.from_status || '>' || e.to_status, ',' order by e.id) from public.attendance_events e where e.booking_id = b3);
  end if;
  -- Every manual record and correction is in the audit log with its actor and reason.
  if (select count(*) from public.audit_log where entity = 'booking' and entity_id = b3::text and left(action, 11) = 'attendance_') <> 4 then
    raise exception 'audit rows for the corrections: %', (select count(*) from public.audit_log where entity_id = b3::text);
  end if;
  if exists (select 1 from public.audit_log where entity_id = b3::text and details ->> 'role' = 'teacher')
     or not exists (select 1 from public.audit_log where entity_id = b3::text and action = 'attendance_present' and reason = 'Ticket scanned after being marked absent'
                       and actor = current_setting('qv.owner')::uuid and details ->> 'from' = 'absent'
                       and details ->> 'method' = 'qr' and center_id = 'qv-c') then
    raise exception 'the audit log lacks the owner or scan correction';
  end if;
  -- A first scan is not a correction: its audit trail is the scan log and the event.
  if exists (select 1 from public.audit_log where entity_id = b1::text and left(action, 11) = 'attendance_') then
    raise exception 'a plain check-in was audited as a correction';
  end if;
  -- The audit log shows them to administrators (two-step verification).
  set local role authenticated;
  perform qv_test.as_user('platform_owner');
  j := public.admin_audit_log('Left at once', 'all', 'all', null, null, 0, 25);
  if jsonb_array_length(coalesce(j -> 'rows', '[]'::jsonb)) < 1 then raise exception 'admin audit log: %', j; end if;
  reset role;

  ---------------------------------------------------------------------------
  -- 4 + 5. Payments: monthly and per-lecture; duplicates
  ---------------------------------------------------------------------------
  set local role authenticated;
  perform qv_test.as_user('staff');
  -- Month (1000.00): two instalments, shown the same on every lecture of the month.
  j := public.center_record_cash_payment('qv-c', b5m, 40000, 'Month, first half', 'qv-pay-month-01');
  if j #>> '{payment,status}' <> 'partial' or (j #>> '{payment,due_piasters}')::int <> 60000 then raise exception 'month payment: %', j; end if;
  -- A retry (same key, even a different amount) never makes a second receipt.
  j := public.center_record_cash_payment('qv-c', b5m, 40000, 'Month, first half', 'qv-pay-month-01');
  if not (j ->> 'repeated')::boolean then raise exception 'retry was not recognised'; end if;
  j := public.center_record_cash_payment('qv-c', b5m, 55000, 'typo', 'qv-pay-month-01');
  if not (j ->> 'repeated')::boolean or (j #>> '{payment,paid_piasters}')::int <> 40000 then
    raise exception 'a reused key with another amount created a receipt: %', j;
  end if;
  reset role;
  if (select count(*) from public.payment_records where booking_id = b5m) <> 1 then raise exception 'duplicate receipts'; end if;
  set local role authenticated;
  perform qv_test.as_user('s5');
  if public.my_ticket(b5m, today, '12:00') #>> '{detail,payment,paid_piasters}' <> '40000'
     or public.my_ticket(b5m, today, '15:00') #>> '{detail,payment,paid_piasters}' <> '40000'
     or public.my_ticket(b5m, today + 1, '12:00') #>> '{detail,payment,due_piasters}' <> '60000' then
    raise exception 'the month balance differs between lectures';
  end if;
  perform qv_test.as_user('staff');
  j := public.center_record_cash_payment('qv-c', b5m, 60000, null, 'qv-pay-month-02');
  if j #>> '{payment,status}' <> 'received' or (j #>> '{payment,due_piasters}')::int <> 0 then raise exception 'month paid: %', j; end if;
  if public.center_record_cash_payment('qv-c', b5m, 1, null, 'qv-pay-month-03') ->> 'reason' <> 'exceeds_due' then
    raise exception 'paid more than the month';
  end if;
  -- The single lecture (200.00) and next month are separate balances of separate bookings.
  j := public.center_record_cash_payment('qv-c', b5l, 20000, null, 'qv-pay-lect-01');
  if j #>> '{payment,status}' <> 'received' or (j #>> '{payment,price_piasters}')::int <> 20000 then raise exception 'lecture payment: %', j; end if;
  if public.center_record_cash_payment('qv-c', b5l, 100, null, 'qv-pay-lect-02') ->> 'reason' <> 'exceeds_due' then
    raise exception 'paid more than the lecture';
  end if;
  perform qv_test.as_user('s5');
  if public.my_ticket(b5n, today + 30, '12:00') #>> '{detail,payment,status}' <> 'not_applicable'
     or public.my_ticket(b5n, today + 30, '12:00') #>> '{detail,payment,due_piasters}' <> '100000' then
    raise exception 'next month was affected by this month''s payment';
  end if;
  reset role;
  if (select payment_status from public.bookings where id = b5m) <> 'received'
     or (select payment_status from public.bookings where id = b5l) <> 'received'
     or (select payment_status from public.bookings where id = b5n) <> 'not_applicable' then
    raise exception 'payment summaries';
  end if;
  -- Attendance and payment are independent: s5 has no attendance and is fully paid.
  if exists (select 1 from public.attendance_records where booking_id in (b5m, b5l)) then raise exception 'payment created attendance'; end if;

  ---------------------------------------------------------------------------
  -- 1. The student's attendance history
  ---------------------------------------------------------------------------
  -- Past lectures with every kind of record (inserted as the functions would).
  insert into public.attendance_records (booking_id, period_id, session_date, start_time, status, method, recorded_role, is_demo) values
    (b1, 'qv-pm', today - 1, '12:00', 'late', 'qr', 'center_staff', true),
    (b1, 'qv-pm', today - 3, '12:00', 'absent', 'manual', 'center_staff', true),
    (b2, 'qv-pm', today - 1, '12:00', 'excused', 'manual', 'teacher', true);
  set local role authenticated;
  perform qv_test.as_user('s1');
  j := public.my_tickets(today - 30, today + 3);
  if (select string_agg(r ->> 'date' || ':' || coalesce(r ->> 'attendance_status', '-'), ',' order by r ->> 'date', r ->> 'start')
        from jsonb_array_elements(j -> 'rows') r)
     <> (today - 3)::text || ':absent,' || (today - 1)::text || ':late,' || today::text || ':present,' || today::text || ':-,' || (today + 1)::text || ':-' then
    raise exception 'student history: %', j;
  end if;
  if j::text like '%Qv S2%' or j::text like '%excused%' then raise exception 'a student saw another student''s attendance'; end if;
  if qv_test.count_of('select count(*) from public.attendance_records') <> 3 then raise exception 'a student reads others'' attendance rows'; end if;
  perform qv_test.as_user('s5');
  if jsonb_array_length(public.my_tickets(today - 30, today + 3) -> 'rows') <> 6 then raise exception 'history of a student with three bookings'; end if;
  reset role;

  ---------------------------------------------------------------------------
  -- 7. Tickets after cancellations and schedule changes (the real functions)
  ---------------------------------------------------------------------------
  -- The student cancels a booking before the period started is not possible here
  -- (the period started): the center cancels it.
  tok := qv_test.token(b4, today, '12:00');
  set local role authenticated;
  perform qv_test.as_user('s4');
  if public.my_ticket(b4, today, '12:00') ->> 'state' <> 'open' then raise exception 'ticket before the cancellation'; end if;
  perform qv_test.as_user('owner');
  j := public.cancel_booking_by_center(b4, 'Duplicate booking');
  perform qv_test.as_user('s4');
  if public.my_ticket(b4, today, '12:00') ->> 'reason' <> 'not_confirmed' then raise exception 'ticket after a center cancellation'; end if;
  perform qv_test.as_user('staff');
  if qv_test.scan('qv-c', tok, 'qv-pm', today, '12:00') ->> 'reason' <> 'not_confirmed'
     or public.center_scan_ticket('qv-c', tok, null, 'qv-pm', today, '12:00') ->> 'reason' <> 'not_confirmed' then
    raise exception 'a canceled booking''s ticket was accepted';
  end if;
  j := public.center_attendance_roster('qv-c', 'qv-pm', today, '12:00');
  if j::text like '%Qv S4%' then raise exception 'a canceled booking is on the roster'; end if;
  -- A lecture is canceled: its tickets stop existing.
  tok := qv_test.token(b6, today, '15:00');
  perform qv_test.as_user('owner');
  j := public.center_reschedule_session('qv-pm', today, '15:00', null, null, null, 'Teacher is ill');
  if j ->> 'outcome' is null then raise exception 'cancel the lecture: %', j; end if;
  perform qv_test.as_user('s6');
  if public.my_ticket(b6, today, '15:00') ->> 'reason' <> 'session_not_found' then raise exception 'ticket of a canceled lecture'; end if;
  perform qv_test.as_user('staff');
  if qv_test.scan('qv-c', tok, 'qv-pm', today, '15:00') ->> 'reason' <> 'session_not_found' then
    raise exception 'a canceled lecture''s ticket was accepted';
  end if;
  -- A lecture is moved to another time: the old ticket dies, the new one works.
  tok := qv_test.token(b6, today + 1, '12:00');
  perform qv_test.as_user('owner');
  j := public.center_reschedule_session('qv-pm', today + 1, '12:00', today + 2, '17:00', '18:00', 'Room change');
  if j ->> 'outcome' is null then raise exception 'move the lecture: %', j; end if;
  perform qv_test.as_user('s6');
  if public.my_ticket(b6, today + 1, '12:00') ->> 'reason' <> 'session_not_found'
     or public.my_ticket(b6, today + 2, '17:00') ->> 'state' <> 'not_open' then
    raise exception 'tickets after a move';
  end if;
  perform qv_test.as_user('staff');
  if qv_test.scan('qv-c', tok, 'qv-pm', today + 1, '12:00') ->> 'reason' <> 'session_not_found' then
    raise exception 'the old time of a moved lecture was accepted';
  end if;
  reset role;
  perform set_config('thanawia.clock_offset', (extract(epoch from (public.cairo_instant(today + 2, '17:10') - now()))::text || ' seconds'), true);
  set local role authenticated;
  perform qv_test.as_user('staff');
  j := qv_test.scan('qv-c', qv_test.token(b6, today + 2, '17:00'), 'qv-pm', today + 2, '17:00');
  if j ->> 'outcome' <> 'checked_in' then raise exception 'the moved lecture''s new ticket: %', j; end if;
  reset role;
  perform qv_test.at_cairo('12:10');
  ---------------------------------------------------------------------------
  -- 10. Suspended and revoked staff and teachers
  ---------------------------------------------------------------------------
  tok := qv_test.token(b5m, today, '12:00');
  -- Revoked staff grant.
  update public.role_grants set status = 'revoked' where account_id = current_setting('qv.staff')::uuid;
  set local role authenticated;
  perform qv_test.as_user('staff');
  if public.center_scan_ticket('qv-c', tok, null, 'qv-pm', today, '12:00') ->> 'reason' <> 'not_found'
     or public.center_verify_ticket_code('qv-c', 'qv-pm', today, '12:00', 'AAAAAAAA', null) ->> 'reason' <> 'not_found'
     or public.center_set_attendance('qv-c', b5m, today, '12:00', 'present', 'revoked') ->> 'reason' <> 'not_found'
     or public.center_record_cash_payment('qv-c', b5m, 100, null, 'qv-pay-rev-0001') ->> 'reason' <> 'not_found'
     or public.center_sessions('qv-c', today, today) ->> 'reason' <> 'not_found'
     or public.center_attendance_roster('qv-c', 'qv-pm', today, '12:00') ->> 'reason' <> 'not_found' then
    raise exception 'revoked staff still have access';
  end if;
  reset role;
  update public.role_grants set status = 'active' where account_id = current_setting('qv.staff')::uuid;
  -- Suspended staff (the grant is active but the account is suspended).
  insert into public.account_suspensions (account_id, reason) values (current_setting('qv.staff')::uuid, 'test');
  set local role authenticated;
  perform qv_test.as_user('staff');
  if public.center_scan_ticket('qv-c', tok, null, 'qv-pm', today, '12:00') ->> 'reason' <> 'not_found'
     or public.center_set_attendance('qv-c', b5m, today, '12:00', 'present', 'suspended') ->> 'reason' <> 'not_found'
     or public.center_record_cash_payment('qv-c', b5m, 100, null, 'qv-pay-sus-0001') ->> 'reason' <> 'not_found' then
    raise exception 'suspended staff still have access';
  end if;
  reset role;
  update public.account_suspensions set lifted_at = now() where account_id = current_setting('qv.staff')::uuid;
  set local role authenticated;
  perform qv_test.as_user('staff');
  if public.center_scan_ticket('qv-c', tok, null, 'qv-pm', today, '12:00') ->> 'outcome' <> 'ready' then
    raise exception 'staff did not get access back after the suspension was lifted';
  end if;
  reset role;
  -- Teachers: revoked and suspended.
  update public.role_grants set status = 'revoked' where account_id = current_setting('qv.teacher')::uuid;
  set local role authenticated;
  perform qv_test.as_user('teacher');
  if public.teacher_attendance_sessions('qv-t', today, today) ->> 'reason' <> 'not_found'
     or public.teacher_attendance_roster('qv-t', 'qv-pm', today, '12:00') ->> 'reason' <> 'not_found' then
    raise exception 'a revoked teacher still reads attendance';
  end if;
  reset role;
  update public.role_grants set status = 'active' where account_id = current_setting('qv.teacher')::uuid;
  insert into public.account_suspensions (account_id, reason) values (current_setting('qv.teacher')::uuid, 'test');
  set local role authenticated;
  perform qv_test.as_user('teacher');
  if public.teacher_attendance_sessions('qv-t', today, today) ->> 'reason' <> 'not_found'
     or public.teacher_attendance_roster('qv-t', 'qv-pm', today, '12:00') ->> 'reason' <> 'not_found' then
    raise exception 'a suspended teacher still reads attendance';
  end if;
  reset role;
  update public.account_suspensions set lifted_at = now() where account_id = current_setting('qv.teacher')::uuid;
  -- A suspended student has no ticket and cannot be checked in.
  insert into public.account_suspensions (account_id, reason) values (current_setting('qv.s5')::uuid, 'test');
  set local role authenticated;
  perform qv_test.as_user('s5');
  if public.my_ticket(b5m, today, '12:00') ->> 'reason' <> 'not_found' then raise exception 'a suspended student got a ticket'; end if;
  perform qv_test.as_user('staff');
  if qv_test.scan('qv-c', qv_test.token(b5l, today, '12:00'), 'qv-pl', today, '12:00') ->> 'reason' <> 'not_valid' then
    raise exception 'a suspended student was checked in';
  end if;
  reset role;
  if exists (select 1 from public.attendance_records where booking_id = b5l) then raise exception 'a suspended student was recorded'; end if;
  update public.account_suspensions set lifted_at = now() where account_id = current_setting('qv.s5')::uuid;

  ---------------------------------------------------------------------------
  -- 11. Manual codes and rate limits
  ---------------------------------------------------------------------------
  set local role authenticated;
  perform qv_test.as_user('s5');
  if public.my_ticket(b5m, today, '12:00') ->> 'code' !~ '^[A-Z2-9]{4}-[A-Z2-9]{4}$'
     or public.my_ticket(b5m, today, '12:00') ->> 'code' is not distinct from (public.my_ticket(b5l, today, '12:00') ->> 'code') then
    raise exception 'code format or two tickets sharing a code';
  end if;
  reset role;
  if qv_test.code(b5m, today, '12:00') = qv_test.code(b5m, today, '15:00') then raise exception 'a code is shared by two lectures'; end if;
  set local role authenticated;
  perform qv_test.as_user('other_staff');
  for n_before in 1..30 loop
    perform public.center_verify_ticket_code('qv-c2', 'qv-pc', today, '12:00', 'ZZZZ-ZZZZ');
  end loop;
  if public.center_verify_ticket_code('qv-c2', 'qv-pc', today, '12:00', 'ZZZZ-ZZZZ') ->> 'reason' <> 'too_many_attempts'
     or public.center_scan_ticket('qv-c2', qv_test.token(b7, today, '12:00')) ->> 'reason' <> 'too_many_attempts' then
    raise exception 'the code attempt limit did not block scans and codes';
  end if;
  perform qv_test.as_user('staff');
  if public.center_verify_ticket_code('qv-c', 'qv-pm', today, '12:00', 'ZZZZ-ZZZZ') ->> 'reason' <> 'code_wrong' then
    raise exception 'the limit of one staff member blocked another';
  end if;
  reset role;

  ---------------------------------------------------------------------------
  -- 14. The token carries no personal data and cannot be altered
  ---------------------------------------------------------------------------
  tok := qv_test.token(b5m, today, '12:00');
  if length(tok) > 100 or tok !~ '^TQ1[.][0-9a-f]{32}[.][0-9]{8}[.]1200[.][0-9]+[.][A-Za-z0-9_-]{22}$'
     or position(replace(current_setting('qv.s5'), '-', '') in tok) > 0 then
    raise exception 'the token carries more than references: %', tok;
  end if;
  -- Swapping the booking, the date, the time or the signature invalidates it.
  set local role authenticated;
  perform qv_test.as_user('owner');
  if public.center_scan_ticket('qv-c', regexp_replace(tok, '^TQ1[.][0-9a-f]{32}', 'TQ1.' || replace(b1::text, '-', '')), null) ->> 'reason' <> 'invalid'
     or public.center_scan_ticket('qv-c', replace(tok, to_char(today, 'YYYYMMDD'), to_char(today + 1, 'YYYYMMDD')), null) ->> 'reason' <> 'invalid'
     or public.center_scan_ticket('qv-c', replace(tok, '.1200.', '.1201.'), null) ->> 'reason' <> 'invalid'
     or public.center_scan_ticket('qv-c', regexp_replace(tok, '[A-Za-z0-9_-]{22}$', repeat('A', 22)), null) ->> 'reason' <> 'invalid' then
    raise exception 'an altered token was not refused';
  end if;
  -- Clients cannot make tokens, codes or signatures, or read the secret or the scan log.
  perform qv_test.as_user('s5');
  if qv_test.state_of(format('select public.ticket_token(%L, current_date, ''12:00'')', b5m)) <> '42501'
     or qv_test.state_of(format('select public.ticket_code(%L, current_date, ''12:00'', 1)', b5m)) <> '42501'
     or qv_test.state_of(format('select public.ticket_mac_text(%L, current_date, ''12:00'', 1)', b5m)) <> '42501'
     or qv_test.state_of('select * from public.ticket_keys') <> '42501'
     or qv_test.state_of('select * from public.ticket_scans') <> '42501' then
    raise exception 'a client reached the signing functions or the secret';
  end if;
  reset role;
  -- The scan log keeps references and verdicts, never the token text.
  if exists (select 1 from public.ticket_scans s where s::text like '%TQ1%') then raise exception 'a token is in the scan log'; end if;

  raise notice 'qr verification tests part 1 passed';
end;
$$;

-- ---------------------------------------------------------------------------
-- 13. Statistics: the teacher and administrator views against an independent count
-- ---------------------------------------------------------------------------
do $$
declare
  today date := public.cairo_today(now());
  born text := (current_date - interval '16 years')::date::text;
  i integer;
  u uuid;
  b uuid;
  j jsonb;
  st text;
  per text;
  exp_expected integer;
  exp_present integer;
  exp_late integer;
  exp_absent integer;
  exp_excused integer;
begin
  perform qv_test.at_cairo('12:10');
  -- 25 students: 20 in the month period (qv-pm, two past lectures yesterday and
  -- three days ago), 5 in the other center's period; every fifth has no record.
  for i in 1..25 loop
    u := gen_random_uuid();
    insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
    values (u, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'qv-stat' || i || '@example.test', now(),
            jsonb_build_object('account_kind', 'student', 'first_name', 'Qv', 'second_name', 'Stat', 'last_name', 'N' || i,
              'date_of_birth', born, 'area_id', 'shoubra', 'system_id', 'thanaweya-amma', 'grade_id', 'secondary-3',
              'track_id', 'ta-science', 'whatsapp_number', '0105555' || lpad(i::text, 4, '0')));
    per := case when i <= 20 then 'qv-pm' else 'qv-pc' end;
    insert into public.bookings (student_id, period_id, status, hold_ends_at, idempotency_key, is_demo)
    values (u, per, case when i in (7, 8) then 'canceled' else 'confirmed' end, now() + interval '1 day', 'qv-key-stat-' || i, true)
    returning id into b;
    st := (array['present', 'late', 'absent', 'excused', null])[1 + (i % 5)];
    if st is not null then
      insert into public.attendance_records (booking_id, period_id, session_date, start_time, status, method, recorded_role, is_demo)
      values (b, per, today - 1, '12:00', st, case st when 'present' then 'qr' when 'late' then 'code' else 'manual' end,
              case st when 'absent' then 'teacher' else 'center_staff' end, true);
    end if;
  end loop;
  -- Teacher view: each lecture's counts equal an independent count of the same facts.
  set local role authenticated;
  perform qv_test.as_user('teacher');
  j := public.teacher_attendance_sessions('qv-t', today - 1, today - 1);
  reset role;
  select count(*) filter (where b.status = 'confirmed') into exp_expected
    from public.bookings b where b.period_id = 'qv-pm';
  select count(*) filter (where a.status = 'present'), count(*) filter (where a.status = 'late'),
         count(*) filter (where a.status = 'absent'), count(*) filter (where a.status = 'excused')
    into exp_present, exp_late, exp_absent, exp_excused
    from public.attendance_records a where a.period_id = 'qv-pm' and a.session_date = today - 1 and a.start_time = '12:00';
  if jsonb_array_length(j -> 'rows') <> 1
     or (j #>> '{rows,0,expected}')::int <> exp_expected
     or (j #>> '{rows,0,present}')::int <> exp_present or (j #>> '{rows,0,late}')::int <> exp_late
     or (j #>> '{rows,0,absent}')::int <> exp_absent or (j #>> '{rows,0,excused}')::int <> exp_excused then
    raise exception 'teacher statistics differ from an independent count: % vs % % % % %', j, exp_expected, exp_present, exp_late, exp_absent, exp_excused;
  end if;
  -- The expected number counts confirmed bookings only (2 of the 20 were canceled, plus those
  -- canceled earlier in this test and the one moved to the next month).
  if exp_expected <> (select count(*) from public.bookings where period_id = 'qv-pm' and status = 'confirmed') then raise exception 'expected'; end if;
  -- Administrator overview: totals equal the sum over centers and the independent count.
  set local role authenticated;
  perform qv_test.as_user('platform_owner');
  j := public.admin_attendance_overview(today - 1, today - 1);
  reset role;
  select count(*) filter (where a.status = 'present'), count(*) filter (where a.status = 'late'),
         count(*) filter (where a.status = 'absent'), count(*) filter (where a.status = 'excused')
    into exp_present, exp_late, exp_absent, exp_excused
    from public.attendance_records a where a.session_date = today - 1 and a.booking_id in (select id from public.bookings where idempotency_key like 'qv-key-%');
  if (j #>> '{totals,present}')::int < exp_present or (j #>> '{totals,late}')::int < exp_late
     or (j #>> '{totals,absent}')::int < exp_absent or (j #>> '{totals,excused}')::int < exp_excused then
    raise exception 'admin totals are lower than the counted facts: %', j;
  end if;
  -- Per center figures add up to the totals (all rows of the day belong to centers listed).
  if (select coalesce(sum((c ->> 'present')::int + (c ->> 'late')::int + (c ->> 'absent')::int + (c ->> 'excused')::int), 0)
        from jsonb_array_elements(j -> 'by_center') c)
     <> (j #>> '{totals,present}')::int + (j #>> '{totals,late}')::int + (j #>> '{totals,absent}')::int + (j #>> '{totals,excused}')::int then
    raise exception 'by-center figures do not add up to the totals: %', j;
  end if;
  if (select coalesce(sum((d ->> 'present')::int + (d ->> 'late')::int + (d ->> 'absent')::int + (d ->> 'excused')::int), 0)
        from jsonb_array_elements(j -> 'daily') d)
     <> (j #>> '{totals,present}')::int + (j #>> '{totals,late}')::int + (j #>> '{totals,absent}')::int + (j #>> '{totals,excused}')::int then
    raise exception 'daily figures do not add up to the totals: %', j;
  end if;
  -- And restricted to this test's center the totals equal the independent count exactly.
  set local role authenticated;
  perform qv_test.as_user('platform_owner');
  j := public.admin_attendance_overview(today - 1, today - 1, 'qv-c');
  reset role;
  select count(*) filter (where a.status = 'present'), count(*) filter (where a.status = 'late'),
         count(*) filter (where a.status = 'absent'), count(*) filter (where a.status = 'excused')
    into exp_present, exp_late, exp_absent, exp_excused
    from public.attendance_records a join public.booking_periods p on p.id = a.period_id
   where a.session_date = today - 1 and public.offering_center(p.offering_id) = 'qv-c';
  if (j #>> '{totals,present}')::int <> exp_present or (j #>> '{totals,late}')::int <> exp_late
     or (j #>> '{totals,absent}')::int <> exp_absent or (j #>> '{totals,excused}')::int <> exp_excused then
    raise exception 'admin totals for the center differ: % vs % % % %', j, exp_present, exp_late, exp_absent, exp_excused;
  end if;
  -- No student name, e-mail or phone number is in any administrator answer.
  if j::text ~* '(Qv S|@example|0104444|0105555)' then raise exception 'personal data in the administrator overview'; end if;

  raise notice 'qr verification tests passed';
end;
$$;

rollback;
