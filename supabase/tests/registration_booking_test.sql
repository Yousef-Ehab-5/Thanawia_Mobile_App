-- Tests for 20261126000006_registration_booking.sql (hard rules 7 and 10).
-- Run AFTER that migration. Everything is rolled back; ids start with "rb-".
-- Look for the notice "registration and booking tests passed".
-- The race for the last seat is tested separately with two real connections:
-- supabase/local-postgres/concurrency_test.py.

begin;

create schema rb_test;
grant usage on schema rb_test to anon, authenticated;

-- Runs a function call as the CURRENT role and returns its JSON answer.
create function rb_test.call(stmt text) returns jsonb
language plpgsql as $$
declare j jsonb;
begin
  execute stmt into j;
  return j;
end;
$$;
-- The SQLSTATE of a statement as the CURRENT role ('00000' = it worked).
create function rb_test.state_of(stmt text) returns text
language plpgsql as $$
begin
  execute stmt;
  return '00000';
exception when others then
  return sqlstate;
end;
$$;
create function rb_test.count_of(stmt text) returns bigint
language plpgsql as $$
declare n bigint;
begin
  execute stmt into n;
  return n;
end;
$$;
create function rb_test.year() returns text
language sql stable as $$ select current_setting('rb.year') $$;
-- A complete registration form, and a fresh idempotency key.
create function rb_test.form() returns jsonb
language sql stable as $$
  select '{"student_name":"Test Student","grade_id":"secondary-3","area_id":"shoubra",
           "guardian_name":"Test Guardian","guardian_phone":"01012345678"}'::jsonb
$$;
create function rb_test.key() returns text
language sql volatile as $$ select gen_random_uuid()::text $$;
-- The current version of a registration (read past row security: test helper).
create function rb_test.version(r uuid) returns integer
language sql stable security definer as $$ select version from public.registrations where id = r $$;
grant execute on all functions in schema rb_test to anon, authenticated;

-- Act as a signed-in person.
create function rb_test.as_user(who text) returns void
language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('rb.' || who), 'role', 'authenticated')::text, true);
end;
$$;
grant execute on function rb_test.as_user(text) to authenticated;

do $$
declare
  born text := (current_date - interval '16 years')::date::text;
  meta jsonb;
  ids uuid[] := array[gen_random_uuid(), gen_random_uuid(), gen_random_uuid(),
                      gen_random_uuid(), gen_random_uuid()];
  names text[] := array['s1', 's2', 's3', 'staff_a', 'staff_b'];
  i integer;
  year_id text;
begin
  meta := jsonb_build_object('first_name', 'Test', 'second_name', 'Student', 'last_name', 'Person',
    'date_of_birth', born, 'area_id', 'shoubra', 'system_id', 'thanaweya-amma',
    'grade_id', 'secondary-3', 'track_id', 'ta-science');
  for i in 1..5 loop
    insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data)
    values (ids[i], '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            'rb-' || names[i] || '@example.test', meta);
    perform set_config('rb.' || names[i], ids[i]::text, true);
  end loop;

  -- The academic year that contains today and the next six months (years never
  -- overlap); a test year is added only when none does, so the test never goes stale.
  select y.id into year_id from public.academic_years y
   where y.starts_on <= current_date and current_date + 170 <= y.ends_on;
  if year_id is null then
    insert into public.academic_years (id, label, starts_on, ends_on)
    values ('rb-year', 'RB test year', current_date, current_date + 200);
    year_id := 'rb-year';
  end if;
  perform set_config('rb.year', year_id, true);

  insert into public.centers (id, name, status) values
    ('rb-center-a', 'RB Center A', 'published'),
    ('rb-center-b', 'RB Center B', 'published');
  insert into public.branches (id, center_id, name, area_id, status, verified_on) values
    ('rb-branch-a', 'rb-center-a', 'A', 'shoubra', 'published', current_date),
    ('rb-branch-b', 'rb-center-b', 'B', 'ain-shams', 'published', current_date);
  insert into public.teachers (id, name, main_subject_id, status)
  values ('rb-teacher', 'RB Teacher', 'physics', 'published');
  insert into public.teacher_center_affiliations (teacher_id, center_id, status) values
    ('rb-teacher', 'rb-center-a', 'active'), ('rb-teacher', 'rb-center-b', 'active');
  insert into public.offerings (id, teacher_id, branch_id, subject_id, status, verified_on) values
    ('rb-group-a', 'rb-teacher', 'rb-branch-a', 'physics', 'published', current_date),
    ('rb-group-b', 'rb-teacher', 'rb-branch-b', 'physics', 'published', current_date);
  insert into public.offering_grades values ('rb-group-a', 'secondary-3'), ('rb-group-b', 'secondary-3');

  insert into public.role_grants (account_id, role, center_id) values
    (ids[4], 'center_owner', 'rb-center-a'),
    (ids[5], 'center_owner', 'rb-center-b');

  insert into public.registration_policies
    (center_id, academic_year_id, enabled, opens_on, closes_on, fee_piasters, submission_limit, hold_hours, cancel_notice_hours)
  values
    ('rb-center-a', year_id, true, current_date - 1, current_date + 30, 10000, 2, 48, 24),
    ('rb-center-b', year_id, true, current_date - 10, current_date - 1, null, 3, 48, 72);

  -- Periods of group A: the main one (quota 2), an overlapping one, a stale quota,
  -- one not open yet, one closed by the center.
  insert into public.booking_periods (id, offering_id, kind, label, starts_on, ends_on, opens_on,
                                      price_piasters, quota, quota_confirmed_on, bookings_open) values
    ('rb-p-main', 'rb-group-a', 'month', 'Main', current_date + 10, current_date + 40, current_date - 1, 80000, 2, current_date, true),
    ('rb-p-overlap', 'rb-group-a', 'month', 'Overlap', current_date + 20, current_date + 50, current_date - 1, 80000, 5, current_date, true),
    ('rb-p-stale', 'rb-group-a', 'month', 'Stale', current_date + 60, current_date + 90, current_date - 1, 80000, 5, current_date - 20, true),
    ('rb-p-later', 'rb-group-a', 'month', 'Later', current_date + 100, current_date + 130, current_date + 5, 80000, 5, current_date, true),
    ('rb-p-closed', 'rb-group-a', 'month', 'Closed', current_date + 140, current_date + 170, current_date - 1, 80000, 5, current_date, false),
    ('rb-p-soon', 'rb-group-b', 'month', 'Soon', current_date + 2, current_date + 30, current_date - 1, 80000, 5, current_date, true);
  insert into public.period_sessions (period_id, session_date, start_time, end_time) values
    ('rb-p-main', current_date + 10, '18:00', '19:30'), ('rb-p-main', current_date + 17, '18:00', '19:30'),
    ('rb-p-overlap', current_date + 20, '18:00', '19:30'),
    ('rb-p-stale', current_date + 60, '18:00', '19:30'),
    ('rb-p-later', current_date + 100, '18:00', '19:30'),
    ('rb-p-closed', current_date + 140, '18:00', '19:30'),
    ('rb-p-soon', current_date + 2, '18:00', '19:30');
end;
$$;

-- ---------------------------------------------------------------------------
-- No real bookings without a written agreement; then open the groups.
-- ---------------------------------------------------------------------------
do $$
begin
  if rb_test.state_of($q$insert into public.group_booking_settings (offering_id, bookings_enabled)
      values ('rb-group-a', true)$q$) <> '23514' then
    raise exception 'a real group was opened for bookings without an agreement';
  end if;
  -- Real test centers take bookings only when the center is verified, has an
  -- agreement in effect and the platform gate is open (migration 29). This
  -- rolled-back test opens them for its own real centers only.
  update public.platform_flags set real_bookings_enabled = true;
  update public.centers set verification_status = 'verified' where id like 'rb-%' and not is_demo;
  insert into public.center_agreements (center_id, reference, signed_on, effective_from, recorded_by)
  select c.id, 'TEST-' || c.id, current_date - 30, current_date - 30, gen_random_uuid()
    from public.centers c where c.id like 'rb-%' and not c.is_demo;
  insert into public.center_registration_authorizations (center_id, open, reason)
  select c.id, true, 'rolled-back test' from public.centers c where c.id like 'rb-%' and not c.is_demo;
  insert into public.group_booking_settings (offering_id, bookings_enabled, requires_registration, agreement_reference)
  values ('rb-group-a', true, true, 'AGR-TEST-A'),
         ('rb-group-b', true, false, 'AGR-TEST-B');
  -- Migration 47: a real class also needs a verified teacher and its own opening.
  update public.teachers set verification_status = 'verified'
   where not is_demo and id in (select o.teacher_id from public.offerings o where o.id like 'rb-%');
  insert into public.class_booking_authorizations (offering_id, state, reason, updated_by)
  select o.id, 'open', 'test fixture', gen_random_uuid() from public.offerings o
   where o.id like 'rb-%' and not o.is_demo;
end;
$$;

-- ---------------------------------------------------------------------------
-- Students: registration, then booking
-- ---------------------------------------------------------------------------
do $$
declare
  j jsonb;
  first_id text;
begin
  set local role authenticated;
  perform rb_test.as_user('s1');

  -- Nothing can be written directly.
  if rb_test.state_of($q$insert into public.registrations (student_id, center_id, academic_year_id, form, consent_at)
      values (auth.uid(), 'rb-center-a', rb_test.year(), '{}', now())$q$) <> '42501' then
    raise exception 'a student inserted a registration directly';
  end if;
  if rb_test.state_of($q$insert into public.bookings (student_id, period_id, hold_ends_at, idempotency_key)
      values (auth.uid(), 'rb-p-main', now() + interval '1 day', 'direct-insert-1')$q$) <> '42501' then
    raise exception 'a student inserted a booking directly';
  end if;

  -- Booking needs a registration first.
  j := rb_test.call($q$select public.request_booking('rb-p-main', 'key-s1-early')$q$);
  if j ->> 'reason' is distinct from 'registration_required' then
    raise exception 'expected registration_required, got %', j;
  end if;

  -- Registration rules.
  j := rb_test.call($q$select public.submit_registration('rb-center-a', rb_test.form(), '', rb_test.key())$q$);
  if j ->> 'reason' is distinct from 'consent_missing' then raise exception 'consent: %', j; end if;
  j := rb_test.call($q$select public.submit_registration('rb-center-a', '"not an object"'::jsonb, 'consent-v1', rb_test.key())$q$);
  if j ->> 'reason' is distinct from 'invalid_form' then raise exception 'form: %', j; end if;
  j := rb_test.call($q$select public.submit_registration('rb-center-a', rb_test.form(), 'consent-v1', rb_test.key())$q$);
  if j ->> 'outcome' is distinct from 'accepted' then raise exception 'submit: %', j; end if;
  perform set_config('rb.reg_s1', j ->> 'registration_id', true);
  j := rb_test.call($q$select public.submit_registration('rb-center-a', rb_test.form(), 'consent-v1', rb_test.key())$q$);
  if j ->> 'reason' is distinct from 'already_active' then raise exception 'one active: %', j; end if;
  if rb_test.count_of($q$select count(*) from public.registrations
       where status = 'pending' and fee_status = 'due' and fee_piasters = 10000$q$) <> 1 then
    raise exception 'the registration is not pending with its fee due';
  end if;
  -- The registration window of center B is closed.
  j := rb_test.call($q$select public.submit_registration('rb-center-b', rb_test.form(), 'consent-v1', rb_test.key())$q$);
  if j ->> 'reason' is distinct from 'window_closed' then raise exception 'window: %', j; end if;

  -- A pending registration may request a booking.
  j := rb_test.call($q$select public.request_booking('rb-p-main', 'key-s1-main')$q$);
  if j ->> 'outcome' is distinct from 'requested' then raise exception 'request: %', j; end if;
  first_id := j ->> 'booking_id';
  perform set_config('rb.book_s1', first_id, true);
  -- The same request again returns the same booking (idempotency).
  j := rb_test.call($q$select public.request_booking('rb-p-main', 'key-s1-main')$q$);
  if j ->> 'booking_id' is distinct from first_id or (j ->> 'replayed')::boolean is not true then
    raise exception 'a replayed request made a second booking: %', j;
  end if;
  -- A second request with a new key for the same period: already booked.
  j := rb_test.call($q$select public.request_booking('rb-p-main', 'key-s1-main-2')$q$);
  if j ->> 'reason' is distinct from 'already_booked' then raise exception 'duplicate: %', j; end if;
  -- An overlapping period of the same group.
  j := rb_test.call($q$select public.request_booking('rb-p-overlap', 'key-s1-overlap')$q$);
  if j ->> 'reason' is distinct from 'overlapping' then raise exception 'overlap: %', j; end if;
  -- Availability codes.
  j := rb_test.call($q$select public.request_booking('rb-p-stale', 'key-s1-stale')$q$);
  if j ->> 'reason' is distinct from 'availability_not_confirmed' then raise exception 'stale: %', j; end if;
  j := rb_test.call($q$select public.request_booking('rb-p-later', 'key-s1-later')$q$);
  if j ->> 'reason' is distinct from 'not_open_yet' then raise exception 'later: %', j; end if;
  j := rb_test.call($q$select public.request_booking('rb-p-closed', 'key-s1-closed')$q$);
  if j ->> 'reason' is distinct from 'closed_by_center' then raise exception 'closed: %', j; end if;

  -- Seats: 1 left of 2 after s1's hold.
  if (select seats_left from public.group_availability('rb-group-a') where period_id = 'rb-p-main') <> 1 then
    raise exception 'expected 1 seat left';
  end if;

  -- s2 takes the last seat; s3 finds none.
  perform rb_test.as_user('s2');
  perform rb_test.call($q$select public.submit_registration('rb-center-a', rb_test.form(), 'consent-v1', rb_test.key())$q$);
  j := rb_test.call($q$select public.request_booking('rb-p-main', 'key-s2-main')$q$);
  if j ->> 'outcome' is distinct from 'requested' then raise exception 's2: %', j; end if;
  perform set_config('rb.book_s2', j ->> 'booking_id', true);
  perform rb_test.as_user('s3');
  perform rb_test.call($q$select public.submit_registration('rb-center-a', rb_test.form(), 'consent-v1', rb_test.key())$q$);
  j := rb_test.call($q$select public.request_booking('rb-p-main', 'key-s3-main')$q$);
  if j ->> 'reason' is distinct from 'no_seats' then raise exception 'expected no_seats: %', j; end if;

  -- A student sees only their own records.
  if rb_test.count_of($q$select count(*) from public.bookings$q$) <> 0
     or rb_test.count_of($q$select count(*) from public.registrations$q$) <> 1 then
    raise exception 's3 sees records that are not theirs';
  end if;
  reset role;
end;
$$;

-- ---------------------------------------------------------------------------
-- An expired hold frees its seat at read time
-- ---------------------------------------------------------------------------
do $$
declare
  j jsonb;
begin
  update public.bookings set hold_ends_at = now() - interval '1 minute'
   where id = current_setting('rb.book_s2')::uuid;
  if (select seats_left from public.group_availability('rb-group-a') where period_id = 'rb-p-main') <> 1 then
    raise exception 'an expired hold still holds a seat';
  end if;
  set local role authenticated;
  perform rb_test.as_user('s3');
  j := rb_test.call($q$select public.request_booking('rb-p-main', 'key-s3-main-2')$q$);
  if j ->> 'outcome' is distinct from 'requested' then raise exception 's3 after expiry: %', j; end if;
  perform set_config('rb.book_s3', j ->> 'booking_id', true);
  -- s2's expired request does not block s2 either, but the seats are gone now.
  perform rb_test.as_user('s2');
  j := rb_test.call($q$select public.request_booking('rb-p-main', 'key-s2-main-2')$q$);
  if j ->> 'reason' is distinct from 'no_seats' then raise exception 's2 again: %', j; end if;
  reset role;
end;
$$;

-- ---------------------------------------------------------------------------
-- Center staff decide, for their own center only
-- ---------------------------------------------------------------------------
do $$
declare
  j jsonb;
begin
  set local role authenticated;

  -- Another center's owner, or a student, cannot decide (same answer as missing).
  perform rb_test.as_user('staff_b');
  j := rb_test.call(format('select public.decide_registration(%L, true, rb_test.version(%L))', current_setting('rb.reg_s1'), current_setting('rb.reg_s1')));
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'B decided A: %', j; end if;
  if rb_test.count_of($q$select count(*) from public.bookings b join public.booking_periods p on p.id = b.period_id
       where p.offering_id = 'rb-group-a'$q$) <> 0 then
    raise exception 'center B sees center A''s bookings';
  end if;
  perform rb_test.as_user('s1');
  j := rb_test.call(format('select public.decide_booking(%L, true)', current_setting('rb.book_s1')));
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'a student decided: %', j; end if;
  if rb_test.state_of($q$update public.bookings set status = 'confirmed'$q$) <> '42501' then
    raise exception 'a student can write a status column';
  end if;

  perform rb_test.as_user('staff_a');
  if rb_test.count_of($q$select count(*) from public.bookings$q$) < 3 then
    raise exception 'center A cannot see its bookings';
  end if;
  -- The booking cannot be confirmed before the registration is.
  j := rb_test.call(format('select public.decide_booking(%L, true)', current_setting('rb.book_s1')));
  if j ->> 'reason' is distinct from 'registration_not_confirmed' then raise exception 'gate: %', j; end if;
  -- Rejecting needs a reason.
  j := rb_test.call(format('select public.decide_registration(%L, false, rb_test.version(%L), %L)', current_setting('rb.reg_s1'), current_setting('rb.reg_s1'), '  '));
  if j ->> 'reason' is distinct from 'reason_required' then raise exception 'reason: %', j; end if;
  j := rb_test.call(format('select public.decide_registration(%L, true, rb_test.version(%L))', current_setting('rb.reg_s1'), current_setting('rb.reg_s1')));
  if j ->> 'status' is distinct from 'confirmed' then raise exception 'confirm reg: %', j; end if;
  j := rb_test.call(format('select public.decide_booking(%L, true)', current_setting('rb.book_s1')));
  if j ->> 'status' is distinct from 'confirmed' then raise exception 'confirm booking: %', j; end if;
  j := rb_test.call(format('select public.decide_booking(%L, true)', current_setting('rb.book_s1')));
  if j ->> 'reason' is distinct from 'not_pending' then raise exception 'twice: %', j; end if;
  reset role;

  -- Confirmation and payment are separate: nothing was charged.
  if (select payment_status from public.bookings where id = current_setting('rb.book_s1')::uuid) <> 'not_applicable' then
    raise exception 'payment status changed with the confirmation';
  end if;

  -- The seat is re-checked at confirmation: the center lowered the quota to 1.
  update public.booking_periods set quota = 1 where id = 'rb-p-main';
  update public.registrations set status = 'confirmed'
   where student_id = current_setting('rb.s3')::uuid;
  set local role authenticated;
  perform rb_test.as_user('staff_a');
  j := rb_test.call(format('select public.decide_booking(%L, true)', current_setting('rb.book_s3')));
  if j ->> 'reason' is distinct from 'no_seats' then raise exception 're-check: %', j; end if;
  reset role;

  -- An expired hold cannot be confirmed.
  update public.booking_periods set quota = 5 where id = 'rb-p-main';
  update public.bookings set hold_ends_at = now() - interval '1 minute'
   where id = current_setting('rb.book_s3')::uuid;
  set local role authenticated;
  perform rb_test.as_user('staff_a');
  j := rb_test.call(format('select public.decide_booking(%L, true)', current_setting('rb.book_s3')));
  if j ->> 'reason' is distinct from 'expired' then raise exception 'expired confirm: %', j; end if;
  reset role;
end;
$$;

-- ---------------------------------------------------------------------------
-- Cancelling: before the notice deadline yes; inside it, contact the center
-- ---------------------------------------------------------------------------
do $$
declare
  j jsonb;
  soon text;
begin
  set local role authenticated;
  perform rb_test.as_user('s1');
  j := rb_test.call(format('select public.cancel_booking(%L)', current_setting('rb.book_s1')));
  if j ->> 'outcome' is distinct from 'canceled' then raise exception 'cancel: %', j; end if;
  j := rb_test.call(format('select public.cancel_booking(%L)', current_setting('rb.book_s1')));
  if j ->> 'reason' is distinct from 'not_cancelable' then raise exception 'cancel twice: %', j; end if;

  -- Group B needs no registration; its policy asks 72 hours' notice and the
  -- period starts in 2 days.
  j := rb_test.call($q$select public.request_booking('rb-p-soon', 'key-s1-soon')$q$);
  if j ->> 'outcome' is distinct from 'requested' then raise exception 'soon: %', j; end if;
  soon := j ->> 'booking_id';
  perform rb_test.as_user('staff_b');
  j := rb_test.call(format('select public.decide_booking(%L, true)', soon));
  if j ->> 'status' is distinct from 'confirmed' then raise exception 'confirm soon: %', j; end if;
  perform rb_test.as_user('s1');
  j := rb_test.call(format('select public.cancel_booking(%L)', soon));
  if j ->> 'outcome' is distinct from 'contact_center' or j ->> 'reason' is distinct from 'deadline_passed' then
    raise exception 'deadline: %', j;
  end if;

  -- Submission limit (center A allows 2 per year): s3 cancels and tries again.
  perform rb_test.as_user('s3');
  perform rb_test.call(format('select public.cancel_registration(%L)',
    (select id from public.registrations where status = 'confirmed' limit 1)));
  j := rb_test.call($q$select public.submit_registration('rb-center-a', rb_test.form(), 'consent-v1', rb_test.key())$q$);
  if j ->> 'outcome' is distinct from 'accepted' then raise exception 'second submission: %', j; end if;
  perform rb_test.call(format('select public.cancel_registration(%L)', j ->> 'registration_id'));
  j := rb_test.call($q$select public.submit_registration('rb-center-a', rb_test.form(), 'consent-v1', rb_test.key())$q$);
  if j ->> 'reason' is distinct from 'submission_limit_reached' then raise exception 'limit: %', j; end if;
  reset role;

  -- Anonymous visitors see periods and seat counts, never bookings.
  set local role anon;
  perform set_config('request.jwt.claims', '', true);
  if rb_test.state_of($q$select 1 from public.bookings$q$) <> '42501' then
    raise exception 'anon can read bookings';
  end if;
  if rb_test.count_of($q$select count(*) from public.booking_periods where id like 'rb-%'$q$) <> 6 then
    raise exception 'anon cannot see the periods of listed groups';
  end if;
  if rb_test.state_of($q$select public.request_booking('rb-p-main', 'anon-key-123')$q$) <> '42501' then
    raise exception 'anon can call request_booking';
  end if;
  reset role;

  raise notice 'registration and booking tests passed';
end;
$$;

rollback;
