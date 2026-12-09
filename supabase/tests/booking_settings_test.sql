-- Tests for migration 53 (the platform owner's booking settings). Everything is
-- invented, starts with "bs-" and is rolled back; the platform switch is turned
-- on only inside this transaction.
-- Look for the notice "booking settings tests passed".

begin;

create schema bs_test;
grant usage on schema bs_test to anon, authenticated;
create function bs_test.state_of(stmt text) returns text language plpgsql as $$
begin execute stmt; return '00000'; exception when others then return sqlstate; end; $$;
create function bs_test.as_user(who text, level text default 'aal2') returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('bs.' || who), 'role', 'authenticated', 'aal', level)::text, true);
end; $$;
create function bs_test.expect(j jsonb, wanted text, label text) returns jsonb language plpgsql as $$
begin
  if wanted is distinct from coalesce(j ->> 'reason', j ->> 'outcome') then
    raise exception '%: wanted %, got %', label, wanted, j;
  end if;
  return j;
end; $$;
grant execute on all functions in schema bs_test to anon, authenticated;

do $$
declare
  names text[] := array['owner', 'staff', 'co', 's1', 's2'];
  born text := (current_date - interval '16 years')::date::text;
  v_id uuid;
  i integer;
begin
  update public.platform_flags set real_bookings_enabled = false;
  for i in 1..5 loop
    v_id := gen_random_uuid();
    insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
    values (v_id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            'bs-' || names[i] || '@example.test', now(),
            jsonb_build_object('first_name', 'Bs', 'second_name', 'Test', 'last_name', initcap(names[i]),
              'date_of_birth', born, 'area_id', 'shoubra', 'system_id', 'thanaweya-amma',
              'grade_id', 'secondary-3', 'track_id', 'ta-science', 'whatsapp_number', '+201000000000'));
    perform set_config('bs.' || names[i], v_id::text, true);
  end loop;
  insert into public.role_grants (account_id, role, admin_level) values
    (current_setting('bs.owner')::uuid, 'thanawia_admin', 'owner'),
    (current_setting('bs.staff')::uuid, 'thanawia_admin', 'staff');
  insert into public.centers (id, name, status, verification_status) values
    ('bs-c', 'BS Center', 'published', 'verified');
  insert into public.branches (id, center_id, name, area_id, status, verified_on) values
    ('bs-b', 'bs-c', 'BS branch', 'shoubra', 'published', current_date);
  insert into public.teachers (id, name, main_subject_id, status, verification_status) values
    ('bs-t', 'BS Teacher', 'physics', 'published', 'verified');
  insert into public.teacher_center_affiliations (teacher_id, center_id, status) values ('bs-t', 'bs-c', 'active');
  insert into public.role_grants (account_id, role, center_id) values
    (current_setting('bs.co')::uuid, 'center_owner', 'bs-c');
  insert into public.center_agreements (center_id, reference, signed_on, effective_from, recorded_by)
  values ('bs-c', 'BS-AGREEMENT', current_date - 5, current_date - 5, current_setting('bs.owner')::uuid);
  perform set_config('bs.year', (select y.id from public.academic_years y
      where current_date + 10 between y.starts_on and y.ends_on), true);
end;
$$;

-- 1. Only a platform owner with two-step verification, and nobody by writing.
do $$
begin
  set local role anon;
  if bs_test.state_of('select public.admin_booking_settings()') <> '42501'
     or bs_test.state_of($q$select public.admin_set_real_bookings(true, 'visitor tries it', 'OPEN REAL BOOKINGS')$q$)
        <> '42501' then
    raise exception 'a visitor can call the booking settings';
  end if;
  reset role;
  set local role authenticated;
  if bs_test.state_of('update public.platform_flags set real_bookings_enabled = true') <> '42501'
     or bs_test.state_of('select * from public.platform_booking_events') <> '42501' then
    raise exception 'a client reaches the tables';
  end if;
  perform bs_test.as_user('s1');
  perform bs_test.expect(public.admin_set_real_bookings(true, 'a student tries it', 'OPEN REAL BOOKINGS'),
                         'not_found', 'student');
  perform bs_test.as_user('co');
  perform bs_test.expect(public.admin_booking_settings(), 'not_found', 'center owner');
  perform bs_test.as_user('staff');
  perform bs_test.expect(public.admin_booking_settings(), 'owner_only', 'staff reads');
  perform bs_test.expect(public.admin_set_real_bookings(true, 'staff tries it now', 'OPEN REAL BOOKINGS'),
                         'owner_only', 'staff writes');
  perform bs_test.as_user('owner', 'aal1');
  perform bs_test.expect(public.admin_set_real_bookings(true, 'password alone here', 'OPEN REAL BOOKINGS'),
                         'mfa_required', 'no second step');
  perform bs_test.as_user('owner');
  perform bs_test.expect(public.admin_set_real_bookings(true, 'short', 'OPEN REAL BOOKINGS'), 'reason_required', 'reason');
  perform bs_test.expect(public.admin_set_real_bookings(true, 'A long enough reason', null),
                         'confirmation_required', 'no words');
  perform bs_test.expect(public.admin_set_real_bookings(true, 'A long enough reason', 'open'),
                         'confirmation_required', 'wrong words');
  perform bs_test.expect(public.admin_set_real_bookings(false, 'A long enough reason'), 'no_change', 'already off');
  perform bs_test.expect(public.admin_set_real_bookings(null, 'A long enough reason'), 'invalid_action', 'null');
  if (public.admin_booking_settings() ->> 'enabled')::boolean then raise exception 'it was switched on'; end if;
end;
$$;

-- 2. A real class before the switch: nothing can be opened.
do $$
declare
  j jsonb;
begin
  set local role authenticated;
  perform bs_test.as_user('co');
  j := bs_test.expect(public.center_save_class('bs-c', null, 'bs-t', 'bs-b', 'physics', 'Group 1', 20000,
    'per_session', array['secondary-3'], 'thanaweya-amma', 'listed', array['ta-science'],
    current_setting('bs.year'), false), 'saved', 'class');
  perform set_config('bs.class', j ->> 'offering_id', true);
  perform bs_test.expect(public.center_set_slots(current_setting('bs.class'),
    '[{"day": "monday", "start": "16:00", "end": "18:00"}]'::jsonb), 'saved', 'times');
  perform bs_test.expect(public.center_set_offering_status(current_setting('bs.class'), 'published'), 'saved', 'list');
  perform bs_test.expect(public.center_set_booking_settings(current_setting('bs.class'), true, false),
                         'agreement_required', 'organizer before the switch');
  perform bs_test.as_user('owner');
  j := public.admin_class_booking(current_setting('bs.class'));
  if j -> 'eligibility_reasons' <> '["real_bookings_not_open"]'::jsonb
     or (j ->> 'weekly_times')::integer <> 1 or not (j ->> 'decider_account')::boolean
     or (j ->> 'requires_registration')::boolean is null or (j ->> 'organizer_enabled')::boolean
     or j -> 'periods' <> '[]'::jsonb then
    raise exception 'before the switch: %', j;
  end if;
  perform bs_test.expect(public.admin_set_class_booking(current_setting('bs.class'), 'open', 'Too early to open it'),
                         'not_eligible', 'open before the switch');
end;
$$;

-- 3. Switching on opens nothing by itself; then the owner's path opens one class.
do $$
declare
  j jsonb;
  v_period text;
  v_start date := current_date + (8 - extract(isodow from current_date)::integer);
begin
  set local role authenticated;
  perform bs_test.as_user('owner');
  perform bs_test.expect(public.admin_set_real_bookings(true, 'Opening for the test', 'OPEN REAL BOOKINGS'),
                         'saved', 'on');
  j := public.admin_booking_settings();
  if not (j ->> 'enabled')::boolean or j -> 'would_open' <> '[]'::jsonb
     or jsonb_array_length(j -> 'history') <> 1 or j ->> 'environment' <> 'development' then
    raise exception 'after switching on: %', j;
  end if;
  j := public.admin_class_booking(current_setting('bs.class'));
  if j ->> 'state' <> 'closed' or j -> 'block_reasons' <> '["class_closed"]'::jsonb
     or (j ->> 'registration_open')::boolean then
    raise exception 'the switch opened something: %', j;
  end if;

  perform bs_test.as_user('co');
  perform bs_test.expect(public.center_save_period(current_setting('bs.class'), null, 'month', 'Month one',
    v_start, v_start + 27, current_date, 80000, 5, true), 'saved', 'period');
  perform bs_test.expect(public.center_set_booking_settings(current_setting('bs.class'), true, false),
                         'saved', 'organizer on');
  reset role;
  select p.id into v_period from public.booking_periods p where p.offering_id = current_setting('bs.class');
  perform set_config('bs.period', v_period, true);
  set local role authenticated;
  -- Still closed until the owner opens this class.
  perform bs_test.as_user('s1');
  perform bs_test.expect(public.request_booking(v_period, 'bs-too-early-1'), 'not_enabled', 'before opening');
  perform bs_test.as_user('owner');
  perform bs_test.expect(public.admin_set_class_booking(current_setting('bs.class'), 'open', 'Agreed with the center'),
                         'saved', 'open the class');
  j := public.admin_class_booking(current_setting('bs.class'));
  if j -> 'block_reasons' <> '[]'::jsonb or j -> 'periods' -> 0 -> 'problems' <> '[]'::jsonb
     or j -> 'periods' -> 0 ->> 'availability' <> 'available' then
    raise exception 'after opening: %', j;
  end if;
  if jsonb_array_length(public.admin_booking_settings() -> 'would_open') <> 1 then
    raise exception 'the open class is not listed';
  end if;
  perform bs_test.as_user('s1');
  j := bs_test.expect(public.request_booking(v_period, 'bs-request-1'), 'requested', 'request');
  perform set_config('bs.booking', j ->> 'booking_id', true);
end;
$$;

-- 4. A period's own problems are all named.
do $$
declare
  p text[];
begin
  reset role;
  update public.booking_periods set bookings_open = false, quota = 1, quota_confirmed_on = current_date - 30
   where id = current_setting('bs.period');
  p := public.period_own_problems(current_setting('bs.period'));
  if not p @> array['closed_by_center', 'availability_not_confirmed', 'no_seats'] then
    raise exception 'problems: %', p;
  end if;
  update public.booking_periods set bookings_open = true, quota = 5, quota_confirmed_on = current_date
   where id = current_setting('bs.period');
end;
$$;

-- 5. Switching off stops requests and confirmations and changes no record.
do $$
declare
  j jsonb;
  v_before text;
begin
  reset role;
  select md5(string_agg(b::text, '' order by b.id)) into v_before from public.bookings b;
  set local role authenticated;
  perform bs_test.as_user('owner');
  perform bs_test.expect(public.admin_set_real_bookings(false, 'Closing after the test'), 'saved', 'off');
  j := public.admin_booking_settings();
  if (j ->> 'enabled')::boolean or (j ->> 'waiting_requests')::integer < 1
     or jsonb_array_length(j -> 'history') <> 2 then
    raise exception 'after switching off: %', j;
  end if;
  perform bs_test.as_user('s2');
  perform bs_test.expect(public.request_booking(current_setting('bs.period'), 'bs-request-2'), 'not_enabled', 'off');
  perform bs_test.as_user('co');
  perform bs_test.expect(public.decide_booking(current_setting('bs.booking')::uuid, true, null), 'not_authorized', 'confirm');
  reset role;
  if v_before is distinct from (select md5(string_agg(b::text, '' order by b.id)) from public.bookings b) then
    raise exception 'switching off changed a booking';
  end if;
  if bs_test.state_of($q$update public.platform_booking_events set reason = 'rewritten later'$q$) <> '42501'
     or bs_test.state_of('delete from public.platform_booking_events') <> '42501' then
    raise exception 'the history can be rewritten';
  end if;
  if (select count(*) from public.audit_log a where a.entity = 'platform'
        and a.action in ('real_bookings_on', 'real_bookings_off')) < 2 then
    raise exception 'not audited';
  end if;
  raise notice 'booking settings tests passed';
end;
$$;

rollback;
