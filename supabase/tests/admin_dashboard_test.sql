-- Tests for 20261128000016_admin_foundation.sql, 20261128000017_admin_operations.sql
-- 20261128000018_admin_fixes.sql, 20261128000019_suspension_ban_date.sql and
-- 20261128000020_suspended_students.sql.
-- Everything is rolled back; ids start with "ad-". Look for the notice
-- "admin dashboard tests passed".

begin;

create schema ad_test;
grant usage on schema ad_test to authenticated;
create function ad_test.call(stmt text) returns jsonb language plpgsql as $$
declare j jsonb; begin execute stmt into j; return j; end; $$;
create function ad_test.state_of(stmt text) returns text language plpgsql as $$
begin execute stmt; return '00000'; exception when others then return sqlstate; end; $$;
create function ad_test.count_of(stmt text) returns bigint language plpgsql as $$
declare n bigint; begin execute stmt into n; return n; end; $$;
-- Signs in as [who]; aal2 unless [weak].
create function ad_test.as_user(who text, weak boolean default false) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('ad.' || who), 'role', 'authenticated',
                       'aal', case when weak then 'aal1' else 'aal2' end)::text, true);
end; $$;
grant execute on all functions in schema ad_test to authenticated;

do $$
declare
  names text[] := array['owner', 'staff', 'student', 'newowner', 'newteacher', 'other', 'co_a', 'teacher_x'];
  ids uuid[] := array[gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid(),
                      gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid()];
  born text := (current_date - interval '16 years')::date::text;
  i integer;
  d date;
begin
  for i in 1..8 loop
    insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
    values (ids[i], '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            'ad-' || names[i] || '@example.test', now(),
            jsonb_build_object('first_name', 'Ad', 'second_name', 'Test', 'last_name', initcap(names[i]),
              'date_of_birth', born, 'area_id', 'shoubra', 'system_id', 'thanaweya-amma',
              'grade_id', 'secondary-3', 'track_id', 'ta-science'));
    perform set_config('ad.' || names[i], ids[i]::text, true);
  end loop;
  insert into auth.sessions (id, user_id, created_at) values (gen_random_uuid(), ids[3], now());
  insert into public.role_grants (account_id, role, admin_level) values
    (ids[1], 'thanawia_admin', 'owner'), (ids[2], 'thanawia_admin', 'staff');
  insert into public.centers (id, name, status, is_demo, verification_status) values
    ('ad-a', 'AD A', 'published', true, 'verified');
  insert into public.branches (id, center_id, name, area_id, status, verified_on, is_demo) values
    ('ad-a-1', 'ad-a', 'A one', 'shoubra', 'published', current_date, true);
  insert into public.teachers (id, name, main_subject_id, status, is_demo) values
    ('ad-tx', 'AD Teacher X', 'physics', 'published', true);
  insert into public.teacher_center_affiliations (teacher_id, center_id, status) values ('ad-tx', 'ad-a', 'active');
  insert into public.offerings (id, teacher_id, branch_id, subject_id, status, verified_on, is_demo)
  values ('ad-o', 'ad-tx', 'ad-a-1', 'physics', 'published', current_date, true);
  insert into public.offering_grades values ('ad-o', 'secondary-3');
  insert into public.group_booking_settings (offering_id, bookings_enabled, requires_registration, is_demo)
  values ('ad-o', true, false, true);
  insert into public.booking_periods (id, offering_id, kind, label, starts_on, ends_on, opens_on, price_piasters,
                                      quota, quota_confirmed_on, is_demo)
  values ('ad-p', 'ad-o', 'month', 'AD month', current_date + 7, current_date + 34, current_date - 1, 80000, 4,
          current_date, true);
  for d in select generate_series(current_date + 7, current_date + 34, interval '7 days')::date loop
    insert into public.period_sessions (period_id, session_date, start_time, end_time) values ('ad-p', d, '18:00', '20:00');
  end loop;
  insert into public.role_grants (account_id, role, center_id) values (ids[7], 'center_owner', 'ad-a');
  insert into public.role_grants (account_id, role, teacher_id) values (ids[8], 'teacher', 'ad-tx');
end;
$$;

do $$
declare
  j jsonb;
  w text;
  code text;
  center_id text;
  teacher_id text;
  booking text;
  staff_grant uuid;
begin
  set local role authenticated;

  -- The student books; the center confirms (for the figures below).
  perform ad_test.as_user('student');
  j := ad_test.call($q$select public.request_booking('ad-p', 'ad-key-0001')$q$);
  booking := j ->> 'booking_id';
  perform set_config('ad.booking', booking, true);
  perform ad_test.as_user('co_a');
  j := ad_test.call(format('select public.decide_booking(%L, true)', booking));
  if j ->> 'status' is distinct from 'confirmed' then raise exception 'confirm: %', j; end if;

  -- Only administrators, and only with two-step verification.
  foreach w in array array['student', 'co_a', 'teacher_x'] loop
    perform ad_test.as_user(w);
    if ad_test.call('select public.admin_overview()') ->> 'reason' is distinct from 'not_found'
       or ad_test.call('select public.admin_whoami()') ->> 'is_admin' <> 'false' then
      raise exception '% reached the admin functions', w;
    end if;
  end loop;
  perform ad_test.as_user('owner', true);
  if ad_test.call('select public.admin_overview()') ->> 'reason' is distinct from 'mfa_required' then
    raise exception 'aal1 allowed';
  end if;
  if ad_test.call('select public.admin_whoami()') ->> 'aal' <> 'aal1' then raise exception 'whoami aal'; end if;

  -- Administrators are no longer center members or teachers by default.
  perform ad_test.as_user('owner');
  if public.is_center_member('ad-a') or public.is_teacher_account('ad-tx') then
    raise exception 'administrator bypass still on';
  end if;
  j := ad_test.call(format('select public.decide_booking(%L, false, %L)', booking, 'x'));
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'admin decided a booking: %', j; end if;

  -- Overview: real counts.
  j := ad_test.call('select public.admin_overview()');
  if (j -> 'metrics' ->> 'bookings_confirmed')::int < 1 or (j -> 'metrics' ->> 'students_active')::int < 1 then
    raise exception 'overview: %', j -> 'metrics';
  end if;

  -- Staff administrators: routine work yes, owner-level work no.
  perform ad_test.as_user('staff');
  if ad_test.call($q$select public.admin_invite('thanawia_admin', null, 'x@example.test')$q$) ->> 'reason' <> 'owner_only'
     or ad_test.call($q$select public.admin_set_center_state('ad-a', 'suspend', 'reason here')$q$) ->> 'reason' <> 'owner_only'
     or ad_test.call($q$select public.admin_save_catalog('area', null, '{"name":"X"}')$q$) ->> 'reason' <> 'owner_only'
     or ad_test.call(format('select public.admin_cancel_booking(%L, %L)', booking, 'a long enough reason')) ->> 'reason' <> 'owner_only'
     or ad_test.call(format('select public.admin_set_suspension(%L, true, %L)', current_setting('ad.co_a'), 'reason')) ->> 'reason' <> 'owner_only' then
    raise exception 'staff did owner work';
  end if;
  if ad_test.state_of(format($q$insert into public.role_grants (account_id, role, admin_level) values (%L, 'thanawia_admin', 'owner')$q$,
                             current_setting('ad.staff'))) <> '42501'
     or ad_test.state_of($q$update public.role_grants set admin_level = 'owner'$q$) <> '42501' then
    raise exception 'staff wrote a grant';
  end if;

  -- Center onboarding: draft, verification before publishing, owner invitation.
  j := ad_test.call($q$select public.admin_save_center(null, 'AD New Center', 'Fictional', false)$q$);
  center_id := j ->> 'center_id';
  perform set_config('ad.center', center_id, true);
  if ad_test.call(format('select public.admin_set_center_state(%L, %L, null)', center_id, 'publish')) ->> 'reason' <> 'not_verified' then
    raise exception 'published unverified';
  end if;
  if ad_test.call(format('select public.admin_set_center_state(%L, %L, null)', center_id, 'verify')) ->> 'outcome' <> 'saved'
     or ad_test.call(format('select public.admin_set_center_state(%L, %L, null)', center_id, 'publish')) ->> 'outcome' <> 'saved' then
    raise exception 'verify and publish';
  end if;
  -- Phones: a demo listing never gets one (a clear refusal, migration 18).
  if ad_test.call($q$select public.admin_add_contact('center', 'ad-a', 'call', '+201001234567')$q$) ->> 'reason' <> 'demo_no_contact'
     or ad_test.call(format('select public.admin_add_contact(%L, %L, %L, %L)', 'center', center_id, 'call', '12345')) ->> 'reason' <> 'invalid_phone'
     or ad_test.call(format('select public.admin_add_contact(%L, %L, %L, %L)', 'center', center_id, 'whatsapp', '+20 100 123 4567')) ->> 'outcome' <> 'saved' then
    raise exception 'contacts';
  end if;
  j := ad_test.call(format('select public.admin_invite(%L, %L, %L)', 'center_owner', center_id, ' AD-NewOwner@example.test '));
  code := j ->> 'code';
  if code is null then raise exception 'owner invite: %', j; end if;
  perform ad_test.as_user('other');
  if ad_test.call(format('select public.accept_invitation(%L)', code)) ->> 'reason' <> 'invalid_code' then
    raise exception 'another account accepted the owner invitation';
  end if;
  perform ad_test.as_user('newowner');
  j := ad_test.call(format('select public.accept_staff_invitation(%L)', code));
  if j ->> 'outcome' <> 'joined' or j ->> 'role' <> 'center_owner' then raise exception 'owner accept: %', j; end if;
  if not public.is_center_owner(center_id) or public.is_admin() then raise exception 'owner scope'; end if;
  if ad_test.call(format('select public.accept_invitation(%L)', code)) ->> 'reason' <> 'invalid_code' then
    raise exception 'used twice';
  end if;

  -- Teacher onboarding: profile, invitation, one account per teacher.
  perform ad_test.as_user('staff');
  if ad_test.call($q$select public.admin_save_teacher(null, 'AD New Teacher', 'no-such-subject', null, false)$q$) ->> 'reason' <> 'invalid_subject' then
    raise exception 'bad subject';
  end if;
  j := ad_test.call($q$select public.admin_save_teacher(null, 'AD New Teacher', 'math', 'Bio', false)$q$);
  teacher_id := j ->> 'teacher_id';
  code := ad_test.call(format('select public.admin_invite(%L, %L, %L)', 'teacher', teacher_id, 'ad-newteacher@example.test')) ->> 'code';
  perform ad_test.as_user('newteacher');
  j := ad_test.call(format('select public.accept_invitation(%L)', code));
  if j ->> 'role' <> 'teacher' or not public.is_teacher_account(teacher_id) then raise exception 'teacher accept: %', j; end if;
  -- account_id is not readable by any client since migration 43.
  reset role;
  if (select t.account_id::text from public.teachers t where t.id = teacher_id)
     is distinct from current_setting('ad.newteacher') then
    raise exception 'account not linked';
  end if;
  perform ad_test.as_user('staff');
  if ad_test.call(format('select public.admin_invite(%L, %L, %L)', 'teacher', teacher_id, 'ad-other@example.test')) ->> 'reason'
     <> 'teacher_already_linked' then
    raise exception 'second account for one teacher';
  end if;

  -- Suspending a center keeps its bookings and refuses new requests.
  perform ad_test.as_user('owner');
  j := ad_test.call($q$select public.admin_center_impact('ad-a')$q$);
  if (j ->> 'bookings_confirmed')::int <> 1 or (j ->> 'classes_listed')::int <> 1 then raise exception 'impact: %', j; end if;
  if ad_test.call($q$select public.admin_set_center_state('ad-a', 'suspend', '')$q$) ->> 'reason' <> 'reason_required' then
    raise exception 'suspend without reason';
  end if;
  if ad_test.call($q$select public.admin_set_center_state('ad-a', 'suspend', 'Agreement expired')$q$) ->> 'outcome' <> 'saved' then
    raise exception 'suspend center';
  end if;
  reset role;
  if (select status from public.bookings where id = current_setting('ad.booking')::uuid) <> 'confirmed'
     or (select status from public.centers where id = 'ad-a') <> 'unlisted' then
    raise exception 'suspension changed bookings or status';
  end if;
  set local role authenticated;
  perform ad_test.as_user('other');
  if ad_test.state_of($q$select public.request_booking('ad-p', 'ad-key-0002')$q$) <> '23514' then
    raise exception 'booking accepted in a suspended center';
  end if;
  perform ad_test.as_user('owner');
  if ad_test.call($q$select public.admin_set_center_state('ad-a', 'reactivate', 'Agreement renewed')$q$) ->> 'outcome' <> 'saved' then
    raise exception 'reactivate';
  end if;
  reset role;
  if (select status from public.centers where id = 'ad-a') <> 'published' then raise exception 'status not restored'; end if;
  set local role authenticated;

  -- A suspended teacher loses Teacher Dashboard access.
  perform ad_test.as_user('owner');
  perform ad_test.call($q$select public.admin_set_teacher_state('ad-tx', 'suspend', 'Identity review')$q$);
  perform ad_test.as_user('teacher_x');
  if public.is_teacher_account('ad-tx') then raise exception 'suspended teacher still in'; end if;
  perform ad_test.as_user('owner');
  perform ad_test.call($q$select public.admin_set_teacher_state('ad-tx', 'reactivate', 'Review done')$q$);

  -- Account suspension: roles end, Auth ban, sessions end; nobody suspends themselves.
  if ad_test.call(format('select public.admin_set_suspension(%L, true, %L)', current_setting('ad.owner'), 'test')) ->> 'reason' <> 'not_yourself' then
    raise exception 'self suspension';
  end if;
  if ad_test.call(format('select public.admin_set_suspension(%L, true, %L)', current_setting('ad.co_a'), 'Policy breach')) ->> 'outcome' <> 'suspended' then
    raise exception 'suspend owner account';
  end if;
  perform ad_test.as_user('co_a');
  if public.is_center_member('ad-a') then raise exception 'suspended member still in'; end if;
  perform ad_test.as_user('staff');
  if ad_test.call(format('select public.admin_set_suspension(%L, true, %L)', current_setting('ad.student'), 'Spam')) ->> 'outcome' <> 'suspended' then
    raise exception 'staff suspends a student';
  end if;
  reset role;
  if (select banned_until from auth.users where id = current_setting('ad.student')::uuid) is null
     or not isfinite((select banned_until from auth.users where id = current_setting('ad.student')::uuid)) then
    raise exception 'not banned, or banned with a date Auth cannot read';
  end if;
  set local role authenticated;
  perform ad_test.as_user('owner');
  perform ad_test.call(format('select public.admin_set_suspension(%L, false, %L)', current_setting('ad.student'), 'Resolved'));
  perform ad_test.call(format('select public.admin_set_suspension(%L, false, %L)', current_setting('ad.co_a'), 'Resolved'));
  reset role;
  if (select banned_until from auth.users where id = current_setting('ad.student')::uuid) is not null then
    raise exception 'not unbanned';
  end if;
  set local role authenticated;

  -- Administrators: invited by an owner, always staff; the last owner stays.
  perform ad_test.as_user('owner');
  code := ad_test.call($q$select public.admin_invite('thanawia_admin', null, 'ad-other@example.test')$q$) ->> 'code';
  perform ad_test.as_user('other');
  j := ad_test.call(format('select public.accept_invitation(%L)', code));
  if j ->> 'role' <> 'thanawia_admin' or not public.is_admin() or public.is_platform_owner() then
    raise exception 'admin invite: %', j;
  end if;
  perform ad_test.as_user('owner');
  select (r ->> 'id')::uuid into staff_grant
    from jsonb_array_elements(ad_test.call($q$select public.admin_grants('thanawia_admin', 'active', 'ad-staff', 0, 10)$q$) -> 'rows') r;
  if ad_test.call(format('select public.admin_set_admin_level(%L, %L, %L)', staff_grant, 'owner', 'Second owner')) ->> 'outcome' <> 'saved' then
    raise exception 'raise to owner';
  end if;
  perform ad_test.as_user('staff');
  -- staff is now an owner and revokes the first owner; then the last owner stays.
  j := ad_test.call(format($q$select public.admin_revoke_grant((select id from public.role_grants
         where account_id = %L and role = 'thanawia_admin'), 'Rotation')$q$, current_setting('ad.owner')));
  if j ->> 'outcome' <> 'revoked' then raise exception 'revoke owner: %', j; end if;
  perform ad_test.as_user('owner');
  if ad_test.call('select public.admin_overview()') ->> 'reason' <> 'not_found' then raise exception 'revoked admin still in'; end if;
  perform ad_test.as_user('other');
  j := ad_test.call(format('select public.admin_set_admin_level(%L, %L, %L)', staff_grant, 'staff', 'x'));
  if j ->> 'reason' <> 'owner_only' then raise exception 'staff demoted an owner: %', j; end if;
  perform ad_test.as_user('staff');
  if ad_test.call(format('select public.admin_set_suspension(%L, true, %L)', current_setting('ad.staff'), 'Test reason')) ->> 'reason' <> 'not_yourself'
     or ad_test.call(format('select public.admin_revoke_grant(%L, %L)', staff_grant, 'Test reason')) ->> 'reason' <> 'not_yourself' then
    raise exception 'last owner removed';
  end if;

  -- The exceptional cancellation: owner, reason, seat back.
  j := ad_test.call(format('select public.admin_cancel_booking(%L, %L)', booking, 'short'));
  if j ->> 'reason' <> 'reason_required' then raise exception 'cancel reason: %', j; end if;
  j := ad_test.call(format('select public.admin_cancel_booking(%L, %L)', booking, 'Duplicate account, confirmed by phone'));
  if j ->> 'outcome' <> 'canceled' then raise exception 'cancel: %', j; end if;
  if (select seats_left from public.group_availability('ad-o') where period_id = 'ad-p') <> 4 then raise exception 'seat not back'; end if;
  j := ad_test.call(format('select public.admin_booking_detail(%L)', booking));
  if j -> 'booking' ->> 'status' <> 'canceled' or jsonb_array_length(j -> 'booking' -> 'history') < 1 then
    raise exception 'booking detail: %', j;
  end if;

  -- A suspended account's still-valid token sends no new request
  -- (migration 20); once reactivated, it can request again.
  perform ad_test.call(format('select public.admin_set_suspension(%L, true, %L)', current_setting('ad.student'), 'Second check'));
  perform ad_test.as_user('student');
  if ad_test.state_of($q$select public.request_booking('ad-p', 'ad-key-0003')$q$) <> '23514' then
    raise exception 'a suspended student requested a booking';
  end if;
  perform ad_test.as_user('staff');
  perform ad_test.call(format('select public.admin_set_suspension(%L, false, %L)', current_setting('ad.student'), 'Resolved'));
  perform ad_test.as_user('student');
  if ad_test.call($q$select public.request_booking('ad-p', 'ad-key-0004')$q$) ->> 'outcome' <> 'requested' then
    raise exception 'a reactivated student could not request';
  end if;
  perform ad_test.as_user('staff');

  -- Catalog: deactivate instead of delete; new uses refused, old ones kept.
  j := ad_test.call($q$select public.admin_save_catalog('area', null, '{"name":"AD Area","governorate":"Giza"}')$q$);
  perform set_config('ad.area', j ->> 'id', true);
  if ad_test.call(format('select public.admin_set_catalog_active(%L, %L, false)', 'area', 'shoubra')) ->> 'outcome' <> 'saved' then
    raise exception 'deactivate';
  end if;
  reset role;
  if (select count(*) from public.student_profiles where area_id = 'shoubra') = 0 then raise exception 'profiles lost'; end if;
  if ad_test.state_of(format($q$insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data)
       values (gen_random_uuid(), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
               'ad-late@example.test', jsonb_build_object('first_name', 'Ad', 'second_name', 'Late', 'last_name', 'Late',
               'date_of_birth', %L, 'area_id', 'shoubra', 'system_id', 'thanaweya-amma', 'grade_id', 'secondary-3',
               'track_id', 'ta-science'))$q$, (current_date - interval '16 years')::date)) <> '23514' then
    raise exception 'inactive area accepted for a new student';
  end if;
  update public.student_profiles set first_name = 'Renamed' where id = current_setting('ad.student')::uuid;

  -- The audit log is append-only and private to administrators.
  if ad_test.state_of($q$update public.audit_log set reason = 'x'$q$) <> '42501'
     or ad_test.state_of($q$delete from public.audit_log$q$) <> '42501' then
    raise exception 'audit log changed';
  end if;
  set local role authenticated;
  perform ad_test.as_user('newowner');
  if ad_test.count_of($q$select count(*) from public.audit_log where center_id is null$q$) <> 0 then
    raise exception 'a center owner reads admin entries';
  end if;
  perform ad_test.as_user('staff');
  j := ad_test.call($q$select public.admin_audit_log(null, 'cancel', null, null, null, 0, 10)$q$);
  if (j ->> 'total')::int <> 1 or j -> 'rows' -> 0 ->> 'reason' <> 'Duplicate account, confirmed by phone' then
    raise exception 'audit read: %', j;
  end if;
  if ad_test.count_of($q$select count(*) from public.audit_log a where a.details::text ~* '[0-9A-F]{5}-[0-9A-F]{5}-[0-9A-F]{5}-[0-9A-F]{5}'$q$) <> 0 then
    raise exception 'a code reached the audit log';
  end if;
  j := ad_test.call(format('select public.admin_student_detail(%L)', current_setting('ad.student')));
  if j -> 'student' ? 'date_of_birth'
     or (ad_test.call($q$select public.admin_audit_log(null, 'view', 'student', null, null, 0, 10)$q$) ->> 'total')::int <> 1 then
    raise exception 'student detail: %', j;
  end if;

  -- Lists and reports answer.
  if (ad_test.call($q$select public.admin_students('', 'all', 0, 5)$q$) ->> 'total')::int < 1
     or ad_test.call($q$select public.admin_centers('AD', 'all', 0, 5)$q$) ->> 'outcome' <> 'page'
     or ad_test.call($q$select public.admin_teachers('AD', 'all', 0, 5)$q$) ->> 'outcome' <> 'page'
     or ad_test.call($q$select public.admin_bookings('', 'canceled', null, 0, 5)$q$) ->> 'outcome' <> 'page'
     or ad_test.call($q$select public.admin_classes('', null, 'all', 0, 5)$q$) ->> 'outcome' <> 'page'
     or ad_test.call($q$select public.admin_registrations('', 'all', null, 0, 5)$q$) ->> 'outcome' <> 'page'
     or ad_test.call($q$select public.admin_branches('', null, 0, 5)$q$) ->> 'outcome' <> 'page'
     or ad_test.call($q$select public.admin_invitations('all', 'all', 0, 5)$q$) ->> 'outcome' <> 'page'
     or ad_test.call('select public.admin_catalog()') ->> 'outcome' <> 'catalog'
     or ad_test.call('select public.admin_queues()') ->> 'outcome' <> 'queues'
     or ad_test.call('select public.admin_system_status()') ->> 'outcome' <> 'status' then
    raise exception 'a list failed';
  end if;
  j := ad_test.call(format('select public.admin_report(%L, %L, null, null)', current_date - 30, current_date));
  if (j -> 'requests' ->> 'requests')::int < 1 or (j -> 'requests' ->> 'canceled')::int < 1 then
    raise exception 'report: %', j -> 'requests';
  end if;
  reset role;
  raise notice 'admin dashboard tests passed';
end;
$$;

rollback;
