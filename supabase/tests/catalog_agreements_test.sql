-- Tests for 20261130000029_catalog_onboarding_and_agreements.sql: demo and
-- real never mix and the label never changes; a changed address loses its
-- verification; Arabic names are found; agreements are recorded and revoked
-- only by platform owners; a real class takes bookings only with a verified
-- center, an agreement in effect AND the platform gate open; the Center
-- Dashboard sees why. Rolled back; ids start with "ca-". Look for the notice
-- "catalog and agreement tests passed".

begin;

create schema ca_test;
grant usage on schema ca_test to anon, authenticated;
create function ca_test.state_of(stmt text) returns text language plpgsql as $$
begin execute stmt; return '00000'; exception when others then return sqlstate; end; $$;
create function ca_test.call(stmt text) returns jsonb language plpgsql as $$
declare j jsonb; begin execute stmt into j; return j; end; $$;
create function ca_test.as_user(who text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('ca.' || who), 'role', 'authenticated', 'aal', 'aal2')::text, true);
end; $$;
grant execute on all functions in schema ca_test to anon, authenticated;

do $$
declare
  names text[] := array['owner', 'other_owner', 'student', 'staff_admin', 'platform_owner'];
  ids uuid[] := array[gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid()];
  born text := (current_date - interval '16 years')::date::text;
  i integer;
begin
  for i in 1..5 loop
    insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
    values (ids[i], '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            'ca-' || names[i] || '@example.test', now(),
            case when names[i] = 'student' then jsonb_build_object('account_kind', 'student',
              'first_name', 'Ca', 'second_name', 'Test', 'last_name', 'Student', 'date_of_birth', born,
              'area_id', 'shoubra', 'system_id', 'thanaweya-amma', 'grade_id', 'secondary-3',
              'track_id', 'ta-science', 'whatsapp_number', '01011112222')
            else jsonb_build_object('full_name', 'Ca ' || names[i]) end);
    perform set_config('ca.' || names[i], ids[i]::text, true);
  end loop;
  insert into public.centers (id, name, status, is_demo) values
    ('ca-real', 'CA Real Center', 'published', false), ('ca-demo', 'CA Demo Center', 'published', true),
    ('ca-other', 'CA Other Center', 'published', false);
  insert into public.branches (id, center_id, name, area_id, status, verified_on, is_demo, address) values
    ('ca-real-1', 'ca-real', 'Main', 'shoubra', 'published', current_date, false, '1 Real Street'),
    ('ca-demo-1', 'ca-demo', 'Main', 'shoubra', 'published', current_date, true, null);
  insert into public.teachers (id, name, name_ar, main_subject_id, status, is_demo) values
    ('ca-t-real', 'Mr. Ahmed Samir', 'أ/ أحمد سمير', 'physics', 'published', false),
    ('ca-t-demo', 'CA Demo Teacher', null, 'physics', 'published', true);
  insert into public.role_grants (account_id, role, center_id) values
    (ids[1], 'center_owner', 'ca-real'), (ids[2], 'center_owner', 'ca-other');
  insert into public.role_grants (account_id, role, admin_level) values
    (ids[4], 'thanawia_admin', 'staff'), (ids[5], 'thanawia_admin', 'owner');
  insert into public.registration_policies
    (center_id, academic_year_id, enabled, opens_on, closes_on, submission_limit, hold_hours, cancel_notice_hours)
  select 'ca-real', y.id, true, current_date - 1, current_date + 30, 3, 48, 24
    from public.academic_years y where current_date between y.starts_on and y.ends_on;
end;
$$;

do $$
declare
  j jsonb;
  agreement uuid;
begin
  -- 1. Real and demo never mix; the label never changes.
  if ca_test.state_of($q$insert into public.teacher_center_affiliations (teacher_id, center_id, status)
                         values ('ca-t-demo', 'ca-real', 'active')$q$) <> '23514'
     or ca_test.state_of($q$insert into public.branches (id, center_id, name, area_id, is_demo)
                         values ('ca-x', 'ca-real', 'X', 'shoubra', true)$q$) <> '23514'
     or ca_test.state_of($q$insert into public.offerings (id, teacher_id, branch_id, subject_id, is_demo)
                         values ('ca-mix', 'ca-t-demo', 'ca-real-1', 'physics', true)$q$) <> '23514'
     or ca_test.state_of($q$update public.centers set is_demo = true where id = 'ca-real'$q$) <> '23514'
     or ca_test.state_of($q$update public.teachers set is_demo = false where id = 'ca-t-demo'$q$) <> '23514' then
    raise exception 'demo and real records mixed or relabelled';
  end if;
  insert into public.teacher_center_affiliations (teacher_id, center_id, status) values ('ca-t-real', 'ca-real', 'active');
  insert into public.offerings (id, teacher_id, branch_id, subject_id, status, verified_on, is_demo,
                                system_id, track_scope, academic_year_id, classified_at)
  select 'ca-g', 'ca-t-real', 'ca-real-1', 'physics', 'published', current_date, false,
         'thanaweya-amma', 'all', y.id, now()
    from public.academic_years y where current_date between y.starts_on and y.ends_on;
  insert into public.offering_grades values ('ca-g', 'secondary-3');
  insert into public.booking_periods (id, offering_id, kind, label, starts_on, ends_on, opens_on,
                                      price_piasters, quota, quota_confirmed_on, bookings_open) values
    ('ca-p', 'ca-g', 'month', 'One', current_date + 10, current_date + 40, current_date - 1, 80000, 5, current_date, true);
  insert into public.period_sessions (period_id, session_date, start_time, end_time) values
    ('ca-p', current_date + 10, '18:00', '19:30');

  -- 2. Arabic names are found the same way however they are typed.
  if public.normalize_search_text('أَحْمَد سمير') <> public.normalize_search_text('احمد سمير')
     or public.normalize_search_text('مدرسة') <> public.normalize_search_text('مدرسه')
     or public.normalize_search_text('Mr. Ahmed  Samir') <> 'ahmed samir' then
    raise exception 'search normalization';
  end if;
  -- The same, with exact expected values written as escapes (migration 30:
  -- an editor or clipboard cannot change these): "a. ahmad" -> "ahmad",
  -- "dr. mona" -> "mona", ta marbuta -> ha, alef maqsura -> ya.
  if public.normalize_search_text(U&'\0623. \0623\064E\062D\0652\0645\064E\062F') <> U&'\0627\062D\0645\062F'
     or public.normalize_search_text(U&'\062F\0643\062A\0648\0631 \0645\0646\0649') <> U&'\0645\0646\064A'
     or public.normalize_search_text(U&'\0645\062F\0631\0633\0629') <> U&'\0645\062F\0631\0633\0647'
     or public.normalize_search_text(U&'\0645\0633\0639\0648\062F') <> U&'\0645\0633\0639\0648\062F' then
    raise exception 'search normalization (escaped values): %',
      public.normalize_search_text(U&'\0623. \0623\064E\062D\0652\0645\064E\062F');
  end if;

  -- 3. Booking eligibility of a real center: everything missing at first.
  set local role authenticated;
  perform ca_test.as_user('owner');
  j := public.center_booking_eligibility('ca-real');
  if (j ->> 'eligible')::boolean
     or not (j -> 'reasons') @> '["center_not_verified", "no_agreement_in_effect", "real_bookings_not_open"]' then
    raise exception 'eligibility: %', j;
  end if;
  if (ca_test.call($q$select public.center_set_booking_settings('ca-g', true, false)$q$)) ->> 'reason' <> 'agreement_required' then
    raise exception 'a real class opened without an agreement';
  end if;
  perform ca_test.as_user('other_owner');
  if public.center_booking_eligibility('ca-real') ->> 'reason' <> 'not_found' then
    raise exception 'another center read the eligibility';
  end if;

  -- 4. Agreements: platform owners only, real centers only, a reason, valid dates.
  perform ca_test.as_user('staff_admin');
  if public.admin_record_agreement('ca-real', 'AGR-1', current_date - 3, current_date - 3, null,
                                   'Signed copy held in the office') ->> 'reason' <> 'owner_only' then
    raise exception 'a staff administrator recorded an agreement';
  end if;
  perform ca_test.as_user('owner');
  if public.admin_record_agreement('ca-real', 'AGR-1', current_date - 3, current_date - 3, null,
                                   'Signed copy held in the office') ->> 'outcome' is not null then
    raise exception 'a center owner recorded its own agreement';
  end if;
  perform ca_test.as_user('platform_owner');
  if public.admin_record_agreement('ca-demo', 'AGR-D', current_date, current_date, null, 'Signed copy held here') ->> 'reason' <> 'demo_center'
     or public.admin_record_agreement('ca-real', 'AGR-1', current_date - 3, current_date - 3, null, 'short') ->> 'reason' <> 'reason_required'
     or public.admin_record_agreement('ca-real', 'AGR-1', current_date + 1, current_date + 1, null, 'Signed copy held in the office') ->> 'reason' <> 'invalid_agreement'
     or public.admin_record_agreement('ca-real', 'AGR-1', current_date - 3, current_date - 4, null, 'Signed copy held in the office') ->> 'reason' <> 'invalid_agreement' then
    raise exception 'agreement checks';
  end if;
  j := public.admin_record_agreement('ca-real', 'AGR-1', current_date - 3, current_date - 3, current_date + 365,
                                     'Signed copy held in the office');
  if j ->> 'outcome' <> 'saved' then raise exception 'record: %', j; end if;
  agreement := (j ->> 'agreement_id')::uuid;
  if public.admin_record_agreement('ca-real', 'AGR-2', current_date, current_date, null, 'Signed copy held in the office') ->> 'reason' <> 'agreement_exists' then
    raise exception 'two active agreements';
  end if;
  reset role;
  update public.centers set verification_status = 'verified' where id = 'ca-real';

  -- 5. An agreement and a verified center are still not enough: the gate is closed.
  set local role authenticated;
  perform ca_test.as_user('owner');
  j := public.center_booking_eligibility('ca-real');
  if (j ->> 'eligible')::boolean or j -> 'reasons' <> '["real_bookings_not_open"]'
     or j -> 'agreement' ->> 'reference' <> 'AGR-1' then
    raise exception 'eligibility with agreement: %', j;
  end if;
  if (ca_test.call($q$select public.center_set_booking_settings('ca-g', true, false)$q$)) ->> 'reason' <> 'agreement_required' then
    raise exception 'the platform gate was bypassed';
  end if;
  reset role;

  -- 6. Gate open (only for this rolled-back test): bookings open, the reference is copied.
  update public.platform_flags set real_bookings_enabled = true;
  set local role authenticated;
  perform ca_test.as_user('owner');
  if (ca_test.call($q$select public.center_set_booking_settings('ca-g', true, false)$q$)) ->> 'outcome' <> 'saved' then
    raise exception 'an eligible real class did not open';
  end if;
  perform ca_test.as_user('student');
  j := ca_test.call($q$select public.request_booking('ca-p', 'ca-key-0000')$q$);
  if j ->> 'reason' is distinct from 'not_enabled' then
    raise exception 'an unopened real class took a request: %', j;
  end if;
  reset role;
  -- Migration 47: a real class also needs a verified teacher and its own opening.
  update public.teachers set verification_status = 'verified' where id = 'ca-t-real';
  insert into public.class_booking_authorizations (offering_id, state, reason, updated_by)
  values ('ca-g', 'open', 'test fixture', gen_random_uuid());
  set local role authenticated;
  perform ca_test.as_user('student');
  j := ca_test.call($q$select public.request_booking('ca-p', 'ca-key-0001')$q$);
  if j ->> 'outcome' <> 'requested' then raise exception 'eligible request: %', j; end if;
  perform set_config('ca.booking', j ->> 'booking_id', true);
  reset role;
  if (select agreement_reference from public.group_booking_settings where offering_id = 'ca-g') <> 'AGR-1' then
    raise exception 'agreement reference not copied';
  end if;

  -- 7. Revoked: bookings close, no new request, no confirmation.
  set local role authenticated;
  perform ca_test.as_user('platform_owner');
  if public.admin_revoke_agreement(agreement, 'short') ->> 'reason' <> 'reason_required' then
    raise exception 'revoke without reason';
  end if;
  j := public.admin_revoke_agreement(agreement, 'The center ended the partnership');
  if j ->> 'outcome' <> 'revoked' then raise exception 'revoke: %', j; end if;
  j := public.admin_center_agreements('ca-real');
  if j -> 'rows' -> 0 ->> 'status' <> 'revoked' or not (j -> 'reasons') @> '["no_agreement_in_effect"]' then
    raise exception 'agreements list: %', j;
  end if;
  if jsonb_typeof(j -> 'details') <> 'object' or jsonb_typeof(j -> 'branches') <> 'array' then
    raise exception 'agreements view without details or branches: %', j;
  end if;
  reset role;
  if (select bookings_enabled from public.group_booking_settings where offering_id = 'ca-g') then
    raise exception 'bookings stayed open after revocation';
  end if;
  update public.group_booking_settings set bookings_enabled = false where offering_id = 'ca-g';
  set local role authenticated;
  perform ca_test.as_user('owner');
  -- Since migration 47 the refusal is an answer, not an error.
  if ca_test.call(format('select public.decide_booking(%L, true)', current_setting('ca.booking'))) ->> 'reason'
     is distinct from 'not_authorized' then
    raise exception 'a booking was confirmed without an agreement';
  end if;
  reset role;
  if not exists (select 1 from public.audit_log where action = 'record_agreement' and center_id = 'ca-real')
     or not exists (select 1 from public.audit_log where action = 'revoke_agreement' and center_id = 'ca-real') then
    raise exception 'agreements not audited';
  end if;

  -- 8. Catalog details: owners for their center, administrators for teachers;
  -- a changed address loses its verification.
  set local role authenticated;
  perform ca_test.as_user('owner');
  if public.center_save_details('ca-real', 'مركز الاختبار', 'Info@Example.com', 'http://insecure', null) ->> 'reason' <> 'invalid_details' then
    raise exception 'an http website was accepted';
  end if;
  if public.center_save_details('ca-real', 'مركز الاختبار', 'Info@Example.com', 'https://example.com', null) ->> 'outcome' <> 'saved'
     or public.center_save_branch_location('ca-real-1', 30.0444, 31.2357) ->> 'outcome' <> 'saved'
     or public.center_save_branch_location('ca-real-1', 30.0, null) ->> 'reason' <> 'invalid_location' then
    raise exception 'center details';
  end if;
  perform ca_test.as_user('other_owner');
  if public.center_save_details('ca-real', 'x', null, null, null) ->> 'reason' <> 'not_found' then
    raise exception 'another center changed the details';
  end if;
  perform ca_test.as_user('staff_admin');
  if public.admin_verify_branch_address('ca-real-1', 'Visited the branch') ->> 'outcome' <> 'saved' then
    raise exception 'verify address';
  end if;
  j := public.admin_find_similar_teachers('Ahmed Samir', null);
  if not (j -> 'rows') @> '[{"id": "ca-t-real"}]' then raise exception 'similar by English name: %', j; end if;
  j := public.admin_find_similar_teachers(null, 'احمد سمير');
  if not (j -> 'rows') @> '[{"id": "ca-t-real"}]' then raise exception 'similar by Arabic name: %', j; end if;
  if public.admin_save_teacher_details('ca-t-real', 'أحمد سمير', array['physics', 'math']) ->> 'outcome' <> 'saved'
     or public.admin_save_teacher_details('ca-t-real', null, array['no-such']) ->> 'reason' <> 'invalid_subject' then
    raise exception 'teacher details';
  end if;
  j := public.admin_teacher_details('ca-t-real');
  if j ->> 'outcome' <> 'details' or not (j -> 'subject_ids') @> '["math", "physics"]' then
    raise exception 'teacher details: %', j;
  end if;
  reset role;
  if (select address_verified_on from public.branches where id = 'ca-real-1') is null then
    raise exception 'address not verified';
  end if;
  update public.branches set address = '2 Moved Street' where id = 'ca-real-1';
  if (select address_verified_on from public.branches where id = 'ca-real-1') is not null
     or (select string_agg(subject_id, ',' order by subject_id) from public.teacher_subjects where teacher_id = 'ca-t-real') <> 'math,physics'
     or (select name_ar || '|' || business_email from public.centers where id = 'ca-real') <> 'مركز الاختبار|info@example.com' then
    raise exception 'catalog fields';
  end if;
  -- Nobody can read agreements or the gate directly.
  set local role authenticated;
  perform ca_test.as_user('owner');
  if ca_test.state_of('select count(*) from public.center_agreements') <> '42501'
     or ca_test.state_of('select count(*) from public.platform_flags') <> '42501' then
    raise exception 'agreements or the gate are readable';
  end if;
  reset role;
  raise notice 'catalog and agreement tests passed';
end;
$$;

rollback;
