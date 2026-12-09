-- TEST SUPPORT FOR THE LOCAL TEST DATABASE ONLY. Never a migration, never on a
-- hosted project. Applied by run_sql.py after the migrations.
--
-- 1. A movable server clock: public.app_now() adds the setting
--    thanawia.clock_offset; PostgREST's pre-request hook (configured only in the
--    local postgrest.conf) copies it from test_support.clock on every request.
-- 2. new_contract_scenario(): a fresh, isolated set of synthetic records for one
--    run of the shared repository contract (its own center, groups, periods, a
--    student and a center operator), relative to the moved clock.
-- 3. The contract's "staff and time" operations that have no app equivalent
--    (taking seats as other students, ageing a quota, closing the window).
-- Everything except pre_request is executable by service_role only.

create schema test_support;
grant usage on schema test_support to anon, authenticated, service_role;

create table test_support.clock (
  id integer primary key default 1 check (id = 1),
  offset_seconds bigint not null default 0
);
insert into test_support.clock values (1, 0);

create function test_support.pre_request()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform set_config('thanawia.clock_offset',
    (select offset_seconds from test_support.clock where id = 1) || ' seconds', true);
end;
$$;
grant execute on function test_support.pre_request() to anon, authenticated, service_role;

create function test_support.advance(p_seconds bigint)
returns bigint
language sql
security definer
set search_path = ''
as $$
  update test_support.clock set offset_seconds = offset_seconds + p_seconds where id = 1
  returning offset_seconds
$$;

create function test_support.reset_clock()
returns void
language sql
security definer
set search_path = ''
as $$ update test_support.clock set offset_seconds = 0 where id = 1 $$;

-- A user with a complete profile (the sign-up trigger needs the details).
create function test_support.new_user(p_email text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  id uuid := gen_random_uuid();
begin
  insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data)
  values (id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', p_email,
    jsonb_build_object('first_name', 'Contract', 'second_name', 'Test', 'last_name', 'Person',
      'date_of_birth', (current_date - interval '16 years')::date::text,
      'area_id', 'shoubra', 'system_id', 'thanaweya-amma', 'grade_id', 'secondary-3',
      'track_id', 'ta-science'));
  return id;
end;
$$;

create function test_support.add_period(
  p_id text, p_offering text, p_starts date, p_ends date, p_opens date,
  p_quota integer, p_confirmed date, p_demo boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.booking_periods (id, offering_id, kind, label, starts_on, ends_on, opens_on,
                                      price_piasters, quota, quota_confirmed_on, is_demo)
  values (p_id, p_offering, 'month', 'Period ' || to_char(p_starts, 'DD Mon'), p_starts, p_ends,
          p_opens, 80000, p_quota, p_confirmed, p_demo);
  insert into public.period_sessions (period_id, session_date, start_time, end_time)
  select p_id, d::date, '18:00', '19:30'
    from generate_series(p_starts, p_ends, interval '7 days') d;
end;
$$;

create function test_support.new_contract_scenario()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  x text := 'ct' || substr(md5(gen_random_uuid()::text), 1, 8);
  today date;
  student uuid;
  operator uuid;
  year_id text;
begin
  perform test_support.reset_clock();
  today := public.cairo_today(now());
  student := test_support.new_user(x || '-student@example.test');
  operator := test_support.new_user(x || '-operator@example.test');

  select id into year_id from public.academic_years where today between starts_on and ends_on;
  if year_id is null then
    insert into public.academic_years (id, label, starts_on, ends_on)
    values (x || '-year', 'Contract year', today - 30, today + 300);
    year_id := x || '-year';
  end if;

  insert into public.centers (id, name, status, is_demo) values (x || '-center', 'Contract Center', 'published', true);
  insert into public.branches (id, center_id, name, area_id, status, verified_on, is_demo)
  values (x || '-branch', x || '-center', 'Main', 'shoubra', 'published', today, true);
  insert into public.teachers (id, name, main_subject_id, status, is_demo)
  values (x || '-teacher', 'Contract Teacher', 'physics', 'published', true),
         -- Real and demo never mix (migration 29): the real group has a real teacher.
         (x || '-real-teacher', 'Contract Real Teacher', 'physics', 'published', false);
  insert into public.teacher_center_affiliations (teacher_id, center_id, status)
  values (x || '-teacher', x || '-center', 'active');
  insert into public.offerings (id, teacher_id, branch_id, subject_id, status, verified_on, is_demo) values
    (x || '-main', x || '-teacher', x || '-branch', 'physics', 'published', today, true),
    (x || '-last', x || '-teacher', x || '-branch', 'physics', 'published', today, true),
    (x || '-stale', x || '-teacher', x || '-branch', 'physics', 'published', today, true),
    (x || '-online', x || '-teacher', null, 'physics', 'published', today, true),
    (x || '-closed', x || '-real-teacher', null, 'physics', 'published', today, false);
  insert into public.offering_grades (offering_id, grade_id)
  select o, 'secondary-3' from unnest(array[x || '-main', x || '-last', x || '-stale', x || '-online', x || '-closed']) o;
  insert into public.group_booking_settings (offering_id, bookings_enabled, requires_registration, agreement_reference, is_demo) values
    (x || '-main', true, true, null, true),
    (x || '-last', true, true, null, true),
    (x || '-stale', true, true, null, true),
    (x || '-online', true, false, null, true),
    -- A real (non-demo) group: closed. It cannot be opened without a verified
    -- center, a written agreement in effect and the platform switch (migration 29).
    (x || '-closed', false, false, null, false);
  insert into public.role_grants (account_id, role, center_id) values (operator, 'center_owner', x || '-center');
  insert into public.registration_policies
    (center_id, academic_year_id, enabled, opens_on, closes_on, fee_piasters, submission_limit,
     hold_hours, cancel_notice_hours, is_demo)
  values (x || '-center', year_id, true, today - 30, today + 60, 15000, 3, 48, 24, true);

  perform test_support.add_period(x || '-p-started', x || '-main', today - 10, today + 20, today - 24, 8, today, true);
  perform test_support.add_period(x || '-p-open', x || '-main', today + 10, today + 38, today - 4, 8, today, true);
  perform test_support.add_period(x || '-p-later', x || '-main', today + 45, today + 70, today + 20, 8, today, true);
  perform test_support.add_period(x || '-p-last', x || '-last', today + 10, today + 38, today - 4, 1, today, true);
  perform test_support.add_period(x || '-p-stale', x || '-stale', today + 10, today + 38, today - 4, 6, today - 20, true);
  perform test_support.add_period(x || '-p-online', x || '-online', today + 10, today + 38, today - 4, 5, today, true);
  perform test_support.add_period(x || '-p-closed', x || '-closed', today + 10, today + 38, today - 4, 5, today, false);

  return jsonb_build_object(
    'prefix', x, 'student_id', student, 'operator_id', operator,
    'center_id', x || '-center',
    'group', x || '-main', 'open_period', x || '-p-open', 'started_period', x || '-p-started',
    'not_yet_open_period', x || '-p-later',
    'last_seat_group', x || '-last', 'last_seat_period', x || '-p-last',
    'stale_group', x || '-stale', 'stale_period', x || '-p-stale',
    'not_enabled_group', x || '-closed', 'not_enabled_period', x || '-p-closed',
    'no_registration_group', x || '-online', 'no_registration_period', x || '-p-online');
end;
$$;

-- A booking package (migration 55) of the given type, with weekly lectures starting
-- p_offset days from the server's today: calculated (price = session price x the
-- lectures, set by the server's trigger) or fixed (p_price).
create function test_support.add_package(
  p_id text, p_offering text, p_kind text, p_offset integer, p_lectures integer,
  p_model text, p_session_price integer, p_price integer)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  today date := public.cairo_today(public.app_now());
begin
  insert into public.booking_periods (id, offering_id, kind, label, starts_on, ends_on, opens_on,
                                      price_piasters, quota, quota_confirmed_on, is_demo,
                                      pricing_model, session_price_piasters)
  values (p_id, p_offering, p_kind, 'Package ' || p_id, today + p_offset,
          today + p_offset + 7 * (p_lectures - 1), today - 1, coalesce(p_price, 0), 8, today, true,
          p_model, p_session_price);
  insert into public.period_sessions (period_id, session_date, start_time, end_time)
  select p_id, (today + p_offset + 7 * g)::date, '18:00', '19:30'
    from generate_series(0, p_lectures - 1) g;
end;
$$;

create function test_support.take_seats(p_period text, p_count integer)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  i integer;
  other uuid;
begin
  for i in 1..p_count loop
    other := test_support.new_user('seat-' || gen_random_uuid() || '@example.test');
    insert into public.bookings (student_id, period_id, status, requested_at, hold_ends_at, idempotency_key, is_demo)
    values (other, p_period, 'confirmed', public.app_now(), public.app_now() + interval '1 day',
            'seat-' || gen_random_uuid(), true);
  end loop;
end;
$$;

create function test_support.set_quota_confirmed(p_period text, p_days_ago integer)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.booking_periods
     set quota_confirmed_on = public.cairo_today(public.app_now()) - p_days_ago
   where id = p_period
$$;

create function test_support.set_window_open(p_center text, p_open boolean)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.registration_policies
     set closes_on = case when p_open then public.cairo_today(public.app_now()) + 60
                          else public.cairo_today(public.app_now()) - 1 end,
         opens_on = public.cairo_today(public.app_now()) - 30
   where center_id = p_center
$$;

-- expire_holds() for one scenario only (other runs' rows are left alone).
create function test_support.expire_holds_in(p_prefix text)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  n integer;
begin
  update public.bookings
     set status = 'canceled', ended_by = 'system', expired_hold = true, decided_at = public.app_now()
   where status = 'pending' and hold_ends_at <= public.app_now() and period_id like p_prefix || '-%';
  get diagnostics n = row_count;
  return n;
end;
$$;

revoke all on all functions in schema test_support from public;
grant execute on function test_support.pre_request() to anon, authenticated, service_role;
grant execute on function test_support.advance(bigint), test_support.reset_clock(),
  test_support.new_contract_scenario(), test_support.take_seats(text, integer),
  test_support.set_quota_confirmed(text, integer), test_support.set_window_open(text, boolean),
  test_support.expire_holds_in(text),
  test_support.add_package(text, text, text, integer, integer, text, integer, integer) to service_role;
