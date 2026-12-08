-- Tests for 20261207000039_registration_gate.sql: a real center offers and
-- accepts annual registration only when it could take a real booking; demo
-- centers are unchanged. Rolled back; ids start with "rg-". Look for the notice
-- "registration gate tests passed".

begin;

create schema rg_test;
grant usage on schema rg_test to anon, authenticated;
create function rg_test.state_of(stmt text) returns text language plpgsql as $$
begin execute stmt; return '00000'; exception when others then return sqlstate; end; $$;
create function rg_test.call(stmt text) returns jsonb language plpgsql as $$
declare j jsonb; begin execute stmt into j; return j; end; $$;
create function rg_test.policies(p_center text) returns bigint language sql as $$
  select count(*) from public.registration_policies where center_id = p_center $$;
create function rg_test.submit(p_center text, p_key text) returns text language sql as $$
  select format($q$select public.submit_registration(%L,
    '{"student_name": "Rg Student", "grade_id": "secondary-3", "area_id": "shoubra",
      "guardian_name": "Rg Guardian", "guardian_phone": "01011112222"}'::jsonb,
    'consent-v1', %L)$q$, p_center, p_key) $$;
create function rg_test.as_user(who text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('rg.' || who), 'role', 'authenticated', 'aal', 'aal2')::text, true);
end; $$;
grant execute on all functions in schema rg_test to anon, authenticated;

do $$
declare
  names text[] := array['owner', 'other_owner', 'student', 'second_student', 'platform_owner'];
  ids uuid[] := array[gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid()];
  born text := (current_date - interval '16 years')::date::text;
  i integer;
begin
  for i in 1..5 loop
    insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
    values (ids[i], '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            'rg-' || names[i] || '@example.test', now(),
            case when names[i] like '%student' then jsonb_build_object('account_kind', 'student',
              'first_name', 'Rg', 'second_name', 'Test', 'last_name', 'Student', 'date_of_birth', born,
              'area_id', 'shoubra', 'system_id', 'thanaweya-amma', 'grade_id', 'secondary-3',
              'track_id', 'ta-science', 'whatsapp_number', '01011112222')
            else jsonb_build_object('full_name', 'Rg ' || names[i]) end);
    perform set_config('rg.' || names[i], ids[i]::text, true);
  end loop;
  insert into public.centers (id, name, status, is_demo) values
    ('rg-real', 'RG Real Center', 'published', false),
    ('rg-other', 'RG Other Center', 'published', false),
    ('rg-demo', 'RG Demo Center', 'published', true);
  update public.centers set verification_status = 'verified' where id in ('rg-real', 'rg-other');
  insert into public.role_grants (account_id, role, center_id) values
    (ids[1], 'center_owner', 'rg-real'), (ids[2], 'center_owner', 'rg-other');
  insert into public.role_grants (account_id, role, admin_level) values (ids[5], 'thanawia_admin', 'owner');
  insert into public.registration_policies
    (center_id, academic_year_id, enabled, opens_on, closes_on, submission_limit, hold_hours, cancel_notice_hours,
     is_demo)
  select c.id, y.id, true, current_date - 1, current_date + 30, 3, 48, 24, c.is_demo
    from public.centers c, public.academic_years y
   where c.id in ('rg-real', 'rg-demo') and current_date between y.starts_on and y.ends_on;
end;
$$;

do $$
declare
  j jsonb;
begin
  -- A written agreement and a verified center: only the platform switch is closed.
  set local role authenticated;
  perform rg_test.as_user('platform_owner');
  j := public.admin_record_agreement('rg-real', 'RG-1', current_date - 3, current_date - 3, null,
                                     'Signed copy held in the office');
  if j ->> 'outcome' <> 'saved' then raise exception 'agreement: %', j; end if;

  -- 1. Closed: not offered to a visitor, a student or another center.
  reset role;
  perform set_config('request.jwt.claims', '', true);
  set local role anon;
  if rg_test.policies('rg-real') <> 0 or rg_test.policies('rg-demo') <> 1 then
    raise exception 'visitor: real %, demo %', rg_test.policies('rg-real'), rg_test.policies('rg-demo');
  end if;
  reset role;
  set local role authenticated;
  perform rg_test.as_user('student');
  if rg_test.policies('rg-real') <> 0 then raise exception 'a student sees an unopened offer'; end if;
  perform rg_test.as_user('other_owner');
  if rg_test.policies('rg-real') <> 0 then raise exception 'another center sees the policy'; end if;
  perform rg_test.as_user('owner');
  if rg_test.policies('rg-real') <> 1 then raise exception 'the center cannot see its own policy'; end if;

  -- 2. Closed: a direct call stores nothing. Demo centers still work.
  perform rg_test.as_user('student');
  if rg_test.state_of(rg_test.submit('rg-real', 'rg-key-0001')) <> '23514' then
    raise exception 'a real registration was accepted while closed';
  end if;
  j := rg_test.call(rg_test.submit('rg-demo', 'rg-key-0002'));
  if j ->> 'outcome' <> 'accepted' then raise exception 'demo registration: %', j; end if;
  reset role;
  if exists (select 1 from public.registrations where center_id = 'rg-real') then
    raise exception 'a refused registration left a row';
  end if;

  -- 3. Switch open (only inside this rolled-back test): offered and accepted.
  update public.platform_flags set real_bookings_enabled = true;
  -- The switch alone opens no registration (migration 48).
  set local role authenticated;
  perform rg_test.as_user('student');
  if rg_test.policies('rg-real') <> 0 then
    raise exception 'the platform switch alone offered registration';
  end if;
  -- Only a platform owner opens it, with a reason, and only an eligible center.
  perform rg_test.as_user('owner');
  j := public.admin_set_center_registration('rg-real', true, 'Opened by the center itself');
  if coalesce(j ->> 'outcome', '') = 'saved' then raise exception 'a center opened its own registration'; end if;
  perform rg_test.as_user('platform_owner');
  j := public.admin_set_center_registration('rg-real', true, 'short');
  if j ->> 'reason' <> 'reason_required' then raise exception 'reason: %', j; end if;
  j := public.admin_set_center_registration('rg-other', true, 'No written agreement yet');
  if j ->> 'reason' <> 'not_eligible' then raise exception 'ineligible center: %', j; end if;
  j := public.admin_set_center_registration('rg-real', true, 'Rolled-back test opening');
  if j ->> 'outcome' <> 'saved' then raise exception 'open: %', j; end if;
  reset role;
  if not exists (select 1 from public.review_authorship
                  where action = 'registration_authorized' and subject_id = 'rg-real'
                    and actor = current_setting('rg.platform_owner')::uuid) then
    raise exception 'the authorizer was not recorded';
  end if;
  set local role authenticated;
  perform rg_test.as_user('student');
  if rg_test.policies('rg-real') <> 1 then raise exception 'an open offer is hidden'; end if;
  j := rg_test.call(rg_test.submit('rg-real', 'rg-key-0003'));
  if j ->> 'outcome' <> 'accepted' then raise exception 'open registration: %', j; end if;
  reset role;

  -- 4. Closed again: the student who registered still sees the policy; nobody new.
  update public.platform_flags set real_bookings_enabled = false;
  set local role authenticated;
  perform rg_test.as_user('student');
  if rg_test.policies('rg-real') <> 1 then raise exception 'an existing registrant lost the policy'; end if;
  perform rg_test.as_user('second_student');
  if rg_test.policies('rg-real') <> 0
     or rg_test.state_of(rg_test.submit('rg-real', 'rg-key-0004')) <> '23514' then
    raise exception 'registration stayed open after the switch closed';
  end if;
  reset role;
  raise notice 'registration gate tests passed';
end;
$$;

rollback;
