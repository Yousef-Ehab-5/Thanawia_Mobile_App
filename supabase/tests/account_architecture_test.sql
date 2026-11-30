-- Tests for 20261130000028_account_architecture.sql: an account is a person;
-- a student profile exists only for students; only active students register
-- or book; old profiles under review are kept and decided by an
-- administrator; metadata never carries roles. Rolled back; emails start with
-- "aa-". Look for the notice "account architecture tests passed".

begin;

create schema aa_test;
grant usage on schema aa_test to anon, authenticated;
create function aa_test.state_of(stmt text) returns text language plpgsql as $$
begin execute stmt; return '00000'; exception when others then return sqlstate; end; $$;
create function aa_test.call(stmt text) returns jsonb language plpgsql as $$
declare j jsonb; begin execute stmt into j; return j; end; $$;
create function aa_test.count_of(stmt text) returns bigint language plpgsql as $$
declare n bigint; begin execute stmt into n; return n; end; $$;
create function aa_test.as_user(who uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', who, 'role', 'authenticated', 'aal', 'aal2')::text, true);
end; $$;
create function aa_test.new_user(email text, meta jsonb) returns uuid language plpgsql as $$
declare id uuid := gen_random_uuid();
begin
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
  values (id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', email, now(), meta);
  return id;
end; $$;
grant execute on all functions in schema aa_test to anon, authenticated;

do $$
declare
  born text := (current_date - interval '16 years')::date::text;
  student_meta jsonb;
  bare uuid;
  staff uuid;
  student uuid;
  legacy uuid;
  admin uuid;
  j jsonb;
  year_id text;
begin
  student_meta := jsonb_build_object('account_kind', 'student', 'first_name', 'Aa', 'second_name', 'Test',
    'last_name', 'Student', 'date_of_birth', born, 'area_id', 'shoubra', 'system_id', 'thanaweya-amma',
    'grade_id', 'secondary-3', 'track_id', 'ta-science', 'whatsapp_number', '010 1234 5678');

  -- 1. No metadata (Supabase dashboard): an account, no student profile, no role.
  bare := aa_test.new_user('aa-bare@example.test', null);
  if not exists (select 1 from public.account_profiles where id = bare)
     or exists (select 1 from public.student_profiles where id = bare)
     or exists (select 1 from public.role_grants where account_id = bare) then
    raise exception 'a bare account was not created as a person only';
  end if;

  -- 2. Dashboard activation: name and phone only; metadata cleared; no role,
  -- even if the metadata claims one.
  staff := aa_test.new_user('aa-staff@example.test',
    '{"account_kind": "staff", "full_name": "  Aa   Staff  Member ", "phone": "01012345678",
      "role": "thanawia_admin", "admin_level": "owner"}');
  if (select full_name || '|' || phone from public.account_profiles where id = staff) <> 'Aa Staff Member|+201012345678'
     or exists (select 1 from public.student_profiles where id = staff)
     or exists (select 1 from public.role_grants where account_id = staff)
     or (select raw_user_meta_data ?| array['full_name', 'phone', 'account_kind'] from auth.users where id = staff) then
    raise exception 'staff activation: %', (select to_jsonb(a) from public.account_profiles a where id = staff);
  end if;

  -- 3. A student sign-up needs the WhatsApp number and valid school details.
  if aa_test.state_of(format($q$select aa_test.new_user('aa-nowa@example.test', %L)$q$,
       student_meta - 'whatsapp_number')) <> '23514' then
    raise exception 'a student sign-up without WhatsApp was accepted';
  end if;
  if aa_test.state_of(format($q$select aa_test.new_user('aa-old@example.test', %L)$q$,
       student_meta || jsonb_build_object('date_of_birth', (current_date - interval '40 years')::date::text))) <> '23514'
     or aa_test.state_of(format($q$select aa_test.new_user('aa-track@example.test', %L)$q$,
       student_meta - 'track_id')) <> '23514' then
    raise exception 'invalid student details were accepted';
  end if;
  if aa_test.state_of(format($q$select aa_test.new_user('aa-phone@example.test', %L)$q$,
       '{"full_name": "Aa Bad Phone", "phone": "12"}')) <> '23514' then
    raise exception 'an invalid phone was accepted';
  end if;

  -- 4. A valid student sign-up: an active student profile, nothing left in metadata.
  student := aa_test.new_user('aa-student@example.test', student_meta);
  if (select status || '|' || whatsapp_number from public.student_profiles where id = student) <> 'active|+201012345678'
     or (select full_name from public.account_profiles where id = student) <> 'Aa Test Student'
     or (select raw_user_meta_data ?| array['first_name', 'date_of_birth', 'whatsapp_number', 'account_kind']
           from auth.users where id = student) then
    raise exception 'student sign-up';
  end if;

  -- 5. The previous metadata shape (earlier builds, tests) still makes a student.
  legacy := aa_test.new_user('aa-legacy@example.test', student_meta - 'account_kind' - 'whatsapp_number');
  if (select status from public.student_profiles where id = legacy) <> 'active' then
    raise exception 'previous sign-up shape';
  end if;

  admin := aa_test.new_user('aa-admin@example.test', '{"full_name": "Aa Admin"}');
  insert into public.role_grants (account_id, role, admin_level) values (admin, 'thanawia_admin', 'staff');
  perform set_config('aa.bare', bare::text, true);
  perform set_config('aa.staff', staff::text, true);
  perform set_config('aa.student', student::text, true);
  perform set_config('aa.legacy', legacy::text, true);
  perform set_config('aa.admin', admin::text, true);

  -- A class to register and book in.
  select y.id into year_id from public.academic_years y
   where y.starts_on <= current_date and current_date + 170 <= y.ends_on;
  if year_id is null then
    insert into public.academic_years (id, label, starts_on, ends_on)
    values ('aa-year', 'AA test year', current_date, current_date + 200);
    year_id := 'aa-year';
  end if;
  insert into public.centers (id, name, status, is_demo) values ('aa-c', 'AA Center', 'published', true);
  insert into public.branches (id, center_id, name, area_id, status, verified_on, is_demo) values
    ('aa-c-1', 'aa-c', 'A', 'shoubra', 'published', current_date, true);
  insert into public.teachers (id, name, main_subject_id, status, is_demo)
  values ('aa-t', 'AA Teacher', 'physics', 'published', true);
  insert into public.teacher_center_affiliations (teacher_id, center_id, status) values ('aa-t', 'aa-c', 'active');
  insert into public.offerings (id, teacher_id, branch_id, subject_id, status, verified_on, is_demo)
  values ('aa-g', 'aa-t', 'aa-c-1', 'physics', 'published', current_date, true);
  insert into public.offering_grades values ('aa-g', 'secondary-3');
  insert into public.registration_policies
    (center_id, academic_year_id, enabled, opens_on, closes_on, submission_limit, hold_hours, cancel_notice_hours, is_demo)
  values ('aa-c', year_id, true, current_date - 1, current_date + 30, 3, 48, 24, true);
  insert into public.group_booking_settings (offering_id, bookings_enabled, requires_registration, is_demo)
  values ('aa-g', true, false, true);
  insert into public.booking_periods (id, offering_id, kind, label, starts_on, ends_on, opens_on,
                                      price_piasters, quota, quota_confirmed_on, bookings_open, is_demo) values
    ('aa-p', 'aa-g', 'month', 'One', current_date + 10, current_date + 40, current_date - 1, 80000, 5, current_date, true, true);
  insert into public.period_sessions (period_id, session_date, start_time, end_time) values
    ('aa-p', current_date + 10, '18:00', '19:30');
end;
$$;

do $$
declare
  j jsonb;
  form constant jsonb := '{"student_name":"Aa","grade_id":"secondary-3","area_id":"shoubra",
                            "guardian_name":"G","guardian_phone":"01000000000"}';
begin
  -- 6. Without a student profile: no booking, no registration.
  set local role authenticated;
  perform aa_test.as_user(current_setting('aa.staff')::uuid);
  if aa_test.state_of($q$select public.request_booking('aa-p', 'aa-key-staff-1')$q$) <> '23514'
     or aa_test.state_of(format($q$select public.submit_registration('aa-c', %L, 'consent-v1', 'aa-reg-staff-1')$q$, form)) <> '23514' then
    raise exception 'an account without a student profile booked or registered';
  end if;

  -- 7. Student onboarding for that account, with the same rules.
  j := public.complete_student_onboarding('Aa', 'Staff', 'Member', (current_date - interval '17 years')::date,
                                          '123', 'shoubra', 'thanaweya-amma', 'secondary-3', 'ta-science');
  if j ->> 'reason' <> 'invalid_whatsapp' then raise exception 'onboarding whatsapp: %', j; end if;
  j := public.complete_student_onboarding('Aa', 'Staff', 'Member', (current_date - interval '17 years')::date,
                                          '01112345678', 'shoubra', 'thanaweya-amma', 'secondary-3', null);
  if j ->> 'reason' <> 'invalid_profile' then raise exception 'onboarding track: %', j; end if;
  if exists (select 1 from public.student_profiles where id = current_setting('aa.staff')::uuid) then
    raise exception 'a refused onboarding left a profile';
  end if;
  j := public.complete_student_onboarding('Aa', 'Staff', 'Member', (current_date - interval '17 years')::date,
                                          '01112345678', 'shoubra', 'thanaweya-amma', 'secondary-3', 'ta-science');
  if j ->> 'outcome' <> 'student' then raise exception 'onboarding: %', j; end if;
  j := public.complete_student_onboarding('Aa', 'Staff', 'Member', (current_date - interval '17 years')::date,
                                          '01112345678', 'shoubra', 'thanaweya-amma', 'secondary-3', 'ta-science');
  if j ->> 'reason' <> 'already_student' then raise exception 'onboarding twice: %', j; end if;
  j := aa_test.call($q$select public.request_booking('aa-p', 'aa-key-staff-2')$q$);
  if j ->> 'outcome' <> 'requested' then raise exception 'new student booking: %', j; end if;
  -- Becoming a student gives no other role.
  if public.is_admin() or public.is_center_member('aa-c') or public.is_teacher_account('aa-t') then
    raise exception 'a student profile gave a role';
  end if;

  -- 8. Own account profile only.
  if aa_test.count_of('select count(*) from public.account_profiles') <> 1 then
    raise exception 'an account read another account profile';
  end if;
  if aa_test.count_of($q$with u as (update public.account_profiles set full_name = 'Aa Renamed' returning 1) select count(*) from u$q$) <> 1
     or aa_test.count_of(format($q$with u as (update public.account_profiles set full_name = 'X' where id = %L returning 1) select count(*) from u$q$,
                                current_setting('aa.student'))) <> 0 then
    raise exception 'account profile update rules';
  end if;
  reset role;

  -- 9. A profile under review: kept, not a student, cannot book, decided by an administrator.
  update public.student_profiles set status = 'review' where id = current_setting('aa.legacy')::uuid;
  if exists (select 1 from public.student_account_ids() s where s.account_id = current_setting('aa.legacy')::uuid)
     or not exists (select 1 from public.student_account_ids() s where s.account_id = current_setting('aa.student')::uuid) then
    raise exception 'student counts';
  end if;
  set local role authenticated;
  perform aa_test.as_user(current_setting('aa.legacy')::uuid);
  if aa_test.state_of($q$select public.request_booking('aa-p', 'aa-key-legacy-1')$q$) <> '23514' then
    raise exception 'a profile under review booked';
  end if;
  perform aa_test.as_user(current_setting('aa.student')::uuid);
  if public.admin_profile_reviews() ->> 'outcome' is not null
     or public.admin_resolve_profile_review(current_setting('aa.legacy')::uuid, 'student', 'self help') ->> 'outcome' is not null then
    raise exception 'a student used the review';
  end if;
  perform aa_test.as_user(current_setting('aa.admin')::uuid);
  j := public.admin_profile_reviews();
  if not (j -> 'rows') @> jsonb_build_array(jsonb_build_object('account_id', current_setting('aa.legacy'), 'status', 'review')) then
    raise exception 'review list: %', j;
  end if;
  if public.admin_resolve_profile_review(current_setting('aa.legacy')::uuid, 'not_student', '') ->> 'reason' <> 'reason_required'
     or public.admin_resolve_profile_review(current_setting('aa.student')::uuid, 'not_student', 'Checked') ->> 'reason' <> 'not_under_review' then
    raise exception 'review checks';
  end if;
  j := public.admin_resolve_profile_review(current_setting('aa.legacy')::uuid, 'not_student', 'Staff account, checked');
  if j ->> 'outcome' <> 'saved' then raise exception 'resolve: %', j; end if;
  reset role;
  if (select status from public.student_profiles where id = current_setting('aa.legacy')::uuid) <> 'retired'
     or not exists (select 1 from public.audit_log where action = 'review_profile'
                      and entity_id = current_setting('aa.legacy') and reason = 'Staff account, checked') then
    raise exception 'retired profile not kept or not audited';
  end if;
  -- The person can still choose to become a student later.
  set local role authenticated;
  perform aa_test.as_user(current_setting('aa.legacy')::uuid);
  j := public.complete_student_onboarding('Aa', 'Test', 'Student', (current_date - interval '16 years')::date,
                                          '+201098765432', 'shoubra', 'thanaweya-amma', 'secondary-3', 'ta-science');
  if j ->> 'outcome' <> 'student' then raise exception 'onboarding from retired: %', j; end if;
  reset role;

  -- 10. Suspended: no own account profile, no onboarding.
  insert into public.account_suspensions (account_id, reason) values (current_setting('aa.bare')::uuid, 'Test');
  set local role authenticated;
  perform aa_test.as_user(current_setting('aa.bare')::uuid);
  if aa_test.count_of('select count(*) from public.account_profiles') <> 0
     or public.complete_student_onboarding('Aa', 'Bare', 'User', (current_date - interval '16 years')::date,
          '01012345678', 'shoubra', 'thanaweya-amma', 'secondary-3', 'ta-science') ->> 'reason' <> 'not_found' then
    raise exception 'a suspended account used its profile';
  end if;
  reset role;

  -- 11. Deleting an account removes its profiles.
  delete from auth.users where id = current_setting('aa.staff')::uuid;
  if exists (select 1 from public.account_profiles where id = current_setting('aa.staff')::uuid)
     or exists (select 1 from public.student_profiles where id = current_setting('aa.staff')::uuid) then
    raise exception 'profiles survived the account';
  end if;
  raise notice 'account architecture tests passed';
end;
$$;

rollback;
