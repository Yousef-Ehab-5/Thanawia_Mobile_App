-- Tests for migration 55: booking packages, accurate pricing and one seat count
-- per lecture. Everything is invented, starts with "pk-" and is rolled back; the
-- platform switch is turned on only inside this transaction.
-- Look for the notice "booking package tests passed".

begin;

create schema pk_test;
grant usage on schema pk_test to anon, authenticated;
create function pk_test.state_of(stmt text) returns text language plpgsql as $$
begin execute stmt; return '00000'; exception when others then return sqlstate; end; $$;
create function pk_test.as_user(who text, level text default 'aal2') returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('pk.' || who), 'role', 'authenticated', 'aal', level)::text, true);
end; $$;
create function pk_test.expect(j jsonb, wanted text, label text) returns jsonb language plpgsql as $$
begin
  if wanted is distinct from coalesce(j ->> 'reason', j ->> 'outcome') then
    raise exception '%: wanted %, got %', label, wanted, j;
  end if;
  return j;
end; $$;
-- "available:2", "no_seats:0" ... as the engine sees the package now.
create function pk_test.seats(p text) returns text language sql stable security definer as $$
  select a.code || ':' || coalesce(a.seats_left::text, '-') from public.period_availability(p) a
$$;
create function pk_test.count_of(stmt text) returns bigint language plpgsql as $$
declare n bigint; begin execute stmt into n; return n; end; $$;
grant execute on all functions in schema pk_test to anon, authenticated;

do $$
declare
  names text[] := array['owner', 'co', 'co2', 's1', 's2', 's3', 's4'];
  born text := (current_date - interval '16 years')::date::text;
  v_id uuid;
  i integer;
begin
  update public.platform_flags set real_bookings_enabled = false;
  for i in 1..7 loop
    v_id := gen_random_uuid();
    insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
    values (v_id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            'pk-' || names[i] || '@example.test', now(),
            jsonb_build_object('first_name', 'Pk', 'second_name', 'Test', 'last_name', initcap(names[i]),
              'date_of_birth', born, 'area_id', 'shoubra', 'system_id', 'thanaweya-amma',
              'grade_id', 'secondary-3', 'track_id', 'ta-science', 'whatsapp_number', '+201000000000'));
    perform set_config('pk.' || names[i], v_id::text, true);
  end loop;
  insert into public.role_grants (account_id, role, admin_level) values
    (current_setting('pk.owner')::uuid, 'thanawia_admin', 'owner');
  insert into public.centers (id, name, status, verification_status) values
    ('pk-c', 'PK Center', 'published', 'verified'), ('pk-c2', 'PK Other', 'published', 'verified');
  insert into public.branches (id, center_id, name, area_id, status, verified_on) values
    ('pk-b', 'pk-c', 'PK branch', 'shoubra', 'published', current_date),
    ('pk-b2', 'pk-c2', 'PK other branch', 'shoubra', 'published', current_date);
  insert into public.teachers (id, name, main_subject_id, status, verification_status) values
    ('pk-t', 'PK Teacher', 'physics', 'published', 'verified');
  insert into public.teacher_center_affiliations (teacher_id, center_id, status) values ('pk-t', 'pk-c', 'active');
  insert into public.role_grants (account_id, role, center_id) values
    (current_setting('pk.co')::uuid, 'center_owner', 'pk-c'),
    (current_setting('pk.co2')::uuid, 'center_owner', 'pk-c2');
  insert into public.center_agreements (center_id, reference, signed_on, effective_from, recorded_by)
  values ('pk-c', 'PK-AGREEMENT', current_date - 5, current_date - 5, current_setting('pk.owner')::uuid);
  perform set_config('pk.year', (select y.id from public.academic_years y
      where current_date + 10 between y.starts_on and y.ends_on), true);
  -- The next Monday (never today): four or five Mondays follow in a month.
  perform set_config('pk.start', (current_date + (8 - extract(isodow from current_date)::integer))::text, true);
end;
$$;

-- 1. The class: EGP 150 per session, Mondays 16:00 to 18:00.
do $$
declare
  j jsonb;
begin
  set local role authenticated;
  perform pk_test.as_user('co');
  j := pk_test.expect(public.center_save_class('pk-c', null, 'pk-t', 'pk-b', 'physics', 'Sec 3 G1', 15000,
    'per_session', array['secondary-3'], 'thanaweya-amma', 'listed', array['ta-science'],
    current_setting('pk.year'), false), 'saved', 'class');
  perform set_config('pk.class', j ->> 'offering_id', true);
  perform pk_test.expect(public.center_set_slots(current_setting('pk.class'),
    '[{"day": "monday", "start": "16:00", "end": "18:00"}]'::jsonb), 'saved', 'times');
  perform pk_test.expect(public.center_set_offering_status(current_setting('pk.class'), 'published'), 'saved', 'list');
end;
$$;

-- 2. Calculated pricing counts the lectures actually included, never four.
do $$
declare
  v_class text := current_setting('pk.class');
  v_start date := current_setting('pk.start')::date;
  j jsonb;
  n integer;
begin
  set local role authenticated;
  perform pk_test.as_user('co');
  -- One, three, four and five Mondays at EGP 150.
  for n in select unnest(array[1, 3, 4, 5]) loop
    j := pk_test.expect(public.package_preview(v_class, 'month', v_start, v_start + (n - 1) * 7, current_date, null,
      'calculated', 15000, null, null), 'preview', 'preview ' || n);
    if (j ->> 'session_count')::integer <> n or (j ->> 'total_piasters')::bigint <> 15000 * n
       or (j ->> 'discount_piasters')::bigint <> 0 or (j ->> 'class_rate_total_piasters')::bigint <> 15000 * n
       or jsonb_array_length(j -> 'lectures') <> n then
      raise exception 'calculated price of % lectures: %', n, j;
    end if;
  end loop;
  -- A month with five Mondays is not "four lectures".
  j := public.package_preview(v_class, 'month', v_start, v_start + 28, current_date, null, 'calculated', 15000, null, null);
  if (j ->> 'total_piasters')::bigint <> 75000 then raise exception 'five lectures: %', j; end if;
  -- Fixed: the organizer's number, and the discount against the lectures it includes.
  j := pk_test.expect(public.package_preview(v_class, 'month', v_start, v_start + 14, current_date, null,
    'fixed', 15000, 40000, null), 'preview', 'fixed');
  if (j ->> 'total_piasters')::bigint <> 40000 or (j ->> 'list_price_piasters')::bigint <> 45000
     or (j ->> 'discount_piasters')::bigint <> 5000 or (j ->> 'session_count')::integer <> 3 then
    raise exception 'fixed price: %', j;
  end if;
  -- A fixed price is never inferred, and a calculated one needs a session price.
  perform pk_test.expect(public.package_preview(v_class, 'month', v_start, v_start + 14, current_date, null,
    'fixed', null, null, null), 'invalid_price', 'fixed without a price');
  perform pk_test.expect(public.package_preview(v_class, 'month', v_start, v_start + 14, current_date, null,
    'calculated', null, null, null), 'invalid_price', 'calculated without a session price');
  perform pk_test.expect(public.package_preview(v_class, 'month', v_start, v_start + 14, current_date, null,
    'free', 1, 1, null), 'invalid_pricing', 'unknown pricing');
  -- Dates and types.
  perform pk_test.expect(public.package_preview(v_class, 'month', v_start, v_start + 40, current_date, null,
    'calculated', 15000, null, null), 'month_too_long', 'a month cannot last 41 days');
  perform pk_test.expect(public.package_preview(v_class, 'term', v_start, v_start + 40, current_date, null,
    'calculated', 15000, null, null), 'academic_year_required', 'a term needs its year');
  perform pk_test.expect(public.package_preview(v_class, 'year', v_start, v_start + 40, current_date, null,
    'calculated', 15000, null, 'no-such-year'), 'academic_year_not_found', 'unknown year');
  perform pk_test.expect(public.package_preview(v_class, 'term',
    (select y.ends_on - 6 from public.academic_years y where y.id = current_setting('pk.year')),
    (select y.ends_on + 20 from public.academic_years y where y.id = current_setting('pk.year')),
    current_date, null, 'calculated', 15000, null, current_setting('pk.year')),
    'outside_academic_year', 'dates inside the academic year');
  perform pk_test.expect(public.package_preview(v_class, 'week', v_start, v_start + 6, current_date, null,
    'calculated', 15000, null, null), 'invalid_kind', 'unknown type');
  perform pk_test.expect(public.package_preview(v_class, 'month', v_start + 3, v_start + 5, current_date, null,
    'calculated', 15000, null, null), 'no_sessions', 'no Monday in the range');
  perform pk_test.expect(public.package_preview(v_class, 'month', v_start, v_start + 14, current_date,
    v_start + 8, 'calculated', 15000, null, null), 'invalid_dates', 'closing after the first lecture');
  -- Who may preview.
  perform pk_test.as_user('co2');
  perform pk_test.expect(public.package_preview(v_class, 'month', v_start, v_start + 14, current_date, null,
    'calculated', 15000, null, null), 'not_found', 'another center');
  perform pk_test.as_user('s1');
  perform pk_test.expect(public.package_preview(v_class, 'month', v_start, v_start + 14, current_date, null,
    'calculated', 15000, null, null), 'not_found', 'a student');
  reset role;
  set local role anon;
  if pk_test.state_of($q$select public.package_preview('x','month',current_date,current_date,current_date,null,'fixed',1,1,null)$q$)
       <> '42501'
     or pk_test.state_of($q$select public.center_save_package('x',null,'month','x',current_date,current_date,current_date,null,'fixed',1,1,1,true,null)$q$)
       <> '42501'
     or pk_test.state_of($q$select public.class_packages('x')$q$) <> '42501' then
    raise exception 'a visitor reaches the package functions';
  end if;
end;
$$;

-- 3. Saving: the server owns the price; singles, a month and a fixed offer share lectures.
do $$
declare
  v_class text := current_setting('pk.class');
  v_start date := current_setting('pk.start')::date;
  j jsonb;
  v_month text;
begin
  set local role authenticated;
  perform pk_test.as_user('co2');
  perform pk_test.expect(public.center_save_package(v_class, null, 'month', 'December', v_start, v_start + 14,
    current_date, null, 'calculated', 15000, null, 2), 'not_found', 'another center saves');
  perform pk_test.as_user('co');
  -- A calculated month of three Mondays: EGP 450, capacity two seats per lecture.
  j := pk_test.expect(public.center_save_package(v_class, null, 'month', 'December', v_start, v_start + 14,
    current_date, null, 'calculated', 15000, null, 2), 'saved', 'calculated month');
  v_month := j ->> 'period_id';
  perform set_config('pk.month', v_month, true);
  -- A fixed offer over the same lectures: EGP 400 for the three.
  j := pk_test.expect(public.center_save_package(v_class, null, 'month', 'December offer', v_start, v_start + 14,
    current_date, null, 'fixed', 15000, 40000, 2), 'saved', 'fixed month');
  perform set_config('pk.fixed', j ->> 'period_id', true);
  -- Single sessions for the first two Mondays only.
  j := pk_test.expect(public.center_save_package(v_class, null, 'lecture', null, v_start, v_start + 7,
    current_date, null, 'calculated', 15000, null, 2), 'saved', 'singles');
  if (j ->> 'created')::integer <> 2 or jsonb_array_length(j -> 'period_ids') <> 2 then
    raise exception 'singles: %', j;
  end if;
  perform set_config('pk.single1', j -> 'period_ids' ->> 0, true);
  perform set_config('pk.single2', j -> 'period_ids' ->> 1, true);
  perform pk_test.expect(public.center_save_package(v_class, null, 'lecture', null, v_start, v_start + 7,
    current_date, null, 'calculated', 15000, null, 2), 'already_offered', 'the same singles again');
  reset role;

  if (select price_piasters from public.booking_periods where id = v_month) <> 45000 then
    raise exception 'the calculated month costs %', (select price_piasters from public.booking_periods where id = v_month);
  end if;
  if (select price_piasters from public.booking_periods where id = current_setting('pk.single1')) <> 15000
     or (select kind from public.booking_periods where id = current_setting('pk.single1')) <> 'lecture' then
    raise exception 'a single session is not one lecture at EGP 150';
  end if;
  if (select price_piasters from public.booking_periods where id = current_setting('pk.fixed')) <> 40000
     or (select pricing_model from public.booking_periods where id = current_setting('pk.fixed')) <> 'fixed' then
    raise exception 'the fixed offer was recalculated';
  end if;
  if (select seats from public.class_capacity where offering_id = v_class) <> 2
     or public.lecture_capacity(v_class) <> 2 then
    raise exception 'the class capacity is not 2';
  end if;
  -- The server decides: a client-side or hand-written price cannot differ.
  update public.booking_periods set price_piasters = 1 where id = v_month;
  if (select price_piasters from public.booking_periods where id = v_month) <> 45000 then
    raise exception 'a calculated price was overwritten';
  end if;
  if pk_test.state_of($q$insert into public.booking_periods (offering_id, kind, label, starts_on, ends_on, opens_on,
        price_piasters, quota, pricing_model) values ('x', 'month', 'x', current_date, current_date, current_date, 1, 1, 'calculated')$q$)
       not in ('23502', '23514') then
    raise exception 'a calculated period without a session price was accepted';
  end if;
  if pk_test.state_of($q$insert into public.booking_periods (offering_id, kind, label, starts_on, ends_on, opens_on,
        price_piasters, quota) values ('x', 'term', 'x', current_date, current_date, current_date, 1, 1)$q$) <> '23514' then
    raise exception 'a term without an academic year was accepted';
  end if;

  -- What the dashboards read.
  set local role authenticated;
  perform pk_test.as_user('co');
  j := pk_test.expect(public.class_packages(v_class), 'packages', 'packages');
  if (j ->> 'capacity')::integer <> 2 or (j ->> 'class_rate_piasters')::integer <> 15000
     or jsonb_array_length(j -> 'packages') <> 4 or (j ->> 'weekly_times')::integer <> 1 then
    raise exception 'class packages: %', j;
  end if;
  if (select p ->> 'session_count' from jsonb_array_elements(j -> 'packages') p where p ->> 'id' = v_month) <> '3'
     or (select p ->> 'class_rate_total_piasters' from jsonb_array_elements(j -> 'packages') p where p ->> 'id' = v_month)
        <> '45000' then
    raise exception 'package facts: %', j;
  end if;
  perform pk_test.as_user('co2');
  perform pk_test.expect(public.class_packages(v_class), 'not_found', 'another center reads');
  reset role;
end;
$$;

-- 4. A term and a year need their academic year; the dates stay inside it.
do $$
declare
  v_class text := current_setting('pk.class');
  v_start date := current_setting('pk.start')::date;
  v_end date := least(current_setting('pk.start')::date + 90,
                      (select y.ends_on from public.academic_years y where y.id = current_setting('pk.year')));
  j jsonb;
begin
  set local role authenticated;
  perform pk_test.as_user('co');
  perform pk_test.expect(public.center_save_package(v_class, null, 'term', 'First term', v_start, v_end,
    current_date, null, 'calculated', 15000, null, 2), 'academic_year_required', 'term without a year');
  j := pk_test.expect(public.center_save_package(v_class, null, 'term', 'First term', v_start, v_end,
    current_date, null, 'calculated', 15000, null, 2, true, current_setting('pk.year')), 'saved', 'term');
  perform set_config('pk.term', j ->> 'period_id', true);
  j := pk_test.expect(public.center_save_package(v_class, null, 'year', 'Full year', v_start, v_end,
    current_date, null, 'fixed', 15000, 200000, 2, true, current_setting('pk.year')), 'saved', 'year');
  perform set_config('pk.year_package', j ->> 'period_id', true);
  reset role;
  if (select p.price_piasters from public.booking_periods p where p.id = current_setting('pk.term'))
       <> 15000 * (select count(*) from public.period_sessions s where s.period_id = current_setting('pk.term')) then
    raise exception 'the term price is not session price x lectures';
  end if;
  if (select count(*) from public.period_sessions s where s.period_id = current_setting('pk.year_package')) < 2 then
    raise exception 'the year has no schedule';
  end if;
end;
$$;

-- 5. Switching the class on (the owner's real path): nothing opens by itself.
do $$
declare
  v_class text := current_setting('pk.class');
begin
  update public.platform_flags set real_bookings_enabled = true;
  set local role authenticated;
  perform pk_test.as_user('co');
  perform pk_test.expect(public.center_set_booking_settings(v_class, true, false), 'saved', 'organizer on');
  perform pk_test.as_user('owner');
  perform pk_test.expect(public.admin_set_class_booking(v_class, 'open', 'Agreed with the center'), 'saved', 'open');
  reset role;
end;
$$;

-- 6. One seat count per lecture, whichever package it came through.
do $$
declare
  v_start date := current_setting('pk.start')::date;
  j jsonb;
begin
  -- Capacity 2: every package has its seats.
  if pk_test.seats(current_setting('pk.month')) <> 'available:2'
     or pk_test.seats(current_setting('pk.single1')) <> 'available:2' then
    raise exception 'before any booking: % / %', pk_test.seats(current_setting('pk.month')),
      pk_test.seats(current_setting('pk.single1'));
  end if;
  set local role authenticated;
  -- s1 takes the first lecture alone; the monthly package shares that lecture.
  perform pk_test.as_user('s1');
  j := pk_test.expect(public.request_booking(current_setting('pk.single1'), 'pk-s1-single1'), 'requested', 's1 single');
  perform set_config('pk.b1', j ->> 'booking_id', true);
  reset role;
  if pk_test.seats(current_setting('pk.single1')) <> 'available:1'
     or pk_test.seats(current_setting('pk.month')) <> 'available:1'
     or pk_test.seats(current_setting('pk.fixed')) <> 'available:1'
     or pk_test.seats(current_setting('pk.single2')) <> 'available:2' then
    raise exception 'after one single: % % % %', pk_test.seats(current_setting('pk.single1')),
      pk_test.seats(current_setting('pk.month')), pk_test.seats(current_setting('pk.fixed')),
      pk_test.seats(current_setting('pk.single2'));
  end if;
  -- s2 takes the whole month: the first lecture is now full for everyone.
  set local role authenticated;
  perform pk_test.as_user('s2');
  j := pk_test.expect(public.request_booking(current_setting('pk.month'), 'pk-s2-month'), 'requested', 's2 month');
  perform set_config('pk.b2', j ->> 'booking_id', true);
  reset role;
  if pk_test.seats(current_setting('pk.single1')) <> 'no_seats:0'
     or pk_test.seats(current_setting('pk.fixed')) <> 'no_seats:0'
     or pk_test.seats(current_setting('pk.month')) <> 'no_seats:0'
     or pk_test.seats(current_setting('pk.single2')) <> 'available:1'
     or pk_test.seats(current_setting('pk.term')) <> 'no_seats:0' then
    raise exception 'after the month: % % % % %', pk_test.seats(current_setting('pk.single1')),
      pk_test.seats(current_setting('pk.fixed')), pk_test.seats(current_setting('pk.month')),
      pk_test.seats(current_setting('pk.single2')), pk_test.seats(current_setting('pk.term'));
  end if;
  -- The agreed terms were written down at the request.
  if (select (b.agreed_price_piasters, b.agreed_session_count, b.agreed_kind, b.agreed_pricing_model)::text
        from public.bookings b where b.id = current_setting('pk.b2')::uuid) <> '(45000,3,month,calculated)'
     or (select b.agreed_price_piasters from public.bookings b where b.id = current_setting('pk.b1')::uuid) <> 15000 then
    raise exception 'agreed terms: %', (select to_jsonb(b) from public.bookings b where b.id = current_setting('pk.b2')::uuid);
  end if;

  -- All or nothing: s3 asks for the fixed offer; its first lecture is full although
  -- the other two have seats, so nothing at all is reserved.
  set local role authenticated;
  perform pk_test.as_user('s3');
  perform pk_test.expect(public.request_booking(current_setting('pk.fixed'), 'pk-s3-fixed'), 'no_seats', 's3 package');
  reset role;
  if pk_test.count_of($q$select count(*) from public.bookings where student_id = current_setting('pk.s3')::uuid$q$) <> 0
     or pk_test.seats(current_setting('pk.single2')) <> 'available:1' then
    raise exception 'a refused package left a partial reservation';
  end if;

  -- Never two entitlements to one lecture.
  set local role authenticated;
  perform pk_test.as_user('s1');
  perform pk_test.expect(public.request_booking(current_setting('pk.month'), 'pk-s1-month'), 'overlapping', 's1 month over own lecture');
  perform pk_test.as_user('s2');
  perform pk_test.expect(public.request_booking(current_setting('pk.single2'), 'pk-s2-single2'), 'overlapping', 's2 single inside own month');
  -- The same request again is the same answer, not a second booking.
  perform pk_test.as_user('s1');
  j := pk_test.expect(public.request_booking(current_setting('pk.single1'), 'pk-s1-single1'), 'requested', 'replay');
  if not (j ->> 'replayed')::boolean or j ->> 'booking_id' <> current_setting('pk.b1') then
    raise exception 'the replay made a new booking: %', j;
  end if;
  perform pk_test.expect(public.request_booking(current_setting('pk.single1'), 'pk-s1-again'), 'already_booked', 'a second key, same package');
  -- s1 may take the second lecture: a different lecture, not covered by anything it holds.
  j := pk_test.expect(public.request_booking(current_setting('pk.single2'), 'pk-s1-single2'), 'requested', 's1 second single');
  perform pk_test.expect(public.cancel_booking((j ->> 'booking_id')::uuid), 'canceled', 's1 withdraws the second single');
  reset role;
end;
$$;

-- 7. The reviewed terms are checked again when the request is made.
do $$
declare
  j jsonb;
begin
  set local role authenticated;
  perform pk_test.as_user('s3');
  j := public.booking_quote(current_setting('pk.single2'));
  if j ->> 'outcome' <> 'quote' or (j ->> 'total_piasters')::integer <> 15000 or (j ->> 'session_count')::integer <> 1
     or (j ->> 'list_price_piasters')::bigint <> 15000 or jsonb_array_length(j -> 'sessions') <> 1
     or j ->> 'pricing_model' <> 'calculated' or j ->> 'availability' <> 'available'
     or (j ->> 'hold_hours')::integer <> 48 or (j ->> 'seats_left')::integer <> 1 then
    raise exception 'quote: %', j;
  end if;
  j := public.booking_quote(current_setting('pk.month'));
  if (j ->> 'total_piasters')::integer <> 45000 or (j ->> 'session_count')::integer <> 3 or j ->> 'availability' <> 'no_seats' then
    raise exception 'month quote: %', j;
  end if;
  perform pk_test.expect(public.booking_quote('missing'), 'period_not_found', 'unknown package');
  j := pk_test.expect(public.request_booking(current_setting('pk.single2'), 'pk-s3-stale', 14999, 1), 'terms_changed', 'stale price');
  if (j ->> 'price_piasters')::integer <> 15000 or (j ->> 'session_count')::integer <> 1 then
    raise exception 'terms_changed says: %', j;
  end if;
  perform pk_test.expect(public.request_booking(current_setting('pk.single2'), 'pk-s3-stale2', 15000, 2), 'terms_changed', 'stale count');
  j := pk_test.expect(public.request_booking(current_setting('pk.single2'), 'pk-s3-ok', 15000, 1), 'requested', 'reviewed terms');
  perform set_config('pk.b3', j ->> 'booking_id', true);
  reset role;
  set local role anon;
  if pk_test.state_of($q$select public.booking_quote('x')$q$) <> '42501' then
    raise exception 'a visitor can ask for a quote';
  end if;
  reset role;
end;
$$;

-- 8. Holds that run out and cancellations give their seats back, at every lecture.
do $$
declare
  j jsonb;
begin
  -- s3's request (second lecture) and s2's month take its two seats.
  if pk_test.seats(current_setting('pk.single2')) <> 'no_seats:0' then
    raise exception 'second lecture: %', pk_test.seats(current_setting('pk.single2'));
  end if;
  -- Its hold runs out: the seat is free again without anyone touching it.
  update public.bookings set hold_ends_at = now() - interval '1 minute' where id = current_setting('pk.b3')::uuid;
  if pk_test.seats(current_setting('pk.single2')) <> 'available:1' then
    raise exception 'an expired hold still holds a seat: %', pk_test.seats(current_setting('pk.single2'));
  end if;
  -- The center confirms s1's first single and s2's month; seats stay counted.
  set local role authenticated;
  perform pk_test.as_user('co');
  perform pk_test.expect(public.decide_booking(current_setting('pk.b1')::uuid, true), 'decided', 'confirm single');
  perform pk_test.expect(public.decide_booking(current_setting('pk.b2')::uuid, true), 'decided', 'confirm month');
  reset role;
  if pk_test.seats(current_setting('pk.single1')) <> 'no_seats:0' then
    raise exception 'confirmed bookings stopped counting';
  end if;
  -- s1 cancels the confirmed first single before its deadline: the lecture has one seat again.
  set local role authenticated;
  perform pk_test.as_user('s1');
  perform pk_test.expect(public.cancel_booking(current_setting('pk.b1')::uuid), 'canceled', 'cancel single');
  reset role;
  if pk_test.seats(current_setting('pk.single1')) <> 'available:1'
     or pk_test.seats(current_setting('pk.fixed')) <> 'available:1' then
    raise exception 'a cancelled single did not release its lecture: % %', pk_test.seats(current_setting('pk.single1')),
      pk_test.seats(current_setting('pk.fixed'));
  end if;
end;
$$;

-- 9. Agreed terms stay agreed.
do $$
declare
  v_class text := current_setting('pk.class');
  v_start date := current_setting('pk.start')::date;
  j jsonb;
begin
  -- A package with a seat held cannot be repriced.
  set local role authenticated;
  perform pk_test.as_user('co');
  perform pk_test.expect(public.center_save_package(v_class, current_setting('pk.month'), 'month', 'December', v_start,
    v_start + 14, current_date, null, 'calculated', 16000, null, 2), 'price_committed', 'repricing a sold month');
  perform pk_test.expect(public.center_save_package(v_class, current_setting('pk.month'), 'month', 'December', v_start,
    v_start + 21, current_date, null, 'calculated', 15000, null, 2), 'dates_committed', 'moving a sold month');
  -- Seats cannot fall below what is already committed at any lecture.
  perform pk_test.as_user('s1');
  j := pk_test.expect(public.request_booking(current_setting('pk.single1'), 'pk-s1-s9'), 'requested', 's1 takes lecture one again');
  perform pk_test.as_user('co');
  j := pk_test.expect(public.center_save_package(v_class, current_setting('pk.month'), 'month', 'December', v_start,
    v_start + 14, current_date, null, 'calculated', 15000, null, 1), 'capacity_below_used', 'capacity below the fullest lecture');
  if (j ->> 'used')::integer <> 2 then raise exception 'used: %', j; end if;
  perform pk_test.as_user('s1');
  perform pk_test.expect(public.cancel_booking((select b.id from public.bookings b
    where b.student_id = current_setting('pk.s1')::uuid and b.status = 'pending'
      and b.period_id = current_setting('pk.single1'))), 'canceled', 's1 withdraws');
  perform pk_test.as_user('co');
  -- Renaming and closing the package are fine.
  perform pk_test.expect(public.center_save_package(v_class, current_setting('pk.month'), 'month', 'December (new name)', v_start,
    v_start + 14, current_date, null, 'calculated', 15000, null, 2, false), 'saved', 'rename and close');
  perform pk_test.expect(public.center_save_package(v_class, current_setting('pk.month'), 'month', 'December (new name)', v_start,
    v_start + 14, current_date, null, 'calculated', 15000, null, 2, true), 'saved', 'reopen');
  reset role;
  -- The class's own rate changing later does not touch the package or the booking.
  update public.offerings set price_piasters = 20000 where id = v_class;
  if (select price_piasters from public.booking_periods where id = current_setting('pk.month')) <> 45000
     or (select agreed_price_piasters from public.bookings where id = current_setting('pk.b2')::uuid) <> 45000 then
    raise exception 'a rate change repriced something';
  end if;
  if pk_test.state_of($q$update public.bookings set agreed_price_piasters = 1 where id = current_setting('pk.b2')::uuid$q$)
       <> '23514' then
    raise exception 'the agreed price of a booking can be rewritten';
  end if;
end;
$$;

-- 10. A moved or cancelled lecture changes every package that includes it.
do $$
declare
  v_start date := current_setting('pk.start')::date;
  v_third date := current_setting('pk.start')::date + 14;
  j jsonb;
begin
  set local role authenticated;
  perform pk_test.as_user('co');
  -- The second lecture is the only lecture of a single-session package.
  perform pk_test.expect(public.center_reschedule_session(current_setting('pk.month'), v_start + 7, '16:00', null, null, null,
    'The teacher is away'), 'last_lecture', 'cancelling the only lecture of a package');
  -- Moving it changes the month, the offer, the term, the year and the single.
  j := pk_test.expect(public.center_reschedule_session(current_setting('pk.month'), v_start + 7, '16:00', v_start + 8, '17:00', '19:00',
    'Moved by one day'), 'moved', 'move');
  if (j ->> 'packages_changed')::integer < 5 then raise exception 'moved in only % packages', j ->> 'packages_changed'; end if;
  reset role;
  if exists (select 1 from public.period_sessions s where s.session_date = v_start + 7 and s.start_time = '16:00'
               and s.period_id in (select id from public.booking_periods where offering_id = current_setting('pk.class'))) then
    raise exception 'the old lecture stayed in a package';
  end if;
  if (select count(*) from public.session_changes c where c.old_date = v_start + 7) < 5 then
    raise exception 'students of some packages were not told';
  end if;
  -- A package whose lecture would clash with another lecture of the class is refused.
  set local role authenticated;
  perform pk_test.as_user('co');
  perform pk_test.expect(public.center_reschedule_session(current_setting('pk.month'), v_start + 8, '17:00', v_start, '16:00', '18:00',
    'Onto the first lecture'), 'session_exists', 'moving onto another lecture');
  -- A lecture only the longer packages include can be cancelled: their calculated price follows.
  j := pk_test.expect(public.center_reschedule_session(current_setting('pk.month'), v_third, '16:00', null, null, null,
    'Holiday'), 'canceled', 'cancel the third lecture');
  reset role;
  if (select price_piasters from public.booking_periods where id = current_setting('pk.month')) <> 30000
     or (select price_piasters from public.booking_periods where id = current_setting('pk.fixed')) <> 40000 then
    raise exception 'after the cancellation: calculated %, fixed %',
      (select price_piasters from public.booking_periods where id = current_setting('pk.month')),
      (select price_piasters from public.booking_periods where id = current_setting('pk.fixed'));
  end if;
  -- ...but the person who booked the month keeps the terms they agreed.
  if (select agreed_price_piasters from public.bookings where id = current_setting('pk.b2')::uuid) <> 45000
     or (select agreed_session_count from public.bookings where id = current_setting('pk.b2')::uuid) <> 3 then
    raise exception 'a cancelled lecture rewrote an agreed booking';
  end if;
end;
$$;

-- 11. A confirmed booking gives exactly the lectures of its package: tickets and check-in.
do $$
declare
  v_start date := current_setting('pk.start')::date;
  j jsonb;
  n integer;
begin
  -- s2 holds the month (now two lectures, the first and the moved second).
  set local role authenticated;
  perform pk_test.as_user('s2');
  j := public.my_tickets(v_start, v_start + 30);
  if j ->> 'outcome' <> 'tickets' or jsonb_array_length(j -> 'rows') <> 2 then
    raise exception 's2 tickets: %', j;
  end if;
  -- s1's confirmed single was cancelled; its second single is only pending: no ticket.
  perform pk_test.as_user('s1');
  j := public.my_tickets(v_start, v_start + 30);
  if jsonb_array_length(j -> 'rows') <> 0 then raise exception 's1 tickets: %', j; end if;
  reset role;
  -- A confirmed single gives that lecture and no other.
  set local role authenticated;
  perform pk_test.as_user('s1');
  j := pk_test.expect(public.request_booking(current_setting('pk.single2'), 'pk-s1-single2-again'), 'requested', 's1 second single again');
  perform set_config('pk.b1b', j ->> 'booking_id', true);
  perform pk_test.as_user('co');
  perform pk_test.expect(public.decide_booking(current_setting('pk.b1b')::uuid, true), 'decided', 'confirm second single');
  reset role;
  set local role authenticated;
  perform pk_test.as_user('s1');
  j := public.my_tickets(v_start, v_start + 30);
  if jsonb_array_length(j -> 'rows') <> 1 or j -> 'rows' -> 0 ->> 'date' <> (v_start + 8)::text then
    raise exception 's1 single ticket: %', j;
  end if;
  reset role;
  -- Attendance for a lecture the booking does not include is refused.
  if public.attendance_block_reason('pk-c', current_setting('pk.b1b')::uuid, v_start, '16:00') <> 'session_not_found'
     or public.attendance_block_reason('pk-c', current_setting('pk.b1b')::uuid, v_start + 8, '17:00') is not null then
    raise exception 'check-in entitlement is wrong for a single';
  end if;
  if (public.ticket_check_in('pk-c', current_setting('pk.b1b')::uuid, v_start, '16:00', 'code',
        current_setting('pk.co')::uuid, 'center_owner') ->> 'reason') <> 'session_not_found' then
    raise exception 'a lecture outside the booking could be checked in';
  end if;
  -- The month entitles the first lecture and the moved one.
  if public.attendance_block_reason('pk-c', current_setting('pk.b2')::uuid, v_start, '16:00') is not null
     or public.attendance_block_reason('pk-c', current_setting('pk.b2')::uuid, v_start + 8, '17:00') is not null
     or public.attendance_block_reason('pk-c', current_setting('pk.b2')::uuid, v_start + 14, '16:00') <> 'session_not_found' then
    raise exception 'check-in entitlement is wrong for the month';
  end if;
  -- A class delivered online has no QR entitlement at all.
  insert into public.class_details (offering_id, hosting, delivery_mode)
  values (current_setting('pk.class'), 'center', 'online')
  on conflict (offering_id) do update set delivery_mode = 'online';
  if public.attendance_block_reason('pk-c', current_setting('pk.b2')::uuid, v_start, '16:00') <> 'online_class' then
    raise exception 'an online class got a check-in entitlement';
  end if;
  set local role authenticated;
  perform pk_test.as_user('s2');
  if jsonb_array_length(public.my_tickets(v_start, v_start + 30) -> 'rows') <> 0 then
    raise exception 'an online class listed tickets';
  end if;
  reset role;
  update public.class_details set delivery_mode = 'in_person' where offering_id = current_setting('pk.class');
end;
$$;

-- 12. A booking that a center cancels frees every lecture it held.
do $$
begin
  set local role authenticated;
  perform pk_test.as_user('co');
  perform pk_test.expect(public.cancel_booking_by_center(current_setting('pk.b2')::uuid, 'The student moved away'),
                         'canceled', 'center cancels the month');
  reset role;
  if pk_test.seats(current_setting('pk.month')) <> 'available:2'
     and pk_test.seats(current_setting('pk.month')) <> 'available:1' then
    raise exception 'after the center cancels: %', pk_test.seats(current_setting('pk.month'));
  end if;
end;
$$;

-- 13. The older save-period functions still work and keep seats consistent.
do $$
declare
  j jsonb;
  v_class2 text;
  v_start date := current_setting('pk.start')::date;
begin
  set local role authenticated;
  perform pk_test.as_user('co');
  j := pk_test.expect(public.center_save_class('pk-c', null, 'pk-t', 'pk-b', 'physics', 'Sec 3 G2', 12000,
    'per_session', array['secondary-3'], 'thanaweya-amma', 'listed', array['ta-science'],
    current_setting('pk.year'), false), 'saved', 'second class');
  v_class2 := j ->> 'offering_id';
  perform pk_test.expect(public.center_set_slots(v_class2,
    '[{"day": "tuesday", "start": "16:00", "end": "18:00"}]'::jsonb), 'saved', 'times 2');
  j := pk_test.expect(public.center_save_period(v_class2, null, 'month', 'Older way', v_start, v_start + 20,
    current_date, 99000, 5, true), 'saved', 'older function');
  reset role;
  if public.lecture_capacity(v_class2) <> 5 then raise exception 'the older quota is not the class capacity'; end if;
  if (select pricing_model from public.booking_periods where id = j ->> 'period_id') <> 'fixed'
     or (select price_piasters from public.booking_periods where id = j ->> 'period_id') <> 99000 then
    raise exception 'an older period is not a fixed package';
  end if;
end;
$$;

-- 14. Calculated prices follow the lectures even when written by the engine's own helpers.
do $$
declare
  v_class text := current_setting('pk.class');
  v_start date := current_setting('pk.start')::date;
  v_id text;
begin
  insert into public.booking_periods (offering_id, kind, label, starts_on, ends_on, opens_on, price_piasters, quota,
                                      pricing_model, session_price_piasters)
  values (v_class, 'month', 'Engine check', v_start + 60, v_start + 80, current_date, 0, 2, 'calculated', 15000)
  returning id into v_id;
  if (select price_piasters from public.booking_periods where id = v_id) <> 0 then raise exception 'priced before lectures'; end if;
  insert into public.period_sessions (period_id, session_date, start_time, end_time) values
    (v_id, v_start + 63, '16:00', '18:00'), (v_id, v_start + 70, '16:00', '18:00');
  if (select price_piasters from public.booking_periods where id = v_id) <> 30000 then
    raise exception 'two lectures cost %', (select price_piasters from public.booking_periods where id = v_id);
  end if;
  insert into public.period_sessions (period_id, session_date, start_time, end_time) values (v_id, v_start + 77, '16:00', '18:00');
  if (select price_piasters from public.booking_periods where id = v_id) <> 45000 then raise exception 'three lectures'; end if;
  delete from public.period_sessions where period_id = v_id and session_date = v_start + 77;
  if (select price_piasters from public.booking_periods where id = v_id) <> 30000 then raise exception 'back to two'; end if;
end;
$$;

do $$ begin raise notice 'booking package tests passed'; end $$;

rollback;
