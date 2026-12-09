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

  insert into public.attendance_records (booking_id, period_id, session_date, start_time, status, method,
    recorded_role, is_demo)
  values (v_booking, v_period, current_date, '23:58', 'present', 'manual', 'center_owner', true);
  -- From before the upgrade, with attendance recorded: still the earlier answer.
  set local role authenticated;
  perform bp_test.expect(public.cancel_booking(v_booking), 'deadline_passed', 'no promised start, attended');
  perform bp_test.as_user('owner');
  perform bp_test.expect(public.center_reschedule_session(v_period, current_date, '23:58',
    current_date + 20, '18:00', '20:00', 'Later'), 'moved', 'moved later');
  perform bp_test.as_user('s2');
  perform bp_test.expect(public.cancel_booking(v_booking), 'canceled', 'before the upgrade, only the schedule counts');
  perform bp_test.as_user('owner');
  perform bp_test.expect(public.center_reschedule_session(v_period, current_date + 20, '18:00',
    current_date, '23:58', '23:59', 'Back'), 'moved', 'moved again');
  reset role;

  update public.bookings set status = 'confirmed', ended_by = null,
    promised_first_start = public.cairo_instant(first.session_date, first.start_time) where id = v_booking;
  set local role authenticated;
  perform bp_test.as_user('s2');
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

-- 8. A waiting request is held while Thanawia reviews or suspends; an expired one
-- stays expired, and a suspended center cannot change its listing.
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
    -- Its student is told, and nobody else; the expired one is not "on hold".
    set local role authenticated;
    perform bp_test.as_user('s2');
    if (select count(*) from public.my_requests_under_review()) <> 1 then
      raise exception 'the student is not told the request is on hold (%)', cause;
    end if;
    perform bp_test.as_user('s1');
    if (select count(*) from public.my_requests_under_review()) <> 0 then
      raise exception 'an expired or foreign request reads as on hold (%)', cause;
    end if;
    -- A suspended center cannot change what booked students read.
    if cause = 'center' then
      perform bp_test.as_user('owner');
      perform bp_test.expect(public.center_save_profile('bp-c', 'New words', null), 'center_suspended', 'profile');
      perform bp_test.expect(public.center_save_details('bp-c', null, null, null, null), 'center_suspended', 'details');
      perform bp_test.expect(public.center_save_branch('bp-c', 'bp-b1', 'New name', 'shoubra', '1 Test Street',
        null, 'published'), 'center_suspended', 'branch');
      perform bp_test.expect(public.center_save_branch('bp-c', null, 'Third', 'shoubra', '3 Street', null,
        'published'), 'center_suspended', 'a new branch');
      perform bp_test.expect(public.center_save_branch_location('bp-b1', 30.05, 31.23), 'center_suspended', 'position');
      perform bp_test.expect(bp_test.save_class('{"label":"New words"}'), 'center_suspended', 'class');
      perform bp_test.expect(public.center_save_offering('bp-c', v_class, 'bp-t', 'bp-b1', 'physics', 'New words',
        20000, 'per_session', array['secondary-3']), 'center_suspended', 'older class save');
      perform bp_test.expect(public.center_set_slots(v_class, '[]'), 'center_suspended', 'times');
      perform bp_test.expect(bp_test.details('{"title":"New words"}'), 'center_suspended', 'class details');
      perform bp_test.expect(public.center_save_period(v_class, current_setting('bp.period'), 'month', 'New words',
        current_date + 14, current_date + 41, current_date, 80000, 5, true), 'center_suspended', 'period');
      -- A lecture can still be moved, in Thanawia's words.
      perform bp_test.expect(public.center_reschedule_session(current_setting('bp.period'), s.session_date,
        s.start_time, s.session_date, '08:00', '09:00', 'Written by the center'), 'moved', 'a move while suspended')
        from public.period_sessions s where s.period_id = current_setting('bp.period');
      perform bp_test.as_user('other');
      perform bp_test.expect(public.center_save_profile('bp-c', 'x', null), 'not_found', 'another center');
      reset role;
      if exists (select 1 from public.session_changes where reason = 'Written by the center')
         or not exists (select 1 from public.session_changes
                         where reason = 'Changed while the center is under review') then
        raise exception 'a suspended center wrote to students';
      end if;
    end if;
    reset role;
    update public.teachers set suspended_at = null where id = 'bp-t';
    update public.centers set suspended_at = null where id = 'bp-c';
  end loop;
end;
$$;

-- 9. A requested independent class keeps its reviewed content; its joining link
-- is given only while the class is approved.
do $$
declare
  v_class text;
  v_period text;
  v_booking uuid;
  teacher uuid := gen_random_uuid();
  form jsonb;
  j jsonb;
  got jsonb;
  change record;
begin
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
  values (teacher, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
          'bp-teacher@example.test', now(), '{"full_name":"BP Teacher Account"}');
  perform set_config('bp.teacher', teacher::text, true);
  insert into public.role_grants (account_id, role, teacher_id) values (teacher, 'teacher', 'bp-t2');
  form := jsonb_build_object('hosting', 'online', 'delivery_mode', 'online', 'title', 'Physics online',
    'description', 'As reviewed', 'subject_id', 'physics', 'system_id', 'thanaweya-amma', 'track_scope', 'listed',
    'track_ids', jsonb_build_array('ta-science'), 'grade_ids', jsonb_build_array('secondary-3'),
    'academic_year_id', current_setting('bp.year'), 'price_piasters', 20000, 'price_unit', 'per_course',
    'capacity', 10, 'starts_on', current_date + 5, 'ends_on', current_date + 60, 'online_platform', 'Zoom',
    'join_url', 'https://example.com/room', 'payment_instructions', 'Cash at the start',
    'slots', jsonb_build_array(jsonb_build_object('day', 'monday', 'start', '10:00', 'end', '11:00')));
  set local role authenticated;
  perform bp_test.as_user('teacher');
  j := bp_test.expect(public.teacher_save_class('bp-t2', null, form), 'saved', 'independent: create');
  v_class := j ->> 'offering_id';
  j := bp_test.expect(public.teacher_save_period(v_class, null, 'Term', current_date + 10, current_date + 60,
         current_date, 80000, 5), 'saved', 'independent: period');
  v_period := j ->> 'period_id';
  -- Free to change while nobody has asked for it.
  perform bp_test.expect(public.teacher_save_class('bp-t2', v_class, form || '{"title":"Physics, online"}'),
                         'saved', 'independent: unrequested edit');
  form := form || '{"title":"Physics, online"}';
  reset role;
  update public.class_details set review_status = 'approved' where offering_id = v_class;
  update public.offerings set status = 'published' where id = v_class;
  insert into public.bookings (student_id, period_id, requested_at, hold_ends_at, status, decided_at,
    idempotency_key, is_demo)
  values (current_setting('bp.s2')::uuid, v_period, now(), now() + interval '2 days', 'confirmed', now(),
          'bp-key-online', true) returning id into v_booking;

  set local role authenticated;
  perform bp_test.as_user('teacher');
  for change in select * from (values ('{"title":"New words"}'), ('{"description":"New words"}'),
      ('{"join_url":"https://example.com/other"}'), ('{"price_piasters":30000}'),
      ('{"grade_ids":["secondary-3","secondary-2"]}'), ('{"ends_on":"2027-06-30"}')) v(patch) loop
    j := public.teacher_save_class('bp-t2', v_class, form || change.patch::jsonb);
    if j ->> 'outcome' is not null then raise exception 'a booked independent class changed: %', change.patch; end if;
  end loop;
  perform bp_test.expect(public.teacher_save_class('bp-t2', v_class, form || '{"title":"New words"}'),
                         'content_committed', 'independent: title');
  perform bp_test.expect(public.teacher_save_class('bp-t2', v_class, form || '{"capacity":12}'),
                         'saved', 'independent: more seats');
  perform bp_test.expect(public.teacher_save_period(v_class, v_period, 'New words', current_date + 10,
    current_date + 60, current_date, 80000, 5), 'content_committed', 'independent: period name');
  perform bp_test.as_user('s2');
  got := public.my_class_access(v_booking);
  if got ->> 'join_url' is distinct from 'https://example.com/room' or (got ->> 'link_withheld')::boolean then
    raise exception 'the approved link is not given: %', got;
  end if;
  reset role;
  if (select title from public.class_details where offering_id = v_class) <> 'Physics, online'
     or (select review_status from public.class_details where offering_id = v_class) <> 'approved' then
    raise exception 'a refused edit left a trace';
  end if;

  -- Taken down by an administrator, or the teacher suspended: no link.
  update public.offerings set status = 'draft' where id = v_class;
  update public.class_details set review_status = 'changes_requested' where offering_id = v_class;
  set local role authenticated;
  perform bp_test.as_user('s2');
  got := public.my_class_access(v_booking);
  if got ->> 'join_url' is not null or not (got ->> 'link_withheld')::boolean
     or got ->> 'payment_instructions' is distinct from 'Cash at the start' then
    raise exception 'an unapproved link was given, or the terms were lost: %', got;
  end if;
  perform bp_test.as_user('teacher');
  perform bp_test.expect(public.teacher_save_period(v_class, null, 'New words', current_date + 20,
    current_date + 60, current_date, 80000, 5), 'not_approved', 'independent: new period while unapproved');
  perform bp_test.expect(public.teacher_save_class('bp-t2', v_class, form || '{"join_url":"https://example.com/x"}'),
                         'content_committed', 'independent: link while unapproved');
  reset role;
  update public.class_details set review_status = 'approved' where offering_id = v_class;
  update public.teachers set suspended_at = now() where id = 'bp-t2';
  set local role authenticated;
  perform bp_test.as_user('s2');
  got := public.my_class_access(v_booking);
  if got ->> 'join_url' is not null then raise exception 'a suspended teacher''s link was given'; end if;
  reset role;
  update public.teachers set suspended_at = null where id = 'bp-t2';

  -- Whatever became of the request, its student can still read the class: it stays locked.
  update public.bookings set status = 'canceled', ended_by = 'student' where id = v_booking;
  set local role authenticated;
  perform bp_test.as_user('teacher');
  perform bp_test.expect(public.teacher_save_class('bp-t2', v_class, form || '{"title":"New words"}'),
                         'content_committed', 'independent: after cancellation');
  reset role;
end;
$$;

-- 9b. A booked student keeps reading what was booked after it leaves the listings; nobody else does.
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
             'hold_requests_during_suspension', 'center_listing_frozen', 'class_ever_booked') loop
    if has_function_privilege('anon', f.name, 'execute') or has_function_privilege('authenticated', f.name, 'execute') then
      raise exception 'callable by clients: %', f.name;
    end if;
  end loop;
  if (select count(*) from pg_proc where proname like '%\_unguarded') <> 14 then
    raise exception 'expected fourteen guarded functions';
  end if;
  if has_function_privilege('anon', 'public.my_booked_offering_ids()', 'execute')
     or has_function_privilege('anon', 'public.my_booked_teacher_ids()', 'execute')
     or has_function_privilege('anon', 'public.my_booked_branch_ids()', 'execute')
     or has_function_privilege('anon', 'public.my_booked_center_ids()', 'execute')
     or has_function_privilege('anon', 'public.my_requests_under_review()', 'execute') then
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
