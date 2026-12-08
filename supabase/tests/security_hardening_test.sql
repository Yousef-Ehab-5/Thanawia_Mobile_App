-- Tests for 20261129000024_suspension_and_hardening.sql (Phase 7E): a
-- suspended account with a still-valid token reads and changes nothing of its
-- own (others can still act on its records, and it can delete itself);
-- lifting the suspension gives everything back; invitation codes stop after
-- 10 failed attempts an hour; class_catalog and trigger functions have only
-- the rights they need. Rolled back; ids start with "sh-". Look for the
-- notice "security hardening tests passed".

begin;

create schema sh_test;
grant usage on schema sh_test to anon, authenticated;
create function sh_test.call(stmt text) returns jsonb language plpgsql as $$
declare j jsonb; begin execute stmt into j; return j; end; $$;
create function sh_test.state_of(stmt text) returns text language plpgsql as $$
begin execute stmt; return '00000'; exception when others then return sqlstate; end; $$;
create function sh_test.count_of(stmt text) returns bigint language plpgsql as $$
declare n bigint; begin execute stmt into n; return n; end; $$;
create function sh_test.as_user(who text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('sh.' || who), 'role', 'authenticated')::text, true);
end; $$;
create function sh_test.form() returns jsonb language sql stable as $$
  select '{"student_name":"Test Student","grade_id":"secondary-3","area_id":"shoubra",
           "guardian_name":"Test Guardian","guardian_phone":"01012345678"}'::jsonb
$$;
grant execute on all functions in schema sh_test to anon, authenticated;

do $$
declare
  names text[] := array['s1', 'owner', 'invitee', 'other'];
  ids uuid[] := array[gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid()];
  born text := (current_date - interval '16 years')::date::text;
  year_id text;
  i integer;
begin
  for i in 1..4 loop
    insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
    values (ids[i], '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            'sh-' || names[i] || '@example.test', now(),
            jsonb_build_object('first_name', 'Sh', 'second_name', 'Test', 'last_name', initcap(names[i]),
              'date_of_birth', born, 'area_id', 'shoubra', 'system_id', 'thanaweya-amma',
              'grade_id', 'secondary-3', 'track_id', 'ta-science'));
    perform set_config('sh.' || names[i], ids[i]::text, true);
  end loop;
  select y.id into year_id from public.academic_years y
   where y.starts_on <= current_date and current_date + 170 <= y.ends_on;
  if year_id is null then
    insert into public.academic_years (id, label, starts_on, ends_on)
    values ('sh-year', 'SH test year', current_date, current_date + 200);
    year_id := 'sh-year';
  end if;
  insert into public.centers (id, name, status) values ('sh-c', 'SH Center', 'published');
  insert into public.branches (id, center_id, name, area_id, status, verified_on) values
    ('sh-c-1', 'sh-c', 'A', 'shoubra', 'published', current_date);
  insert into public.teachers (id, name, main_subject_id, status)
  values ('sh-t', 'SH Teacher', 'physics', 'published');
  insert into public.teacher_center_affiliations (teacher_id, center_id, status) values ('sh-t', 'sh-c', 'active');
  insert into public.offerings (id, teacher_id, branch_id, subject_id, status, verified_on)
  values ('sh-g', 'sh-t', 'sh-c-1', 'physics', 'published', current_date);
  insert into public.offering_grades values ('sh-g', 'secondary-3');
  insert into public.role_grants (account_id, role, center_id) values (ids[2], 'center_owner', 'sh-c');
  insert into public.registration_policies
    (center_id, academic_year_id, enabled, opens_on, closes_on, fee_piasters, submission_limit, hold_hours, cancel_notice_hours)
  values ('sh-c', year_id, true, current_date - 1, current_date + 30, null, 3, 48, 24);
  -- Real test centers take bookings only when the center is verified, has an
  -- agreement in effect and the platform gate is open (migration 29). This
  -- rolled-back test opens them for its own real centers only.
  update public.platform_flags set real_bookings_enabled = true;
  update public.centers set verification_status = 'verified' where id like 'sh-%' and not is_demo;
  insert into public.center_agreements (center_id, reference, signed_on, effective_from, recorded_by)
  select c.id, 'TEST-' || c.id, current_date - 30, current_date - 30, gen_random_uuid()
    from public.centers c where c.id like 'sh-%' and not c.is_demo;
  insert into public.center_registration_authorizations (center_id, open, reason)
  select c.id, true, 'rolled-back test' from public.centers c where c.id like 'sh-%' and not c.is_demo;
  insert into public.group_booking_settings (offering_id, bookings_enabled, requires_registration, agreement_reference)
  values ('sh-g', true, true, 'AGR-SH');
  -- Migration 47: a real class also needs a verified teacher and its own opening.
  update public.teachers set verification_status = 'verified'
   where not is_demo and id in (select o.teacher_id from public.offerings o where o.id like 'sh-%');
  insert into public.class_booking_authorizations (offering_id, state, reason, updated_by)
  select o.id, 'open', 'test fixture', gen_random_uuid() from public.offerings o
   where o.id like 'sh-%' and not o.is_demo;
  insert into public.booking_periods (id, offering_id, kind, label, starts_on, ends_on, opens_on,
                                      price_piasters, quota, quota_confirmed_on, bookings_open) values
    ('sh-p', 'sh-g', 'month', 'One', current_date + 10, current_date + 40, current_date - 1, 80000, 5, current_date, true),
    ('sh-q', 'sh-g', 'month', 'Two', current_date + 60, current_date + 90, current_date - 1, 80000, 5, current_date, true);
  insert into public.period_sessions (period_id, session_date, start_time, end_time) values
    ('sh-p', current_date + 10, '18:00', '19:30'), ('sh-q', current_date + 60, '18:00', '19:30');
end;
$$;

-- A student with a registration and two bookings, then suspended.
do $$
declare
  j jsonb;
begin
  set local role authenticated;
  perform sh_test.as_user('s1');
  j := sh_test.call($q$select public.submit_registration('sh-c', sh_test.form(), 'consent-v1', 'sh-reg-key-1')$q$);
  perform set_config('sh.reg', j ->> 'registration_id', true);
  j := sh_test.call($q$select public.request_booking('sh-p', 'sh-book-key-1')$q$);
  perform set_config('sh.b1', j ->> 'booking_id', true);
  j := sh_test.call($q$select public.request_booking('sh-q', 'sh-book-key-2')$q$);
  perform set_config('sh.b2', j ->> 'booking_id', true);
  -- The owner confirms the registration and the first booking.
  perform sh_test.as_user('owner');
  perform sh_test.call(format('select public.decide_registration(%L, true, 1)', current_setting('sh.reg')));
  j := sh_test.call(format('select public.decide_booking(%L, true)', current_setting('sh.b1')));
  if j ->> 'status' <> 'confirmed' then raise exception 'setup confirm: %', j; end if;
  reset role;
  insert into public.session_changes (period_id, old_date, old_start, new_date, new_start, new_end, reason)
  values ('sh-p', current_date + 10, '18:00', current_date + 11, '18:00', '19:30', 'Room change');

  -- Active: the student reads everything of their own.
  set local role authenticated;
  perform sh_test.as_user('s1');
  if sh_test.count_of('select count(*) from public.bookings') <> 2
     or sh_test.count_of('select count(*) from public.registrations') <> 1
     or sh_test.count_of('select count(*) from public.student_profiles') <> 1
     or sh_test.count_of('select count(*) from public.student_events') < 3
     or sh_test.count_of('select count(*) from public.session_changes') <> 1 then
    raise exception 'an active student cannot read their own records';
  end if;
  reset role;

  insert into public.account_suspensions (account_id, reason) values (current_setting('sh.s1')::uuid, 'Test suspension');

  set local role authenticated;
  perform sh_test.as_user('s1');
  if sh_test.count_of('select count(*) from public.bookings') <> 0
     or sh_test.count_of('select count(*) from public.registrations') <> 0
     or sh_test.count_of('select count(*) from public.student_profiles') <> 0
     or sh_test.count_of('select count(*) from public.student_events') <> 0
     or sh_test.count_of('select count(*) from public.session_changes') <> 0
     or sh_test.count_of('select count(*) from public.role_grants') <> 0 then
    raise exception 'a suspended account read its own records';
  end if;
  if sh_test.count_of($q$with u as (update public.student_profiles set area_id = 'ain-shams' returning 1) select count(*) from u$q$) <> 0 then
    raise exception 'a suspended account updated its profile';
  end if;
  if public.my_lifecycle_history('booking', current_setting('sh.b1')::uuid) ->> 'reason' <> 'not_found' then
    raise exception 'a suspended account read its history';
  end if;
  if sh_test.state_of(format('select public.cancel_booking(%L)', current_setting('sh.b1'))) <> '23514'
     or sh_test.state_of(format('select public.update_registration_contact(%L, %L::jsonb)',
          current_setting('sh.reg'), '{"school":"New School"}')) <> '23514'
     or sh_test.state_of(format('select public.request_registration_correction(%L, %L::jsonb, %L)',
          current_setting('sh.reg'), sh_test.form(), 'Spelling')) <> '23514'
     or sh_test.state_of(format('select public.cancel_registration(%L)', current_setting('sh.reg'))) <> '23514' then
    raise exception 'a suspended account changed its records';
  end if;
  -- (New requests of a suspended account are refused by migration 20; tested
  -- in admin_dashboard_test.sql.)

  -- Others still act on the suspended student's records.
  perform sh_test.as_user('owner');
  if sh_test.count_of(format('select count(*) from public.bookings where id = %L', current_setting('sh.b2'))) <> 1 then
    raise exception 'the center lost sight of a suspended student booking';
  end if;
  j := sh_test.call(format('select public.decide_booking(%L, false, %L)', current_setting('sh.b2'), 'Group closed'));
  if j ->> 'status' <> 'rejected' then raise exception 'center decision on a suspended student: %', j; end if;
  reset role;

  -- Lifted: everything is back.
  update public.account_suspensions set lifted_at = now(), lift_reason = 'Test over'
   where account_id = current_setting('sh.s1')::uuid and lifted_at is null;
  set local role authenticated;
  perform sh_test.as_user('s1');
  if sh_test.count_of('select count(*) from public.bookings') <> 2
     or public.my_lifecycle_history('booking', current_setting('sh.b1')::uuid) ->> 'outcome' <> 'history' then
    raise exception 'reactivation did not give the records back';
  end if;
  j := sh_test.call(format('select public.update_registration_contact(%L, %L::jsonb)',
                           current_setting('sh.reg'), '{"school":"New School"}'));
  if j ->> 'outcome' <> 'accepted' then raise exception 'reactivated change: %', j; end if;
  reset role;
end;
$$;

-- Invitation codes: 10 failures an hour, then refused even with the right code.
do $$
declare
  j jsonb;
  i integer;
begin
  insert into public.role_invitations (role, center_id, email, code_hash, invited_by, expires_at)
  values ('center_owner', 'sh-c', 'sh-invitee@example.test',
          public.invitation_code_hash('SHAAA-BBBBB-CCCCC-DDDDD'), current_setting('sh.owner')::uuid,
          now() + interval '7 days');
  set local role authenticated;
  perform sh_test.as_user('invitee');
  for i in 1..10 loop
    j := sh_test.call(format('select public.accept_invitation(%L)', 'WRONG-' || i));
    if j ->> 'reason' <> 'invalid_code' then raise exception 'attempt %: %', i, j; end if;
  end loop;
  j := sh_test.call($q$select public.accept_invitation('SHAAA-BBBBB-CCCCC-DDDDD')$q$);
  if j ->> 'reason' <> 'too_many_attempts' then raise exception 'not limited: %', j; end if;
  j := sh_test.call($q$select public.accept_staff_invitation('SHAAA-BBBBB-CCCCC-DDDDD')$q$);
  if j ->> 'reason' <> 'too_many_attempts' then raise exception 'staff path not limited: %', j; end if;
  -- Another account is not affected; the old body is not callable.
  perform sh_test.as_user('other');
  j := sh_test.call($q$select public.accept_invitation('SHAAA-BBBBB-CCCCC-DDDDD')$q$);
  if j ->> 'reason' <> 'invalid_code' then raise exception 'other account: %', j; end if;
  if sh_test.state_of($q$select public.accept_invitation_unlimited('X')$q$) <> '42501'
     or sh_test.state_of('select count(*) from public.invitation_attempts') <> '42501' then
    raise exception 'the limit can be bypassed';
  end if;
  reset role;
  -- An hour later the right code works (attempts older than an hour do not count).
  update public.invitation_attempts set at = now() - interval '61 minutes'
   where account_id = current_setting('sh.invitee')::uuid;
  set local role authenticated;
  perform sh_test.as_user('invitee');
  j := sh_test.call($q$select public.accept_invitation('SHAAA-BBBBB-CCCCC-DDDDD')$q$);
  if j ->> 'outcome' <> 'joined' then raise exception 'valid code after the hour: %', j; end if;
  -- Replay: the same code again, by the same account or by another, is refused
  -- with the one answer, and grants nothing more.
  j := sh_test.call($q$select public.accept_invitation('SHAAA-BBBBB-CCCCC-DDDDD')$q$);
  if j ->> 'reason' <> 'invalid_code' then raise exception 'replay by the same account: %', j; end if;
  perform sh_test.as_user('other');
  j := sh_test.call($q$select public.accept_invitation('SHAAA-BBBBB-CCCCC-DDDDD')$q$);
  if j ->> 'reason' <> 'invalid_code' then raise exception 'replay by another account: %', j; end if;
  reset role;
  if (select count(*) from public.role_grants
       where account_id = current_setting('sh.invitee')::uuid and center_id = 'sh-c') <> 1
     or exists (select 1 from public.role_grants where account_id = current_setting('sh.other')::uuid) then
    raise exception 'a replayed code granted a role';
  end if;
  -- Expired: a code past its 7 days is refused, for the invited email too.
  insert into public.role_invitations (role, center_id, email, code_hash, invited_by, created_at, expires_at)
  values ('center_owner', 'sh-c', 'sh-other@example.test',
          public.invitation_code_hash('SHEEE-XXXXX-PPPPP-IIIII'), current_setting('sh.owner')::uuid,
          now() - interval '8 days', now() - interval '1 day');
  set local role authenticated;
  perform sh_test.as_user('other');
  j := sh_test.call($q$select public.accept_invitation('SHEEE-XXXXX-PPPPP-IIIII')$q$);
  if j ->> 'reason' <> 'invalid_code' then raise exception 'expired code accepted: %', j; end if;
  reset role;
  if exists (select 1 from public.role_grants where account_id = current_setting('sh.other')::uuid) then
    raise exception 'an expired code granted a role';
  end if;
end;
$$;

-- Privilege hygiene.
do $$
declare
  j jsonb;
begin
  if (select prosecdef from pg_proc where oid = 'public.class_catalog()'::regprocedure) then
    raise exception 'class_catalog still runs with elevated rights';
  end if;
  set local role anon;
  j := public.class_catalog();
  if j ->> 'outcome' <> 'catalog' or jsonb_array_length(j -> 'systems') < 2 then
    raise exception 'class_catalog as a visitor: %', j;
  end if;
  reset role;
  set local role authenticated;
  if sh_test.state_of('select public.touch_updated_at()') <> '42501'
     or sh_test.state_of('select public.validate_offering()') <> '42501' then
    raise exception 'a trigger function is callable';
  end if;
  reset role;
  raise notice 'security hardening tests passed';
end;
$$;

rollback;
