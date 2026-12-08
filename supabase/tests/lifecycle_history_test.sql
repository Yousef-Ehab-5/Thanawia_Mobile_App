-- Tests for 20261129000022_lifecycle_history.sql (Phase 7B): every state
-- change of a registration or a booking leaves one history row, written in the
-- same transaction, with the right actor; idempotent retries add nothing; the
-- original confirmation time survives a cancellation; the history is
-- append-only and every timeline is scoped. Everything is rolled back; ids
-- start with "lh-". Look for the notice "lifecycle history tests passed".

begin;

create schema lh_test;
grant usage on schema lh_test to anon, authenticated;
create function lh_test.call(stmt text) returns jsonb language plpgsql as $$
declare j jsonb; begin execute stmt into j; return j; end; $$;
create function lh_test.state_of(stmt text) returns text language plpgsql as $$
begin execute stmt; return '00000'; exception when others then return sqlstate; end; $$;
create function lh_test.as_user(who text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('lh.' || who), 'role', 'authenticated', 'aal', 'aal2')::text, true);
end; $$;
create function lh_test.form() returns jsonb language sql stable as $$
  select '{"student_name":"Test Student","grade_id":"secondary-3","area_id":"shoubra",
           "guardian_name":"Test Guardian","guardian_phone":"01012345678"}'::jsonb
$$;
-- The events of one entity, as "event:actor" in order (test helper, reads past RLS).
create function lh_test.trail(p_id uuid) returns text language sql stable security definer as $$
  select coalesce(string_agg(e.event || ':' || e.actor_role, ' ' order by e.id), '')
    from public.lifecycle_events e where e.registration_id = p_id or e.booking_id = p_id
$$;
grant execute on all functions in schema lh_test to anon, authenticated;

do $$
declare
  names text[] := array['s1', 's2', 'owner_a', 'staff_a', 'owner_b', 'admin'];
  ids uuid[] := array[gen_random_uuid(), gen_random_uuid(), gen_random_uuid(),
                      gen_random_uuid(), gen_random_uuid(), gen_random_uuid()];
  born text := (current_date - interval '16 years')::date::text;
  year_id text;
  i integer;
begin
  for i in 1..6 loop
    insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
    values (ids[i], '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            'lh-' || names[i] || '@example.test', now(),
            jsonb_build_object('first_name', 'Lh', 'second_name', 'Test', 'last_name', initcap(names[i]),
              'date_of_birth', born, 'area_id', 'shoubra', 'system_id', 'thanaweya-amma',
              'grade_id', 'secondary-3', 'track_id', 'ta-science'));
    perform set_config('lh.' || names[i], ids[i]::text, true);
  end loop;
  select y.id into year_id from public.academic_years y
   where y.starts_on <= current_date and current_date + 170 <= y.ends_on;
  if year_id is null then
    insert into public.academic_years (id, label, starts_on, ends_on)
    values ('lh-year', 'LH test year', current_date, current_date + 200);
    year_id := 'lh-year';
  end if;

  insert into public.centers (id, name, status) values
    ('lh-a', 'LH A', 'published'), ('lh-b', 'LH B', 'published');
  insert into public.branches (id, center_id, name, area_id, status, verified_on) values
    ('lh-a-1', 'lh-a', 'A', 'shoubra', 'published', current_date);
  insert into public.teachers (id, name, main_subject_id, status)
  values ('lh-t', 'LH Teacher', 'physics', 'published');
  insert into public.teacher_center_affiliations (teacher_id, center_id, status) values ('lh-t', 'lh-a', 'active');
  insert into public.offerings (id, teacher_id, branch_id, subject_id, status, verified_on)
  values ('lh-g', 'lh-t', 'lh-a-1', 'physics', 'published', current_date);
  insert into public.offering_grades values ('lh-g', 'secondary-3');
  insert into public.role_grants (account_id, role, center_id) values
    (ids[3], 'center_owner', 'lh-a'), (ids[4], 'center_staff', 'lh-a'), (ids[5], 'center_owner', 'lh-b');
  insert into public.role_grants (account_id, role, admin_level) values (ids[6], 'thanawia_admin', 'owner');
  insert into public.registration_policies
    (center_id, academic_year_id, enabled, opens_on, closes_on, fee_piasters, submission_limit, hold_hours, cancel_notice_hours)
  values ('lh-a', year_id, true, current_date - 1, current_date + 30, null, 3, 48, 24);
  -- Real test centers take bookings only when the center is verified, has an
  -- agreement in effect and the platform gate is open (migration 29). This
  -- rolled-back test opens them for its own real centers only.
  update public.platform_flags set real_bookings_enabled = true;
  update public.centers set verification_status = 'verified' where id like 'lh-%' and not is_demo;
  insert into public.center_agreements (center_id, reference, signed_on, effective_from, recorded_by)
  select c.id, 'TEST-' || c.id, current_date - 30, current_date - 30, gen_random_uuid()
    from public.centers c where c.id like 'lh-%' and not c.is_demo;
  insert into public.center_registration_authorizations (center_id, open, reason)
  select c.id, true, 'rolled-back test' from public.centers c where c.id like 'lh-%' and not c.is_demo;
  insert into public.group_booking_settings (offering_id, bookings_enabled, requires_registration, agreement_reference)
  values ('lh-g', true, true, 'AGR-LH');
  -- Migration 47: a real class also needs a verified teacher and its own opening.
  update public.teachers set verification_status = 'verified'
   where not is_demo and id in (select o.teacher_id from public.offerings o where o.id like 'lh-%');
  insert into public.class_booking_authorizations (offering_id, state, reason, updated_by)
  select o.id, 'open', 'test fixture', gen_random_uuid() from public.offerings o
   where o.id like 'lh-%' and not o.is_demo;
  insert into public.booking_periods (id, offering_id, kind, label, starts_on, ends_on, opens_on,
                                      price_piasters, quota, quota_confirmed_on, bookings_open) values
    ('lh-p1', 'lh-g', 'month', 'One', current_date + 10, current_date + 40, current_date - 1, 80000, 5, current_date, true),
    ('lh-p2', 'lh-g', 'month', 'Two', current_date + 60, current_date + 90, current_date - 1, 80000, 5, current_date, true);
  insert into public.period_sessions (period_id, session_date, start_time, end_time) values
    ('lh-p1', current_date + 10, '18:00', '19:30'), ('lh-p2', current_date + 60, '18:00', '19:30');
end;
$$;

do $$
declare
  j jsonb;
  reg uuid;
  b1 uuid;
  b2 uuid;
  b3 uuid;
  first_confirmed timestamptz;
  n integer;
begin
  -- Registration: requested (twice with the same key = one event), returned
  -- for correction, resubmitted, confirmed by staff.
  set local role authenticated;
  perform lh_test.as_user('s1');
  j := lh_test.call($q$select public.submit_registration('lh-a', lh_test.form(), 'consent-v1', 'lh-reg-key-1')$q$);
  reg := (j ->> 'registration_id')::uuid;
  j := lh_test.call($q$select public.submit_registration('lh-a', lh_test.form(), 'consent-v1', 'lh-reg-key-1')$q$);
  if (j ->> 'registration_id')::uuid is distinct from reg then raise exception 'idempotent submit: %', j; end if;
  perform lh_test.as_user('owner_a');
  j := lh_test.call(format('select public.return_registration_for_correction(%L, 1, %L)', reg, 'Please add the school name'));
  if j ->> 'outcome' <> 'decided' then raise exception 'return: %', j; end if;
  perform lh_test.as_user('s1');
  j := lh_test.call(format('select public.edit_registration(%L, %L::jsonb, true)', reg,
                           lh_test.form() || '{"school":"LH School"}'));
  if j ->> 'outcome' <> 'accepted' then raise exception 'resubmit: %', j; end if;
  perform lh_test.as_user('staff_a');
  j := lh_test.call(format('select public.decide_registration(%L, true, 2)', reg));
  if j ->> 'status' <> 'confirmed' then raise exception 'confirm registration: %', j; end if;
  reset role;
  if lh_test.trail(reg) <> 'registration_requested:student registration_correction_requested:center_owner '
       || 'registration_details_updated:student registration_resubmitted:student registration_confirmed:center_staff' then
    raise exception 'registration trail: %', lh_test.trail(reg);
  end if;
  if (select confirmed_at from public.registrations where id = reg) is null then
    raise exception 'registration confirmation time not kept';
  end if;
  if exists (select 1 from public.lifecycle_events where registration_id = reg and details ? 'student_name') then
    raise exception 'the form leaked into the history';
  end if;

  -- Booking: requested (retry = one event), confirmed, canceled by the student.
  set local role authenticated;
  perform lh_test.as_user('s1');
  j := lh_test.call($q$select public.request_booking('lh-p1', 'lh-book-key-1')$q$);
  b1 := (j ->> 'booking_id')::uuid;
  j := lh_test.call($q$select public.request_booking('lh-p1', 'lh-book-key-1')$q$);
  if (j ->> 'booking_id')::uuid is distinct from b1 then raise exception 'idempotent booking: %', j; end if;
  perform lh_test.as_user('owner_a');
  j := lh_test.call(format('select public.decide_booking(%L, true)', b1));
  if j ->> 'status' <> 'confirmed' then raise exception 'confirm booking: %', j; end if;
  reset role;
  first_confirmed := (select confirmed_at from public.bookings where id = b1);
  perform set_config('thanawia.clock_offset', '1 hour', true);
  set local role authenticated;
  perform lh_test.as_user('s1');
  j := lh_test.call(format('select public.cancel_booking(%L)', b1));
  if j ->> 'outcome' <> 'canceled' then raise exception 'cancel booking: %', j; end if;
  reset role;
  perform set_config('thanawia.clock_offset', '', true);
  if lh_test.trail(b1) <> 'booking_requested:student booking_confirmed:center_owner booking_canceled:student' then
    raise exception 'booking trail: %', lh_test.trail(b1);
  end if;
  if first_confirmed is null
     or (select confirmed_at from public.bookings where id = b1) is distinct from first_confirmed
     or (select decided_at from public.bookings where id = b1) <= first_confirmed then
    raise exception 'the original confirmation time was lost';
  end if;
  if (select occurred_at from public.lifecycle_events where booking_id = b1 and event = 'booking_canceled')
       < first_confirmed + interval '59 minutes' then
    raise exception 'events use the server clock';
  end if;

  -- A second request on p1: the center rejects it with a reason. Then p2:
  -- the hold expires and the system closes it.
  set local role authenticated;
  perform lh_test.as_user('s1');
  j := lh_test.call($q$select public.request_booking('lh-p1', 'lh-book-key-2')$q$);
  b2 := (j ->> 'booking_id')::uuid;
  perform lh_test.as_user('staff_a');
  j := lh_test.call(format('select public.decide_booking(%L, false, %L)', b2, 'The group is full this month'));
  perform lh_test.as_user('s1');
  j := lh_test.call($q$select public.request_booking('lh-p2', 'lh-book-key-3')$q$);
  b3 := (j ->> 'booking_id')::uuid;
  reset role;
  perform set_config('request.jwt.claims', '', true);
  perform set_config('thanawia.clock_offset', '3 days', true);
  if public.expire_holds() < 1 then raise exception 'no hold expired'; end if;
  perform set_config('thanawia.clock_offset', '', true);
  if lh_test.trail(b2) <> 'booking_requested:student booking_rejected:center_staff'
     or (select reason from public.lifecycle_events where booking_id = b2 and event = 'booking_rejected')
          <> 'The group is full this month' then
    raise exception 'rejection trail: %', lh_test.trail(b2);
  end if;
  if lh_test.trail(b3) <> 'booking_requested:student booking_hold_expired:system'
     or (select occurred_at from public.lifecycle_events where booking_id = b3 and event = 'booking_hold_expired')
          <> (select hold_ends_at from public.bookings where id = b3) then
    raise exception 'expiry trail: %', lh_test.trail(b3);
  end if;

  -- An administrator (platform owner, aal2) cancels a confirmed booking.
  set local role authenticated;
  perform lh_test.as_user('s1');
  j := lh_test.call($q$select public.request_booking('lh-p2', 'lh-book-key-4')$q$);
  b3 := (j ->> 'booking_id')::uuid;
  perform lh_test.as_user('owner_a');
  perform lh_test.call(format('select public.decide_booking(%L, true)', b3));
  perform lh_test.as_user('admin');
  j := lh_test.call(format('select public.admin_cancel_booking(%L, %L)', b3, 'Center closed for repairs'));
  if j ->> 'outcome' <> 'canceled' then raise exception 'admin cancel: %', j; end if;
  reset role;
  if lh_test.trail(b3) <> 'booking_requested:student booking_confirmed:center_owner booking_canceled:admin'
     or (select actor_id from public.lifecycle_events where booking_id = b3 and event = 'booking_canceled')
          <> current_setting('lh.admin')::uuid
     or exists (select 1 from public.lifecycle_events where booking_id = b3 and actor_role <> 'admin'
                  and actor_id is not null) then
    raise exception 'admin trail: %', lh_test.trail(b3);
  end if;
  perform set_config('lh.b3', b3::text, true);
  perform set_config('lh.reg', reg::text, true);

  -- Append-only: even the owner of the table cannot change or delete a row.
  if lh_test.state_of(format('update public.lifecycle_events set reason = %L where booking_id = %L', 'x', b3)) <> '42501'
     or lh_test.state_of(format('delete from public.lifecycle_events where booking_id = %L', b3)) <> '42501' then
    raise exception 'the history was changed';
  end if;
  if lh_test.state_of(format('update public.bookings set confirmed_at = now() + interval ''1 day'' where id = %L', b3)) <> '42501' then
    raise exception 'the confirmation time was changed';
  end if;
  -- Clients cannot read or write the table directly.
  set local role authenticated;
  perform lh_test.as_user('s1');
  if lh_test.state_of('select count(*) from public.lifecycle_events') <> '42501'
     or lh_test.state_of(format($q$insert into public.lifecycle_events (entity, booking_id, student_id, event, actor_role, occurred_at)
          values ('booking', %L, auth.uid(), 'booking_confirmed', 'system', now())$q$, b3)) <> '42501' then
    raise exception 'direct access to the history';
  end if;
  reset role;

  -- Plain updates that change no tracked field add nothing.
  select count(*) into n from public.lifecycle_events where booking_id = b3;
  update public.bookings set reason = reason where id = b3;
  if (select count(*) from public.lifecycle_events where booking_id = b3) <> n then
    raise exception 'an unchanged update wrote history';
  end if;
end;
$$;

-- Timelines: the student, the center, another center, another student, the
-- administrator, and an entity from before the history.
do $$
declare
  j jsonb;
  b3 uuid := current_setting('lh.b3')::uuid;
  reg uuid := current_setting('lh.reg')::uuid;
  legacy uuid;
begin
  set local role authenticated;
  perform lh_test.as_user('s1');
  j := public.my_lifecycle_history('booking', b3);
  if j ->> 'outcome' <> 'history' or not (j ->> 'complete')::boolean or j ->> 'confirmed_at' is null
     or jsonb_array_length(j -> 'events') <> 3
     or j -> 'events' -> 2 ->> 'actor' <> 'thanawia'
     or j -> 'events' -> 1 ->> 'actor' <> 'center'
     or j -> 'events' -> 2 ->> 'reason' <> 'Center closed for repairs'
     or j::text like '%actor_id%'
     or j::text like '%period_id%' then
    raise exception 'student timeline: %', j;
  end if;
  perform lh_test.as_user('s2');
  if public.my_lifecycle_history('booking', b3) ->> 'reason' <> 'not_found'
     or public.my_lifecycle_history('registration', reg) ->> 'reason' <> 'not_found' then
    raise exception 'another student read the history';
  end if;
  perform lh_test.as_user('staff_a');
  j := public.center_lifecycle_history('registration', reg);
  if j ->> 'outcome' <> 'history' or j -> 'events' -> 4 ->> 'actor' <> 'center_staff'
     or j::text like '%actor_id%' then
    raise exception 'center timeline: %', j;
  end if;
  perform lh_test.as_user('owner_b');
  if public.center_lifecycle_history('booking', b3) ->> 'reason' <> 'not_found' then
    raise exception 'another center read the history';
  end if;
  perform lh_test.as_user('s1');
  if public.center_lifecycle_history('booking', b3) ->> 'reason' <> 'not_found'
     or public.admin_lifecycle_history('booking', b3) ->> 'outcome' is not null then
    raise exception 'a student used the center or admin timeline';
  end if;
  perform lh_test.as_user('admin');
  j := public.admin_lifecycle_history('booking', b3);
  if j ->> 'outcome' <> 'history'
     or j -> 'events' -> 2 ->> 'actor_id' <> current_setting('lh.admin') then
    raise exception 'admin timeline: %', j;
  end if;
  reset role;
  if not exists (select 1 from public.audit_log where action = 'view_history' and entity_id = b3::text) then
    raise exception 'the admin read was not audited';
  end if;

  -- A booking made before the history existed: shown as incomplete, nothing invented.
  alter table public.bookings disable trigger bookings_lifecycle;
  insert into public.bookings (student_id, period_id, hold_ends_at, idempotency_key, status, decided_at)
  values (current_setting('lh.s2')::uuid, 'lh-p2', now() + interval '1 day', 'lh-legacy-key', 'pending', null)
  returning id into legacy;
  alter table public.bookings enable trigger bookings_lifecycle;
  set local role authenticated;
  perform lh_test.as_user('s2');
  j := public.my_lifecycle_history('booking', legacy);
  if (j ->> 'complete')::boolean or jsonb_array_length(j -> 'events') <> 0 then
    raise exception 'legacy timeline: %', j;
  end if;
  reset role;

  -- Account deletion removes the student's history with their records.
  delete from auth.users where id = current_setting('lh.s1')::uuid;
  if exists (select 1 from public.lifecycle_events where student_id = current_setting('lh.s1')::uuid) then
    raise exception 'history survived the account deletion';
  end if;
  raise notice 'lifecycle history tests passed';
end;
$$;

rollback;
