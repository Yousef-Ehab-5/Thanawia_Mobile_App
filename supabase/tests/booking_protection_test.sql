-- Tests for migration 50 (booking protection). Everything is fictional (is_demo), starts with "bp-" and is rolled back.
-- Look for the notice "booking protection tests passed".

begin;

create schema bp_test;
grant usage on schema bp_test to anon, authenticated;
create function bp_test.as_user(who text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('bp.' || who), 'role', 'authenticated', 'aal', 'aal2')::text, true);
end; $$;
create function bp_test.expect(j jsonb, wanted text, label text) returns jsonb language plpgsql as $$
begin
  if wanted is distinct from coalesce(j ->> 'reason', j ->> 'outcome') then
    raise exception '%: wanted %, got %', label, wanted, j;
  end if;
  return j;
end; $$;
create function bp_test.state_of(stmt text) returns text language plpgsql as $$
begin execute stmt; return '00000'; exception when others then return sqlstate; end; $$;

-- The class as the form would send it, with one part replaced.
create function bp_test.save_class(p jsonb) returns jsonb language sql as $$
  select public.center_save_class('bp-c', current_setting('bp.class'),
    coalesce(p ->> 'teacher', 'bp-t'), coalesce(p ->> 'branch', 'bp-b1'), 'physics',
    coalesce(p ->> 'label', 'Group 1'), coalesce((p ->> 'price')::integer, 20000), 'per_session',
    case when p ? 'grades' then array(select jsonb_array_elements_text(p -> 'grades'))
         else array['secondary-3'] end,
    'thanaweya-amma', 'listed', array['ta-science'], current_setting('bp.year'), false)
$$;
create function bp_test.save_period(p_kind text, p_price integer, p_quota integer, p_label text default 'Month one')
returns jsonb language sql as $$
  select public.center_save_period(current_setting('bp.class'), p.id, p_kind, p_label, p.starts_on, p.ends_on,
    p.opens_on, p_price, p_quota, true)
    from public.booking_periods p where p.id = current_setting('bp.period')
$$;
create function bp_test.details(p jsonb) returns jsonb language sql as $$
  select public.center_set_class_details(current_setting('bp.class'),
    jsonb_build_object('delivery_mode', 'in_person', 'title', 'Physics', 'starts_on', current_date + 10,
                       'ends_on', current_date + 60, 'capacity', 20) || p)
$$;
create function bp_test.policy(p_hours integer) returns jsonb language sql as $$
  select public.center_set_registration_policy('bp-c', current_setting('bp.year'), false, current_date - 1,
    current_date + 30, null, 3, 48, p_hours)
$$;
grant execute on all functions in schema bp_test to anon, authenticated;

do $$
declare
  names text[] := array['owner', 'other', 's1', 's2'];
  born text := (current_date - interval '16 years')::date::text;
  v_id uuid;
  i integer;
begin
  for i in 1..4 loop
    v_id := gen_random_uuid();
    insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
    values (v_id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            'bp-' || names[i] || '@example.test', now(),
            jsonb_build_object('first_name', 'Bp', 'second_name', 'Test', 'last_name', initcap(names[i]),
              'date_of_birth', born, 'area_id', 'shoubra', 'system_id', 'thanaweya-amma',
              'grade_id', 'secondary-3', 'track_id', 'ta-science', 'whatsapp_number', '+201000000000'));
    perform set_config('bp.' || names[i], v_id::text, true);
  end loop;
  insert into public.centers (id, name, status, is_demo) values
    ('bp-c', 'BP Center', 'published', true), ('bp-x', 'BP Other', 'published', true);
  insert into public.branches (id, center_id, name, area_id, address, status, verified_on, is_demo) values
    ('bp-b1', 'bp-c', 'One', 'shoubra', '1 Test Street', 'published', current_date, true),
    ('bp-b2', 'bp-c', 'Two', 'shoubra', '2 Test Street', 'published', current_date, true);
  insert into public.teachers (id, name, main_subject_id, status, is_demo) values
    ('bp-t', 'BP Teacher', 'physics', 'published', true), ('bp-t2', 'BP Second', 'physics', 'published', true);
  insert into public.teacher_center_affiliations (teacher_id, center_id, status) values
    ('bp-t', 'bp-c', 'active'), ('bp-t2', 'bp-c', 'active');
  insert into public.role_grants (account_id, role, center_id) values
    (current_setting('bp.owner')::uuid, 'center_owner', 'bp-c'),
    (current_setting('bp.other')::uuid, 'center_owner', 'bp-x');
  perform set_config('bp.year', (select y.id from public.academic_years y
      where current_date + 10 between y.starts_on and y.ends_on), true);
end;
$$;

-- A class with times, details, coordinates and one period.
do $$
declare
  j jsonb;
begin
  set local role authenticated;
  perform bp_test.as_user('owner');
  perform set_config('bp.class', '', true);
  j := bp_test.expect(public.center_save_class('bp-c', null, 'bp-t', 'bp-b1', 'physics', 'Group 1', 20000,
         'per_session', array['secondary-3'], 'thanaweya-amma', 'listed', array['ta-science'],
         current_setting('bp.year'), false), 'saved', 'create');
  perform set_config('bp.class', j ->> 'offering_id', true);
  perform bp_test.expect(public.center_set_slots(current_setting('bp.class'),
    '[{"day":"sunday","start":"18:00","end":"20:00"}]'), 'saved', 'times');
  perform bp_test.expect(bp_test.details('{}'), 'saved', 'details');
  perform bp_test.expect(public.center_save_branch_location('bp-b1', 30.05, 31.23), 'saved', 'position');
  j := bp_test.expect(public.center_save_period(current_setting('bp.class'), null, 'month', 'Month one',
         current_date + 14, current_date + 41, current_date, 80000, 5, true), 'saved', 'period');
  perform set_config('bp.period', j ->> 'period_id', true);
  perform bp_test.expect(public.center_set_booking_settings(current_setting('bp.class'), true, false),
                         'saved', 'settings');
  reset role;
end;
$$;

-- 1. An expired request commits nothing: the terms are still free to change.
do $$
begin
  insert into public.bookings (student_id, period_id, requested_at, hold_ends_at, idempotency_key, is_demo)
  values (current_setting('bp.s1')::uuid, current_setting('bp.period'), now() - interval '3 days',
          now() - interval '1 day', 'bp-key-expired', true);
  set local role authenticated;
  perform bp_test.as_user('owner');
  perform bp_test.expect(bp_test.save_period('month', 81000, 5), 'saved', 'expired: price');
  perform bp_test.expect(public.center_set_slots(current_setting('bp.class'),
    '[{"day":"sunday","start":"17:00","end":"19:00"}]'), 'saved', 'expired: times');
  perform bp_test.expect(public.center_set_slots(current_setting('bp.class'),
    '[{"day":"sunday","start":"18:00","end":"20:00"}]'), 'saved', 'expired: times back');
  perform bp_test.expect(bp_test.save_period('month', 80000, 5), 'saved', 'expired: price back');
  reset role;
end;
$$;

-- 2 and 3. A pending request, then a confirmed booking: the same protection.
do $$
declare
  state text;
  change record;
  v_class text := current_setting('bp.class');
begin
  insert into public.bookings (student_id, period_id, requested_at, hold_ends_at, idempotency_key, is_demo)
  values (current_setting('bp.s2')::uuid, current_setting('bp.period'), now(), now() + interval '2 days',
          'bp-key-live', true);
  foreach state in array array['pending', 'confirmed'] loop
    if state = 'confirmed' then
      reset role;
      update public.bookings set status = 'confirmed', decided_at = now() where idempotency_key = 'bp-key-live';
    end if;
    set local role authenticated;
    perform bp_test.as_user('owner');

    -- The class.
    for change in select * from (values
        ('{"teacher":"bp-t2"}', 'teacher_committed'),
        ('{"branch":"bp-b2"}', 'branch_committed'),
        ('{"grades":["secondary-2"]}', 'classification_committed')) v(patch, wanted) loop
      perform bp_test.expect(bp_test.save_class(change.patch::jsonb), change.wanted, state || ': ' || change.wanted);
    end loop;
    perform bp_test.expect(public.center_save_offering('bp-c', v_class, 'bp-t2', 'bp-b1', 'physics', 'Group 1',
      20000, 'per_session', array['secondary-3']), 'teacher_committed', state || ': older save function');
    -- Safe: the group name, the list price for later periods, one more grade.
    perform bp_test.expect(bp_test.save_class('{"label":"Group A","price":25000}'), 'saved', state || ': safe class edit');

    -- Times and details.
    perform bp_test.expect(public.center_set_slots(v_class, '[{"day":"monday","start":"18:00","end":"20:00"}]'),
                           'times_committed', state || ': times');
    perform bp_test.expect(public.center_set_slots(v_class, '[]'), 'times_committed', state || ': no times');
    perform bp_test.expect(public.center_set_slots(v_class, '[{"day":"sunday","start":"18:00:00","end":"20:00"}]'),
                           'saved', state || ': the same times');
    perform bp_test.expect(bp_test.details('{"delivery_mode":"online","online_platform":"Zoom"}'),
                           'delivery_committed', state || ': mode');
    perform bp_test.expect(bp_test.details(jsonb_build_object('ends_on', current_date + 15)),
                           'dates_committed', state || ': end date');
    perform bp_test.expect(bp_test.details(jsonb_build_object('starts_on', current_date + 30)),
                           'dates_committed', state || ': start date');
    perform bp_test.expect(bp_test.details('{"title":"Physics, third year","capacity":15}'),
                           'saved', state || ': safe details');

    -- The period.
    perform bp_test.expect(bp_test.save_period('month', 90000, 5), 'price_committed', state || ': price');
    perform bp_test.expect(bp_test.save_period('course', 80000, 5), 'terms_committed', state || ': kind');
    perform bp_test.expect(bp_test.save_period('month', 80000, 0), 'quota_below_used', state || ': seats');
    perform bp_test.expect(bp_test.save_period('month', 80000, 6, 'First month'), 'saved', state || ': safe period edit');

    -- The place.
    perform bp_test.expect(public.center_save_branch('bp-c', 'bp-b1', 'One', 'shoubra', '9 Other Street', null,
      'published'), 'location_committed', state || ': address');
    perform bp_test.expect(public.center_save_branch('bp-c', 'bp-b1', 'One', 'nasr-city', '1 Test Street', null,
      'published'), 'location_committed', state || ': area');
    perform bp_test.expect(public.center_save_branch('bp-c', 'bp-b1', 'Branch one', 'shoubra', '1 Test Street',
      'Open daily', 'published'), 'saved', state || ': safe branch edit');
    perform bp_test.expect(public.center_save_branch_location('bp-b1', 30.10, 31.23),
                           'location_committed', state || ': position');
    perform bp_test.expect(public.center_save_branch_location('bp-b1', 30.05, 31.23), 'saved', state || ': same position');
    perform bp_test.expect(public.center_save_branch('bp-c', 'bp-b2', 'Two', 'shoubra', '3 Test Street', null,
      'published'), 'saved', state || ': a branch without bookings');

    -- The cancellation deadline: shorter is fine, longer is not.
    perform bp_test.expect(bp_test.policy(48), 'cancel_terms_committed', state || ': longer notice');
    perform bp_test.expect(bp_test.policy(24), 'saved', state || ': same notice');

    -- Another center learns nothing about the bookings.
    perform bp_test.as_user('other');
    perform bp_test.expect(public.center_set_slots(v_class, '[]'), 'not_found', state || ': other center, times');
    -- Spelled out: this person cannot read the period the helper copies from.
    perform bp_test.expect(public.center_save_period(v_class, current_setting('bp.period'), 'month', 'x',
      current_date + 14, current_date + 41, current_date, 90000, 5, true), 'not_found', state || ': other center, period');
    perform bp_test.expect(bp_test.save_class('{}'), 'not_found', state || ': other center, class');
    reset role;
  end loop;

  -- A later period takes its own price; the booked one keeps the agreed price.
  set local role authenticated;
  perform bp_test.as_user('owner');
  perform bp_test.expect(public.center_save_period(v_class, null, 'month', 'Month two', current_date + 49,
    current_date + 76, current_date, 99000, 5, true), 'saved', 'a later period');
  reset role;
  if (select price_piasters from public.booking_periods where id = current_setting('bp.period')) <> 80000
     or not exists (select 1 from public.offerings o join public.schedule_slots s on s.offering_id = o.id
                     where o.id = v_class and o.teacher_id = 'bp-t' and o.branch_id = 'bp-b1'
                       and s.day = 'sunday' and s.start_time = '18:00') then
    raise exception 'a booked term changed';
  end if;
end;
$$;

-- 4. A pending request made without a registration is not given a new condition.
do $$
begin
  update public.bookings set status = 'pending', decided_at = null where idempotency_key = 'bp-key-live';
  set local role authenticated;
  perform bp_test.as_user('owner');
  perform bp_test.expect(public.center_set_booking_settings(current_setting('bp.class'), true, true),
                         'terms_committed', 'registration added to a pending request');
  perform bp_test.expect(public.center_set_booking_settings(current_setting('bp.class'), false, false),
                         'saved', 'closing new bookings');
  reset role;
end;
$$;

-- 5. Independent classes use the same rule, with their own private terms.
do $$
declare
  v_class text := current_setting('bp.class');
  change record;
  got text;
begin
  insert into public.class_private (offering_id, venue_address, join_url, payment_instructions)
  values (v_class, '1 Meeting Street', null, 'Cash at the first lecture');
  update public.class_details set online_platform = 'Zoom' where offering_id = v_class;
  for change in select * from (values
      ('{"venue_address":"2 Meeting Street"}', 'location_committed'),
      ('{"payment_instructions":"Transfer first"}', 'payment_terms_committed'),
      ('{"online_platform":"Another"}', 'delivery_committed'),
      ('{"venue_address":" 1 Meeting Street ","payment_instructions":"Cash at the first lecture","online_platform":"Zoom"}', null),
      ('{"join_url":"https://example.com/new","title":"New title","description":"More detail"}', null)
    ) v(patch, wanted) loop
    got := public.class_change_problem(v_class, change.patch::jsonb);
    if got is distinct from change.wanted then
      raise exception 'private terms %: wanted %, got %', change.patch, change.wanted, got;
    end if;
  end loop;
end;
$$;

-- 6. A lecture moved earlier does not shorten the time to cancel; attending does.
do $$
declare
  v_period text := current_setting('bp.period');
  first record;
  v_booking uuid;
begin
  update public.bookings set status = 'confirmed', decided_at = now() where idempotency_key = 'bp-key-live';
  select id into v_booking from public.bookings where idempotency_key = 'bp-key-live';
  select s.session_date, s.start_time, s.end_time into first from public.period_sessions s
   where s.period_id = v_period order by 1, 2 limit 1;
  if (select promised_first_start from public.bookings where id = v_booking)
     is distinct from public.cairo_instant(first.session_date, first.start_time) then
    raise exception 'the promised first lecture was not kept';
  end if;
  set local role authenticated;
  perform bp_test.as_user('owner');
  perform bp_test.expect(public.center_reschedule_session(v_period, first.session_date, first.start_time,
    current_date, '23:58', '23:59', 'Room change'), 'moved', 'a lecture moved earlier');

  perform bp_test.as_user('s2');
  perform bp_test.expect(public.cancel_booking(v_booking), 'canceled', 'cancel after the lecture moved earlier');
  reset role;

  -- Made before this migration: counted from the schedule as it is.
  update public.bookings set status = 'confirmed', ended_by = null, promised_first_start = null where id = v_booking;
  set local role authenticated;
  perform bp_test.expect(public.cancel_booking(v_booking), 'deadline_passed', 'no promised start');
  reset role;

  update public.bookings set promised_first_start = public.cairo_instant(first.session_date, first.start_time)
   where id = v_booking;
  insert into public.attendance_records (booking_id, period_id, session_date, start_time, status, method,
    recorded_role, is_demo)
  values (v_booking, v_period, current_date, '23:58', 'present', 'manual', 'center_owner', true);
  set local role authenticated;
  perform bp_test.expect(public.cancel_booking(v_booking), 'period_started', 'someone who attended');
  perform bp_test.as_user('owner');
  perform bp_test.expect(public.center_reschedule_session(v_period, current_date, '23:58',
    first.session_date, first.start_time, first.end_time, 'Moved back'), 'moved', 'moved back');
  reset role;
end;
$$;

-- 7. The only lecture left in a period cannot be cancelled, only moved.
do $$
declare
  v_period text := current_setting('bp.period');
  v_later text;
  first record;
begin
  select s.session_date, s.start_time, s.end_time into first from public.period_sessions s
   where s.period_id = v_period order by 1, 2 limit 1;
  delete from public.period_sessions s where s.period_id = v_period
     and (s.session_date, s.start_time) <> (first.session_date, first.start_time);
  select id into v_later from public.booking_periods
   where offering_id = current_setting('bp.class') and id <> v_period;
  delete from public.period_sessions s where s.period_id = v_later
     and (s.session_date, s.start_time) <>
         (select session_date, start_time from public.period_sessions where period_id = v_later order by 1, 2 limit 1);
  set local role authenticated;
  perform bp_test.as_user('other');
  perform bp_test.expect(public.center_reschedule_session(v_period, first.session_date, first.start_time,
    null, null, null, 'x'), 'not_found', 'other center, last lecture');
  perform bp_test.as_user('owner');
  perform bp_test.expect(public.center_reschedule_session(v_period, first.session_date, first.start_time,
    null, null, null, 'Holiday'), 'last_lecture', 'cancel the last booked lecture');
  perform bp_test.expect(public.center_reschedule_session(v_period, first.session_date, first.start_time,
    first.session_date + 1, first.start_time, first.end_time, 'Holiday'), 'moved', 'move the last booked lecture');
  perform bp_test.expect(public.center_reschedule_session(v_later, s.session_date, s.start_time,
    null, null, null, 'Holiday'), 'last_lecture', 'the last lecture of a period nobody booked')
    from public.period_sessions s where s.period_id = v_later;
  reset role;
end;
$$;

-- 8. A waiting request is held while Thanawia reviews or suspends; an expired one stays expired.
do $$
declare
  v_class text := current_setting('bp.class');
  v_until timestamptz;
  cause text;
begin
  select coalesce(p.join_deadline, public.cairo_instant(s.session_date, s.start_time)) into v_until
    from public.booking_periods p join public.period_sessions s on s.period_id = p.id
   where p.id = current_setting('bp.period');
  update public.class_details set hosting = 'private_group', review_status = 'approved' where offering_id = v_class;
  foreach cause in array array['review', 'teacher', 'center'] loop
    update public.bookings set status = 'pending', decided_at = null, ended_by = null,
      hold_ends_at = now() + interval '1 hour' where idempotency_key = 'bp-key-live';
    if cause = 'review' then
      update public.class_details set review_status = 'submitted' where offering_id = v_class;
    elsif cause = 'teacher' then
      update public.teachers set suspended_at = now() where id = 'bp-t';
    else
      update public.centers set suspended_at = now() where id = 'bp-c';
    end if;
    if (select hold_ends_at from public.bookings where idempotency_key = 'bp-key-live') is distinct from v_until then
      raise exception 'the waiting request was not held (%)', cause;
    end if;
    if (select hold_ends_at from public.bookings where idempotency_key = 'bp-key-expired') > now() then
      raise exception 'an expired request came back (%)', cause;
    end if;
    update public.teachers set suspended_at = null where id = 'bp-t';
    update public.centers set suspended_at = null where id = 'bp-c';
  end loop;
end;
$$;

-- 9. A booked student keeps reading what was booked after it leaves the listings; nobody else does.
do $$
declare
  who text;
  got text;
  wanted text;
begin
  update public.offerings set status = 'draft' where id = current_setting('bp.class');
  update public.teachers set status = 'draft' where id = 'bp-t';
  update public.branches set status = 'draft' where id = 'bp-b1';
  update public.centers set status = 'draft' where id = 'bp-c';
  foreach who in array array['s2', 'other', 'visitor'] loop
    if who = 'visitor' then
      set local role anon;
      perform set_config('request.jwt.claims', '', true);
    else
      set local role authenticated;
      perform bp_test.as_user(who);
    end if;
    select concat_ws(' ',
      (select count(*) from public.offerings where id = current_setting('bp.class')),
      (select count(*) from public.booking_periods where id = current_setting('bp.period')),
      (select count(*) from public.period_sessions where period_id = current_setting('bp.period')),
      (select count(*) from public.teachers where id = 'bp-t'),
      (select count(*) from public.branches where id = 'bp-b1'),
      (select count(*) from public.centers where id = 'bp-c')) into got;
    wanted := case when who = 's2' then '1 1 1 1 1 1' else '0 0 0 0 0 0' end;
    if got <> wanted then
      raise exception '% reads %, wanted %', who, got, wanted;
    end if;
    -- The class's private terms stay closed.
    if who = 's2' and bp_test.state_of('select * from public.class_private') <> '42501' then
      raise exception 'a student reads private class terms';
    end if;
    reset role;
  end loop;
end;
$$;

-- 10. The earlier functions and the helpers are closed to clients.
do $$
declare
  f record;
begin
  for f in select p.oid::regprocedure::text as name from pg_proc p
            join pg_namespace n on n.oid = p.pronamespace and n.nspname = 'public'
           where p.proname like '%\_unguarded' or p.proname in ('lock_class_for_edit', 'class_has_commitments',
             'remember_promised_start', 'hold_waiting_requests', 'hold_requests_during_class_review',
             'hold_requests_during_suspension') loop
    if has_function_privilege('anon', f.name, 'execute') or has_function_privilege('authenticated', f.name, 'execute') then
      raise exception 'callable by clients: %', f.name;
    end if;
  end loop;
  if (select count(*) from pg_proc where proname like '%\_unguarded') <> 11 then
    raise exception 'expected eleven guarded functions';
  end if;
  if has_function_privilege('anon', 'public.my_booked_offering_ids()', 'execute')
     or has_function_privilege('anon', 'public.my_booked_teacher_ids()', 'execute')
     or has_function_privilege('anon', 'public.my_booked_branch_ids()', 'execute')
     or has_function_privilege('anon', 'public.my_booked_center_ids()', 'execute') then
    raise exception 'a visitor may ask for booked records';
  end if;
  set local role anon;
  if bp_test.state_of('select public.center_set_slots(''x'', ''[]'')') <> '42501' then
    raise exception 'a visitor may call a center function';
  end if;
  reset role;
  raise notice 'booking protection tests passed';
end;
$$;

rollback;
