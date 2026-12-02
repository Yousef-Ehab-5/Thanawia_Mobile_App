-- Tests for 20261202000032_cash_payment_records.sql: cash receipts are recorded
-- by members of the booking's center only, never exceed the price, are
-- idempotent, are voided (not deleted) by owners, change only the booking's
-- payment summary, and are independent of attendance. Rolled back; ids start
-- with "cp-". Look for "cash payment tests passed".

begin;

create schema cp_test;
grant usage on schema cp_test to anon, authenticated;
create function cp_test.state_of(stmt text) returns text language plpgsql as $$
begin execute stmt; return '00000'; exception when others then return sqlstate; end; $$;
create function cp_test.count_of(stmt text) returns bigint language plpgsql as $$
declare n bigint; begin execute stmt into n; return n; end; $$;
create function cp_test.as_user(who text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('cp.' || who), 'role', 'authenticated', 'aal', 'aal2')::text, true);
end; $$;
create function cp_test.at_cairo(hhmm text) returns void language plpgsql as $$
begin
  perform set_config('thanawia.clock_offset',
    extract(epoch from (public.cairo_instant(public.cairo_today(now()), hhmm::time) - now()))::text || ' seconds', true);
end; $$;
create function cp_test.token(b uuid, d date, s time) returns text language sql security definer set search_path = '' as $$
  select public.ticket_token(b, d, s) $$;
-- Recording takes two steps (migration 35): a preview, then the confirmation it
-- returned. These stand in for the dashboard, which does the same.
create function cp_test.scan(p_center text, p_token text, p_period text default null, p_date date default null,
                                  p_start time default null) returns jsonb language plpgsql as $$
declare j jsonb;
begin
  j := public.center_scan_ticket(p_center, p_token, null, p_period, p_date, p_start);
  if j ->> 'outcome' = 'ready' then
    return public.center_scan_ticket(p_center, p_token, j ->> 'confirm', p_period, p_date, p_start);
  end if;
  return j;
end; $$;
create function cp_test.code(p_center text, p_period text, p_date date, p_start time, p_code text) returns jsonb language plpgsql as $$
declare j jsonb;
begin
  j := public.center_verify_ticket_code(p_center, p_period, p_date, p_start, p_code, null);
  if j ->> 'outcome' = 'ready' then
    return public.center_verify_ticket_code(p_center, p_period, p_date, p_start, p_code, j ->> 'confirm');
  end if;
  return j;
end; $$;
grant execute on all functions in schema cp_test to anon, authenticated;

do $$
declare
  names text[] := array['owner', 'staff', 'other_owner', 'teacher', 'platform_owner', 's1', 's2', 's3'];
  ids uuid[];
  born text := (current_date - interval '16 years')::date::text;
  i integer;
  today date := public.cairo_today(now());
begin
  select array_agg(gen_random_uuid()) into ids from generate_series(1, array_length(names, 1));
  for i in 1..array_length(names, 1) loop
    insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
    values (ids[i], '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            'cp-' || names[i] || '@example.test', now(),
            case when names[i] like 's_' then jsonb_build_object('account_kind', 'student',
              'first_name', 'Cp', 'second_name', 'Student', 'last_name', upper(names[i]), 'date_of_birth', born,
              'area_id', 'shoubra', 'system_id', 'thanaweya-amma', 'grade_id', 'secondary-3',
              'track_id', 'ta-science', 'whatsapp_number', '0102222' || lpad(i::text, 4, '0'))
            else jsonb_build_object('full_name', 'Cp ' || names[i]) end);
    perform set_config('cp.' || names[i], ids[i]::text, true);
  end loop;
  insert into public.centers (id, name, status, is_demo) values
    ('cp-c', 'CP Center', 'published', true), ('cp-c2', 'CP Other Center', 'published', true);
  insert into public.branches (id, center_id, name, area_id, status, verified_on, is_demo) values
    ('cp-c-1', 'cp-c', 'Main', 'shoubra', 'published', today, true),
    ('cp-c2-1', 'cp-c2', 'Main', 'shoubra', 'published', today, true);
  insert into public.teachers (id, name, main_subject_id, status, is_demo)
  values ('cp-t', 'CP Teacher', 'physics', 'published', true);
  insert into public.teacher_center_affiliations (teacher_id, center_id, status) values ('cp-t', 'cp-c', 'active');
  insert into public.role_grants (account_id, role, center_id) values
    (ids[1], 'center_owner', 'cp-c'), (ids[2], 'center_staff', 'cp-c'), (ids[3], 'center_owner', 'cp-c2');
  insert into public.role_grants (account_id, role, teacher_id) values (ids[4], 'teacher', 'cp-t');
  insert into public.role_grants (account_id, role, admin_level) values (ids[5], 'thanawia_admin', 'owner');
  insert into public.offerings (id, teacher_id, branch_id, subject_id, status, verified_on, is_demo)
  values ('cp-g', 'cp-t', 'cp-c-1', 'physics', 'published', today, true);
  insert into public.offering_grades values ('cp-g', 'secondary-3');
  insert into public.group_booking_settings (offering_id, bookings_enabled, requires_registration, is_demo)
  values ('cp-g', true, false, true);
  insert into public.booking_periods (id, offering_id, kind, label, starts_on, ends_on, opens_on,
                                      price_piasters, quota, quota_confirmed_on, bookings_open, is_demo)
  values ('cp-p', 'cp-g', 'month', 'One', today, today + 30, today - 1, 80000, 10, today, true, true);
  insert into public.period_sessions (period_id, session_date, start_time, end_time)
  values ('cp-p', today, '12:00', '13:00');
  insert into public.bookings (student_id, period_id, status, hold_ends_at, idempotency_key, is_demo) values
    (ids[6], 'cp-p', 'confirmed', now() + interval '1 day', 'cp-key-s1-0001', true),
    (ids[7], 'cp-p', 'pending', now() + interval '1 day', 'cp-key-s2-0001', true),
    (ids[8], 'cp-p', 'confirmed', now() + interval '1 day', 'cp-key-s3-0001', true);
  for i in 6..8 loop
    perform set_config('cp.b_' || names[i], (select b.id::text from public.bookings b where b.student_id = ids[i]), true);
  end loop;
end;
$$;

do $$
declare
  today date := public.cairo_today(now());
  j jsonb;
  b1 uuid := current_setting('cp.b_s1')::uuid;
  pay1 uuid;
  pay2 uuid;
begin
  perform cp_test.at_cairo('12:10');

  -- 1. Recording: members of the booking's center only.
  set local role authenticated;
  perform cp_test.as_user('staff');
  j := public.center_record_cash_payment('cp-c', b1, 30000, 'First instalment', 'cp-pay-key-0001');
  if j ->> 'outcome' <> 'recorded' or j #>> '{payment,status}' <> 'partial' or (j #>> '{payment,paid_piasters}')::int <> 30000
     or (j #>> '{payment,due_piasters}')::int <> 50000 then
    raise exception 'first payment: %', j;
  end if;
  pay1 := (j ->> 'payment_id')::uuid;
  -- A retry with the same key is the same receipt.
  j := public.center_record_cash_payment('cp-c', b1, 30000, 'First instalment', 'cp-pay-key-0001');
  if j ->> 'outcome' <> 'recorded' or not (j ->> 'repeated')::boolean or (j #>> '{payment,paid_piasters}')::int <> 30000 then
    raise exception 'idempotent retry: %', j;
  end if;
  if public.center_record_cash_payment('cp-c', b1, 60000, null, 'cp-pay-key-0002') ->> 'reason' <> 'exceeds_due'
     or public.center_record_cash_payment('cp-c', b1, 0, null, 'cp-pay-key-0003') ->> 'reason' <> 'invalid_amount'
     or public.center_record_cash_payment('cp-c', b1, -5, null, 'cp-pay-key-0004') ->> 'reason' <> 'invalid_amount'
     or public.center_record_cash_payment('cp-c', b1, 100, null, 'short') ->> 'reason' <> 'invalid_key'
     or public.center_record_cash_payment('cp-c', current_setting('cp.b_s2')::uuid, 100, null, 'cp-pay-key-0005') ->> 'reason' <> 'not_confirmed'
     or public.center_record_cash_payment('cp-c', gen_random_uuid(), 100, null, 'cp-pay-key-0006') ->> 'reason' <> 'not_found' then
    raise exception 'payment validation';
  end if;
  j := public.center_record_cash_payment('cp-c', b1, 50000, null, 'cp-pay-key-0007');
  if j #>> '{payment,status}' <> 'received' or (j #>> '{payment,due_piasters}')::int <> 0 then raise exception 'full payment: %', j; end if;
  pay2 := (j ->> 'payment_id')::uuid;
  if public.center_record_cash_payment('cp-c', b1, 1, null, 'cp-pay-key-0008') ->> 'reason' <> 'exceeds_due' then
    raise exception 'paid beyond the price';
  end if;

  -- 2. Nobody else records or reads receipts.
  perform cp_test.as_user('other_owner');
  if public.center_record_cash_payment('cp-c', b1, 100, null, 'cp-pay-key-0009') ->> 'reason' <> 'not_found'
     or public.center_record_cash_payment('cp-c2', b1, 100, null, 'cp-pay-key-0010') ->> 'reason' <> 'not_found'
     or public.center_booking_payments('cp-c', b1) ->> 'reason' <> 'not_found' then
    raise exception 'another center used the receipts';
  end if;
  perform cp_test.as_user('teacher');
  if public.center_record_cash_payment('cp-c', b1, 100, null, 'cp-pay-key-0011') ->> 'reason' <> 'not_found' then
    raise exception 'a teacher recorded a payment';
  end if;
  perform cp_test.as_user('platform_owner');
  if public.center_record_cash_payment('cp-c', b1, 100, null, 'cp-pay-key-0012') ->> 'reason' <> 'not_found' then
    raise exception 'an administrator recorded a payment';
  end if;
  perform cp_test.as_user('s1');
  if public.center_record_cash_payment('cp-c', b1, 100, null, 'cp-pay-key-0013') ->> 'reason' <> 'not_found' then
    raise exception 'a student recorded their own payment';
  end if;
  set local role anon;
  if cp_test.state_of(format('select public.center_record_cash_payment(''cp-c'', %L, 100, null, ''cp-pay-key-0014'')', b1)) <> '42501' then
    raise exception 'a visitor recorded a payment';
  end if;
  reset role;

  -- 3. Voiding: owners only, with a reason; the summary follows.
  set local role authenticated;
  perform cp_test.as_user('staff');
  if public.center_void_cash_payment('cp-c', pay2, 'Entered twice') ->> 'reason' <> 'owner_only' then
    raise exception 'staff voided a receipt';
  end if;
  perform cp_test.as_user('owner');
  if public.center_void_cash_payment('cp-c', pay2, '') ->> 'reason' <> 'reason_required'
     or public.center_void_cash_payment('cp-c2', pay2, 'Wrong center') ->> 'reason' <> 'not_found' then
    raise exception 'void checks';
  end if;
  j := public.center_void_cash_payment('cp-c', pay2, 'Typed the wrong amount');
  if j ->> 'outcome' <> 'voided' or j #>> '{payment,status}' <> 'partial' or (j #>> '{payment,paid_piasters}')::int <> 30000 then
    raise exception 'void: %', j;
  end if;
  if public.center_void_cash_payment('cp-c', pay2, 'Again please') ->> 'reason' <> 'already_voided' then
    raise exception 'voided twice';
  end if;
  j := public.center_booking_payments('cp-c', b1);
  if jsonb_array_length(j -> 'rows') <> 2 or j #>> '{rows,1,status}' <> 'voided'
     or j #>> '{rows,1,void_reason}' <> 'Typed the wrong amount' or j #>> '{rows,0,recorded_by}' <> 'cp-staff@example.test' then
    raise exception 'receipt list: %', j;
  end if;
  j := public.center_void_cash_payment('cp-c', pay1, 'Refunded in cash at the desk');
  if j #>> '{payment,status}' <> 'not_applicable' or (j #>> '{payment,paid_piasters}')::int <> 0 then
    raise exception 'all voided: %', j;
  end if;
  j := public.center_record_cash_payment('cp-c', b1, 80000, 'Paid in full', 'cp-pay-key-0015');
  if j #>> '{payment,status}' <> 'received' then raise exception 'pay in full again: %', j; end if;
  reset role;

  -- 4. Receipts are never deleted; clients cannot write.
  set local role authenticated;
  perform cp_test.as_user('owner');
  if cp_test.state_of('insert into public.payment_records (booking_id, amount_piasters, recorded_role, idempotency_key) values (gen_random_uuid(), 1, ''center_owner'', ''abcdefgh'')') <> '42501'
     or cp_test.state_of('update public.payment_records set amount_piasters = 1') <> '42501'
     or cp_test.state_of('delete from public.payment_records') <> '42501'
     or cp_test.state_of('update public.bookings set payment_status = ''received''') <> '42501' then
    raise exception 'a client wrote payments';
  end if;
  reset role;

  -- 5. Row Level Security: the student's own receipts, the center's receipts.
  set local role authenticated;
  perform cp_test.as_user('s1');
  if cp_test.count_of('select count(*) from public.payment_records') <> 3 then raise exception 'a student''s own receipts'; end if;
  perform cp_test.as_user('s3');
  if cp_test.count_of('select count(*) from public.payment_records') <> 0 then raise exception 'a student saw another''s receipts'; end if;
  perform cp_test.as_user('staff');
  if cp_test.count_of('select count(*) from public.payment_records') <> 3 then raise exception 'center receipts'; end if;
  perform cp_test.as_user('other_owner');
  if cp_test.count_of('select count(*) from public.payment_records') <> 0 then raise exception 'another center saw receipts'; end if;
  perform cp_test.as_user('teacher');
  if cp_test.count_of('select count(*) from public.payment_records') <> 0 then raise exception 'a teacher saw receipts'; end if;
  reset role;

  -- 6. Signals and history.
  if (select count(*) from public.student_events where student_id = current_setting('cp.s1')::uuid
         and kind = 'payment_changed' and ref_id = b1::text) < 4 then
    raise exception 'no payment signals';
  end if;
  if not exists (select 1 from public.lifecycle_events where booking_id = b1 and event = 'booking_payment_status_changed') then
    raise exception 'payment status changes are not in the booking history';
  end if;
  if not exists (select 1 from public.audit_log where center_id = 'cp-c' and action = 'record_cash_payment')
     or not exists (select 1 from public.audit_log where center_id = 'cp-c' and action = 'void_cash_payment') then
    raise exception 'payments not audited';
  end if;

  -- 7. Independent of attendance: paying records no attendance; attendance
  -- does not change the payment; the scan shows the payment but needs none.
  if exists (select 1 from public.attendance_records where booking_id = b1) then
    raise exception 'a payment created attendance';
  end if;
  set local role authenticated;
  perform cp_test.as_user('staff');
  j := cp_test.scan('cp-c', cp_test.token(b1, today, '12:00'));
  if j ->> 'outcome' <> 'checked_in' or j #>> '{detail,payment,status}' <> 'received' then
    raise exception 'scan of a paid ticket: %', j;
  end if;
  -- An unpaid student can still attend; the scan shows the amount due.
  j := cp_test.scan('cp-c', cp_test.token(current_setting('cp.b_s3')::uuid, today, '12:00'));
  if j ->> 'outcome' <> 'checked_in' or j #>> '{detail,payment,status}' <> 'not_applicable'
     or (j #>> '{detail,payment,due_piasters}')::int <> 80000 then
    raise exception 'scan of an unpaid ticket: %', j;
  end if;
  perform public.center_set_attendance('cp-c', current_setting('cp.b_s3')::uuid, today, '12:00', 'absent', 'Left early');
  reset role;
  if (select payment_status from public.bookings where id = current_setting('cp.b_s3')::uuid) <> 'not_applicable' then
    raise exception 'attendance changed the payment';
  end if;
  if (select payment_status from public.bookings where id = b1) <> 'received' then raise exception 'payment status of the paid booking'; end if;

  raise notice 'cash payment tests passed';
end;
$$;

rollback;
