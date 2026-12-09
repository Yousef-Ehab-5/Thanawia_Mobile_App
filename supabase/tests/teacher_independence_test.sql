-- Tests for migrations 43 to 49: column privacy, teacher lifecycle, profile
-- links, independent classes, center proposals and per-class booking
-- authorization. Everything is rolled back; ids start with "ic-". The platform
-- switch is turned on only inside this rolled-back transaction.
-- Look for the notice "teacher independence tests passed".

begin;

create schema ic_test;
grant usage on schema ic_test to anon, authenticated;
create function ic_test.call(stmt text) returns jsonb language plpgsql as $$
declare j jsonb; begin execute stmt into j; return j; end; $$;
create function ic_test.state_of(stmt text) returns text language plpgsql as $$
begin execute stmt; return '00000'; exception when others then return sqlstate; end; $$;
create function ic_test.count_of(stmt text) returns bigint language plpgsql as $$
declare n bigint; begin execute stmt into n; return n; end; $$;
create function ic_test.as_user(who text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('ic.' || who), 'role', 'authenticated', 'aal', 'aal2')::text, true);
end; $$;
-- Fails unless the answer carries this reason (or outcome).
create function ic_test.expect(j jsonb, wanted text, label text) returns jsonb language plpgsql as $$
begin
  if wanted is distinct from coalesce(j ->> 'reason', j ->> 'outcome') then
    raise exception '%: wanted %, got %', label, wanted, j;
  end if;
  return j;
end; $$;
grant execute on all functions in schema ic_test to anon, authenticated;

do $$
declare
  names text[] := array['owner', 'staff', 'teacher', 'teacher2', 'co_a', 'co_b', 's1', 's2'];
  born text := (current_date - interval '16 years')::date::text;
  v_id uuid;
  i integer;
begin
  for i in 1..8 loop
    v_id := gen_random_uuid();
    insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
    values (v_id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            'ic-' || names[i] || '@example.test', now(),
            jsonb_build_object('first_name', 'Ic', 'second_name', 'Test', 'last_name', initcap(names[i]),
              'date_of_birth', born, 'area_id', 'shoubra', 'system_id', 'thanaweya-amma',
              'grade_id', 'secondary-3', 'track_id', 'ta-science', 'whatsapp_number', '+201000000000'));
    perform set_config('ic.' || names[i], v_id::text, true);
  end loop;
  insert into public.role_grants (account_id, role, admin_level) values
    (current_setting('ic.owner')::uuid, 'thanawia_admin', 'owner'),
    (current_setting('ic.staff')::uuid, 'thanawia_admin', 'staff');
  insert into public.centers (id, name, status, verification_status) values
    ('ic-a', 'IC A', 'published', 'verified'), ('ic-b', 'IC B', 'published', 'verified');
  insert into public.branches (id, center_id, name, area_id, status, verified_on) values
    ('ic-a-1', 'ic-a', 'A one', 'shoubra', 'published', current_date),
    ('ic-b-1', 'ic-b', 'B one', 'shoubra', 'published', current_date);
  insert into public.teachers (id, name, main_subject_id, status, verification_status) values
    ('ic-t', 'IC Teacher', 'physics', 'published', 'verified'),
    ('ic-t2', 'IC Unverified', 'physics', 'published', 'pending'),
    ('ic-empty', 'IC Mistake', 'physics', 'draft', 'pending');
  insert into public.teacher_center_affiliations (teacher_id, center_id, status) values ('ic-t', 'ic-a', 'active');
  insert into public.role_grants (account_id, role, teacher_id) values
    (current_setting('ic.teacher')::uuid, 'teacher', 'ic-t'),
    (current_setting('ic.teacher2')::uuid, 'teacher', 'ic-t2');
  update public.teachers set account_id = current_setting('ic.teacher')::uuid where id = 'ic-t';
  insert into public.role_grants (account_id, role, center_id) values
    (current_setting('ic.co_a')::uuid, 'center_owner', 'ic-a'),
    (current_setting('ic.co_b')::uuid, 'center_owner', 'ic-b');
  perform set_config('ic.year', (select y.id from public.academic_years y
      where current_date + 10 between y.starts_on and y.ends_on), true);
end;
$$;

-- 1. Internal columns are not readable by visitors or signed-in people.
do $$
begin
  set local role anon;
  if ic_test.state_of('select account_id from public.teachers') <> '42501'
     or ic_test.state_of('select suspension_reason from public.teachers') <> '42501'
     or ic_test.state_of('select verification_note from public.centers') <> '42501'
     or ic_test.state_of('select classified_by from public.offerings') <> '42501'
     or ic_test.state_of('select * from public.teachers') <> '42501' then
    raise exception 'an internal column is readable';
  end if;
  if ic_test.count_of($q$select count(*) from public.teachers where id = 'ic-t'$q$) <> 1 then
    raise exception 'public columns stopped working';
  end if;
end;
$$;

-- 2. Links and profile details: validated, moderated, never another teacher's.
do $$
declare
  j jsonb;
  bad text;
begin
  set local role authenticated;
  perform ic_test.as_user('teacher');
  foreach bad in array array['javascript:alert(1)', 'http://example.org', 'data:text/html,x', 'https://localhost/x',
                             'https://user@example.org', 'https://192.168.1.1/', 'https://exa mple.org'] loop
    perform ic_test.expect(public.teacher_save_link('ic-t', 'website', null, bad), 'invalid_link', bad);
  end loop;
  perform ic_test.expect(public.teacher_save_link('ic-t', 'facebook', null, 'https://facebook.com.evil.org/x'),
                         'invalid_link', 'look-alike host');
  perform ic_test.expect(public.teacher_save_link('ic-t', 'lms', null, 'https://learn.example.org'),
                         'label_required', 'unnamed platform');
  j := ic_test.expect(public.teacher_save_link('ic-t', 'whatsapp', null, '010 1234 5678'), 'saved', 'whatsapp');
  if j ->> 'url' <> 'https://wa.me/201012345678' then raise exception 'whatsapp: %', j; end if;
  perform ic_test.expect(public.teacher_save_details('ic-t', 'Ten years', null, array['online']), 'saved', 'details');
  perform ic_test.expect(public.teacher_save_link('ic-t2', 'website', null, 'https://example.org'),
                         'not_found', 'another teacher');
  reset role;
  set local role anon;
  if ic_test.count_of($q$select count(*) from public.teacher_links where teacher_id = 'ic-t'$q$) <> 0 then
    raise exception 'an unreviewed link is public';
  end if;
  reset role;
  set local role authenticated;
  perform ic_test.as_user('staff');
  perform ic_test.expect(public.admin_review_teacher_link(
    (public.admin_teacher_extras('ic-t') -> 'extras' -> 'links' -> 0 ->> 'id')::uuid, true, null), 'saved', 'approve');
  reset role;
  set local role anon;
  if ic_test.count_of($q$select count(*) from public.teacher_links where teacher_id = 'ic-t'$q$) <> 1 then
    raise exception 'an approved link is not public';
  end if;
end;
$$;

-- 3. Independent classes: ownership, validation, review.
do $$
declare
  j jsonb;
  base jsonb;
begin
  base := jsonb_build_object('hosting', 'online', 'delivery_mode', 'online', 'title', 'IC Online physics',
    'subject_id', 'physics', 'system_id', 'thanaweya-amma', 'grade_ids', jsonb_build_array('secondary-3'),
    'track_scope', 'all', 'track_ids', '[]'::jsonb, 'academic_year_id', current_setting('ic.year'),
    'price_piasters', 20000, 'price_unit', 'per_course', 'capacity', 1,
    'starts_on', current_date + 10, 'ends_on', current_date + 60, 'online_platform', 'Meeting app',
    'join_url', 'https://meet.example.org/room', 'payment_instructions', 'Pay the teacher directly',
    'slots', jsonb_build_array(jsonb_build_object('day', 'monday', 'start', '17:00', 'end', '18:00')));
  perform set_config('ic.form', base::text, true);
  set local role authenticated;

  perform ic_test.as_user('teacher2');
  perform ic_test.expect(public.teacher_save_class('ic-t2', null, base), 'teacher_not_verified', 'unverified');
  perform ic_test.expect(public.teacher_save_class('ic-t', null, base), 'not_found', 'someone else');
  perform ic_test.as_user('co_a');
  perform ic_test.expect(public.teacher_save_class('ic-t', null, base), 'not_found', 'a center owner');

  perform ic_test.as_user('teacher');
  perform ic_test.expect(public.teacher_save_class('ic-t', null, base || '{"delivery_mode":"hybrid"}'),
                         'invalid_arrangement', 'online hosting is online');
  perform ic_test.expect(public.teacher_save_class('ic-t', null, base || '{"subject_id":"math"}'),
                         'subject_not_approved', 'subject');
  perform ic_test.expect(public.teacher_save_class('ic-t', null, base || '{"join_url":"javascript:x"}'),
                         'invalid_link', 'join link');
  perform ic_test.expect(public.teacher_save_class('ic-t', null,
      base || '{"hosting":"private_group","delivery_mode":"hybrid","group_name":"My group"}'),
    'venue_required', 'hybrid needs a venue');
  j := ic_test.expect(public.teacher_save_class('ic-t', null, base), 'saved', 'online class');
  perform set_config('ic.online', j ->> 'offering_id', true);
  j := ic_test.expect(public.teacher_save_class('ic-t', null, base || jsonb_build_object(
        'hosting', 'private_group', 'delivery_mode', 'hybrid', 'group_name', 'IC Group', 'area_id', 'shoubra',
        'venue_address', '12 Test street', 'title', 'IC Private physics',
        'slots', jsonb_build_array(jsonb_build_object('day', 'tuesday', 'start', '17:00', 'end', '18:00')))),
    'saved', 'private hybrid group');
  perform set_config('ic.group', j ->> 'offering_id', true);
  perform ic_test.expect(public.teacher_save_class('ic-t', null, base), 'teacher_busy', 'same time twice');
  perform ic_test.expect(public.teacher_set_class_listed(current_setting('ic.online'), true),
                         'not_approved', 'listing before review');
  perform ic_test.as_user('teacher2');
  perform ic_test.expect(public.teacher_submit_class(current_setting('ic.online')), 'not_found', 'submit another');

  reset role;
  set local role anon;
  if ic_test.count_of(format('select count(*) from public.offerings where id = %L', current_setting('ic.online'))) <> 0
     or ic_test.state_of('select * from public.class_private') <> '42501'
     or ic_test.state_of('select review_note from public.class_details') <> '42501' then
    raise exception 'a draft or private class fact is public';
  end if;
  reset role;

  set local role authenticated;
  perform ic_test.as_user('teacher');
  perform ic_test.expect(public.teacher_submit_class(current_setting('ic.online')), 'submitted', 'submit');
  perform ic_test.expect(public.teacher_submit_class(current_setting('ic.group')), 'submitted', 'submit group');
  perform ic_test.as_user('staff');
  perform ic_test.expect(public.admin_review_class(current_setting('ic.online'), true, null), 'saved', 'approve');
  perform ic_test.expect(public.admin_review_class(current_setting('ic.group'), true, null), 'saved', 'approve 2');
  reset role;
  set local role anon;
  if ic_test.count_of(format('select count(*) from public.class_details where offering_id = %L',
                             current_setting('ic.online'))) <> 1 then
    raise exception 'an approved class is not public';
  end if;
  reset role;
  if exists (select 1 from public.offerings where id = current_setting('ic.online') and branch_id is not null)
     or exists (select 1 from public.centers where id not like 'ic-%' and name like 'IC %') then
    raise exception 'an independent class was given a branch or a center';
  end if;

  -- A material change goes back to draft, and is reviewed again.
  set local role authenticated;
  perform ic_test.as_user('teacher');
  j := ic_test.expect(public.teacher_save_class('ic-t', current_setting('ic.online'),
                      base || '{"price_piasters":25000}'), 'saved', 'price change');
  if j ->> 'review_status' <> 'draft' then raise exception 'material change stayed listed: %', j; end if;
  perform ic_test.expect(public.teacher_submit_class(current_setting('ic.online')), 'submitted', 'resubmit');
  perform ic_test.as_user('staff');
  perform ic_test.expect(public.admin_review_class(current_setting('ic.online'), true, null), 'saved', 'reapprove');
end;
$$;

-- 4. Per-class booking authorization.
do $$
declare
  j jsonb;
  v_online text := current_setting('ic.online');
  v_group text := current_setting('ic.group');
  p_online text;
  p_group text;
  v_booking text;
begin
  set local role authenticated;
  perform ic_test.as_user('teacher');
  perform ic_test.expect(public.teacher_set_booking_enabled(v_online, true), 'not_eligible', 'before agreements');
  perform ic_test.expect(public.teacher_save_period(v_online, null, 'Term', current_date + 10, current_date + 60,
      current_date, 20000, 2), 'invalid_quota', 'more seats than the class');
  j := ic_test.expect(public.teacher_save_period(v_online, null, 'Term', current_date + 10, current_date + 60,
      current_date, 20000, 1), 'saved', 'period');
  p_online := j ->> 'period_id';
  j := ic_test.expect(public.teacher_save_period(v_group, null, 'Term', current_date + 10, current_date + 60,
      current_date, 20000, 1), 'saved', 'group period');
  p_group := j ->> 'period_id';
  perform ic_test.as_user('staff');
  perform ic_test.expect(public.admin_record_teacher_agreement('ic-t', 'IC-1', current_date, current_date, null,
      'Test agreement for the teacher'), 'owner_only', 'staff cannot record');
  perform ic_test.as_user('owner');
  perform ic_test.expect(public.admin_record_teacher_agreement('ic-t', 'IC-1', current_date, current_date, null,
      'Test agreement for the teacher'), 'saved', 'agreement');
  -- The platform switch is off: nothing opens.
  j := ic_test.expect(public.admin_set_class_booking(v_online, 'open', 'Trying with the switch off'),
                      'not_eligible', 'switch off');
  if not (j -> 'block_reasons') ? 'real_bookings_not_open' then raise exception 'master reason: %', j; end if;
  reset role;

  update public.platform_flags set real_bookings_enabled = true;

  set local role authenticated;
  perform ic_test.as_user('teacher');
  perform ic_test.expect(public.teacher_set_booking_enabled(v_online, true), 'saved', 'enable');
  perform ic_test.expect(public.teacher_set_booking_enabled(v_group, true), 'saved', 'enable group');
  -- Switch on, teacher ready: still closed until an owner opens this class.
  perform ic_test.as_user('s1');
  perform ic_test.expect(public.request_booking(p_online, 'ic-key-closed'), 'not_enabled', 'closed by default');
  perform ic_test.expect(public.admin_set_class_booking(v_online, 'open', 'A student cannot'), 'not_found', 'student');
  perform ic_test.as_user('teacher');
  perform ic_test.expect(public.admin_set_class_booking(v_online, 'open', 'A teacher cannot'), 'not_found', 'teacher');
  perform ic_test.as_user('staff');
  perform ic_test.expect(public.admin_set_class_booking(v_online, 'open', 'Staff cannot open'), 'owner_only', 'staff');
  perform ic_test.as_user('owner');
  perform ic_test.expect(public.admin_set_class_booking(v_online, 'open', 'short'), 'reason_required', 'reason');
  perform ic_test.expect(public.admin_set_class_booking(v_online, 'open', 'Verified and agreed'), 'saved', 'open');

  perform ic_test.as_user('s1');
  j := ic_test.expect(public.request_booking(p_online, 'ic-key-0001'), 'requested', 'request');
  v_booking := j ->> 'booking_id';
  -- The other class of the same teacher stays closed; the last seat is held.
  perform ic_test.expect(public.request_booking(p_group, 'ic-key-0002'), 'not_enabled', 'other class');
  perform ic_test.as_user('s2');
  perform ic_test.expect(public.request_booking(p_online, 'ic-key-0003'), 'no_seats', 'capacity');
  perform ic_test.expect(public.my_class_access(v_booking::uuid), 'not_found', 'another student');
  perform ic_test.as_user('s1');
  perform ic_test.expect(public.my_class_access(v_booking::uuid), 'not_found', 'access before confirmation');

  perform ic_test.as_user('teacher2');
  perform ic_test.expect(public.teacher_decide_booking(v_booking::uuid, true), 'not_found', 'other teacher decides');
  perform ic_test.as_user('co_a');
  perform ic_test.expect(public.decide_booking(v_booking::uuid, true), 'not_found', 'a center decides');

  perform ic_test.as_user('owner');
  perform ic_test.expect(public.admin_set_class_booking(v_online, 'pause', 'Checking the class'), 'saved', 'pause');
  perform ic_test.as_user('s2');
  perform ic_test.expect(public.request_booking(p_online, 'ic-key-0004'), 'not_enabled', 'paused');
  perform ic_test.as_user('teacher');
  j := public.teacher_booking_requests('ic-t');
  if (j -> 'requests' -> 0) ?| array['phone', 'whatsapp_number', 'date_of_birth', 'email'] then
    raise exception 'private student data: %', j;
  end if;
  j := ic_test.expect(public.teacher_decide_booking(v_booking::uuid, true), 'decided', 'waiting request while paused');

  perform ic_test.as_user('s1');
  j := ic_test.expect(public.my_class_access(v_booking::uuid), 'access', 'confirmed access');
  if j ->> 'join_url' <> 'https://meet.example.org/room' then raise exception 'join link: %', j; end if;
  perform ic_test.expect(public.my_ticket(v_booking::uuid, current_date + 10, '17:00'),
                         'no_ticket_for_this_class', 'no QR ticket online');

  perform ic_test.as_user('owner');
  perform ic_test.expect(public.admin_set_class_booking(v_online, 'close', 'Closing the class now'), 'saved', 'close');
  j := public.admin_class_booking(v_online);
  if (j ->> 'confirmed_bookings')::integer <> 1 or j ->> 'state' <> 'closed'
     or jsonb_array_length(j -> 'history') <> 3 then
    raise exception 'after closing: %', j;
  end if;
  reset role;
  if (select status from public.bookings where id = v_booking::uuid) <> 'confirmed' then
    raise exception 'closing cancelled a confirmed booking';
  end if;
  if ic_test.state_of($q$update public.class_booking_events set reason = 'rewritten'$q$) <> '42501'
     or ic_test.state_of('delete from public.class_booking_events') <> '42501' then
    raise exception 'the activation history can be rewritten';
  end if;
  if (select count(*) from public.audit_log where entity = 'offering' and entity_id = v_online
        and action in ('booking_open', 'booking_paused', 'booking_closed')) <> 3 then
    raise exception 'activation not audited';
  end if;
  update public.platform_flags set real_bookings_enabled = false;
end;
$$;

-- 5. Center classes are proposed by affiliated teachers and decided by staff.
do $$
declare
  j jsonb;
  data jsonb;
begin
  data := current_setting('ic.form')::jsonb || jsonb_build_object('delivery_mode', 'hybrid',
    'title', 'IC Center physics', 'price_unit', 'per_month', 'capacity', 20,
    'slots', jsonb_build_array(jsonb_build_object('day', 'thursday', 'start', '15:00', 'end', '16:00')));
  set local role authenticated;
  perform ic_test.as_user('teacher');
  perform ic_test.expect(public.teacher_propose_class('ic-t', 'ic-b-1', null, data), 'not_affiliated', 'center B');
  j := ic_test.expect(public.teacher_propose_class('ic-t', 'ic-a-1', null, data), 'proposed', 'proposal');
  perform set_config('ic.proposal', j ->> 'proposal_id', true);
  perform ic_test.expect(public.center_decide_class_proposal(current_setting('ic.proposal')::uuid, true, null),
                         'not_found', 'the teacher approving');
  perform ic_test.as_user('co_b');
  perform ic_test.expect(public.center_decide_class_proposal(current_setting('ic.proposal')::uuid, true, null),
                         'not_found', 'another center approving');
  perform ic_test.expect(public.center_class_proposals('ic-a'), 'not_found', 'another center reading');
  perform ic_test.as_user('co_a');
  j := ic_test.expect(public.center_decide_class_proposal(current_setting('ic.proposal')::uuid, true, null),
                      'approved', 'center approves');
  perform set_config('ic.center_class', j ->> 'offering_id', true);
  perform ic_test.as_user('teacher');
  perform ic_test.expect(public.teacher_save_class('ic-t', current_setting('ic.center_class'), data),
                         'not_found', 'a teacher editing a center class');
  perform ic_test.expect(public.teacher_set_booking_enabled(current_setting('ic.center_class'), true),
                         'not_found', 'a teacher enabling center bookings');
  reset role;
  if not exists (select 1 from public.offerings o join public.class_details d on d.offering_id = o.id
                  where o.id = current_setting('ic.center_class') and o.status = 'draft'
                    and o.branch_id = 'ic-a-1' and d.hosting = 'center' and d.delivery_mode = 'hybrid') then
    raise exception 'the approved center class is wrong';
  end if;
end;
$$;

-- 5b. Migration 49: booked facts stay as booked (independent classes).
do $$
declare
  j jsonb;
  v_online text := current_setting('ic.online');
  form jsonb := current_setting('ic.form')::jsonb || '{"price_piasters":25000}'::jsonb;
  p public.booking_periods%rowtype;
  change record;
begin
  select * into p from public.booking_periods where offering_id = v_online;
  set local role authenticated;
  perform ic_test.as_user('teacher');
  for change in select * from (values
      ('{"slots":[{"day":"friday","start":"17:00","end":"18:00"}]}', 'times_committed'),
      ('{"grade_ids":["secondary-2"]}', 'classification_committed'),
      ('{"hosting":"private_group","delivery_mode":"hybrid","group_name":"G","area_id":"shoubra","venue_address":"1 Street"}',
       'delivery_committed'),
      ('{"capacity":0}', 'capacity_below_used')) v(patch, wanted) loop
    perform ic_test.expect(public.teacher_save_class('ic-t', v_online, form || change.patch::jsonb),
                           change.wanted, 'booked class: ' || change.wanted);
  end loop;
  perform ic_test.expect(public.teacher_save_class('ic-t', v_online,
      form || jsonb_build_object('ends_on', current_date + 20)), 'dates_committed', 'cutting booked lectures');
  perform ic_test.expect(public.teacher_save_period(v_online, p.id, p.label, p.starts_on, p.ends_on, p.opens_on,
      p.price_piasters + 100, p.quota), 'price_committed', 'price of a held seat');
  perform ic_test.expect(public.teacher_save_period(v_online, p.id, p.label, p.starts_on, p.ends_on + 7, p.opens_on,
      p.price_piasters, p.quota), 'dates_committed', 'dates of a booked period');
  perform ic_test.expect(public.teacher_save_period(v_online, p.id, p.label, p.starts_on, p.ends_on, p.opens_on,
      p.price_piasters, 0), 'quota_below_used', 'fewer seats than given');
  -- Migration 50: nothing unreviewed reaches a student, so a booked class keeps its words.
  perform ic_test.expect(public.teacher_save_period(v_online, p.id, 'Renamed term', p.starts_on, p.ends_on,
      p.opens_on, p.price_piasters, p.quota, false), 'content_committed', 'renaming a booked period');
  perform ic_test.expect(public.teacher_save_period(v_online, p.id, p.label, p.starts_on, p.ends_on,
      p.opens_on, p.price_piasters, p.quota, false), 'saved', 'safe period edit');
  j := ic_test.expect(public.teacher_class_periods(v_online), 'periods', 'periods');
  if not (j -> 'periods' -> 0 ->> 'price_locked')::boolean or not (j -> 'periods' -> 0 ->> 'dates_locked')::boolean then
    raise exception 'locks not reported: %', j;
  end if;
  perform ic_test.as_user('teacher2');
  perform ic_test.expect(public.teacher_class_periods(v_online), 'not_found', 'another teacher reading periods');
  perform ic_test.expect(public.teacher_save_period(v_online, p.id, 'x', p.starts_on, p.ends_on, p.opens_on,
      p.price_piasters, p.quota), 'not_found', 'another teacher editing');

  -- A period nobody booked may be moved; its lectures are made again.
  perform ic_test.as_user('teacher');
  j := ic_test.expect(public.teacher_save_period(v_online, null, 'Next', current_date + 10, current_date + 40,
      current_date, 20000, 1), 'saved', 'second period');
  -- Moved after the booked term: lectures are shared by every package of a class, so a
  -- package that overlaps a full lecture has no seats either.
  perform ic_test.expect(public.teacher_save_period(v_online, j ->> 'period_id', 'Next', current_date + 61,
      current_date + 80, current_date, 30000, 1), 'saved', 'moving an unbooked period');
  reset role;
  if exists (select 1 from public.period_sessions s where s.period_id = j ->> 'period_id'
               and s.session_date < current_date + 61) then
    raise exception 'old lectures stayed after moving the period';
  end if;
  if (select count(*) from public.period_sessions s where s.period_id = j ->> 'period_id') = 0 then
    raise exception 'a moved period has no lectures';
  end if;
end;
$$;

-- 5c. Migration 49: changing a center class needs the center, and keeps bookings.
do $$
declare
  j jsonb;
  v_class text := current_setting('ic.center_class');
  current jsonb;
  v_first uuid;
  v_second uuid;
  v_period text;
begin
  set local role authenticated;
  perform ic_test.as_user('teacher2');
  perform ic_test.expect(public.teacher_class_for_change(v_class), 'not_found', 'another teacher');
  perform ic_test.as_user('teacher');
  current := ic_test.expect(public.teacher_class_for_change(v_class), 'class', 'current facts') -> 'data';
  if current ->> 'title' <> 'IC Center physics' or jsonb_array_length(current -> 'slots') <> 1 then
    raise exception 'current facts: %', current;
  end if;
  j := ic_test.expect(public.teacher_propose_class('ic-t', 'ic-a-1', v_class,
        current || '{"title":"IC Renamed","price_piasters":30000}'), 'proposed', 'change');
  v_first := (j ->> 'proposal_id')::uuid;
  j := ic_test.expect(public.teacher_propose_class('ic-t', 'ic-a-1', v_class,
        current || '{"capacity":25}'), 'proposed', 'second change');
  v_second := (j ->> 'proposal_id')::uuid;
  reset role;
  -- Nothing changed yet.
  if (select title from public.class_details where offering_id = v_class) <> 'IC Center physics' then
    raise exception 'a proposal changed the class by itself';
  end if;
  set local role authenticated;
  perform ic_test.as_user('co_b');
  perform ic_test.expect(public.center_decide_class_proposal(v_first, true, null), 'not_found', 'other center');
  perform ic_test.as_user('co_a');
  j := public.center_class_proposals('ic-a') -> 'proposals' -> 0;
  if j -> 'before' ->> 'title' <> 'IC Center physics' or (j ->> 'stale')::boolean then
    raise exception 'center view: %', j;
  end if;
  perform ic_test.expect(public.center_decide_class_proposal(v_first, true, null), 'approved', 'apply change');
  perform ic_test.expect(public.center_decide_class_proposal(v_second, true, null),
                         'class_changed_since', 'outdated change');
  reset role;
  if not exists (select 1 from public.class_details d join public.offerings o on o.id = d.offering_id
                  where o.id = v_class and d.title = 'IC Renamed' and o.price_piasters = 30000 and d.capacity = 20) then
    raise exception 'the change was not applied as proposed';
  end if;

  -- A student's confirmed seat (inserted directly: real booking stays closed).
  insert into public.booking_periods (offering_id, kind, label, starts_on, ends_on, opens_on, price_piasters,
                                      quota, quota_confirmed_on)
  values (v_class, 'month', 'IC month', current_date + 10, current_date + 40, current_date, 30000, 5, current_date)
  returning id into v_period;
  insert into public.period_sessions (period_id, session_date, start_time, end_time)
  values (v_period, current_date + 12, '15:00', '16:00');
  set local session_replication_role = replica;
  insert into public.bookings (student_id, period_id, status, hold_ends_at, idempotency_key,
                               agreed_price_piasters, agreed_session_count, agreed_kind, agreed_pricing_model)
  values (current_setting('ic.s2')::uuid, v_period, 'confirmed', now() + interval '1 day', 'ic-center-seat',
          30000, 1, 'month', 'fixed');
  set local session_replication_role = origin;

  set local role authenticated;
  perform ic_test.as_user('teacher');
  current := public.teacher_class_for_change(v_class) -> 'data';
  j := ic_test.expect(public.teacher_propose_class('ic-t', 'ic-a-1', v_class,
        current || '{"slots":[{"day":"friday","start":"15:00","end":"16:00"}]}'), 'proposed', 'move times');
  v_first := (j ->> 'proposal_id')::uuid;
  j := ic_test.expect(public.teacher_propose_class('ic-t', 'ic-a-1', v_class,
        current || '{"description":"Bring your book."}'), 'proposed', 'harmless change');
  v_second := (j ->> 'proposal_id')::uuid;
  perform ic_test.as_user('co_a');
  perform ic_test.expect(public.center_decide_class_proposal(v_first, true, null), 'times_committed',
                         'times students booked');
  perform ic_test.expect(public.center_decide_class_proposal(v_second, true, null), 'approved', 'harmless');
  reset role;
  if (select status from public.class_proposals where id = v_first) <> 'pending'
     or (select count(*) from public.schedule_slots where offering_id = v_class and day = 'thursday') <> 1 then
    raise exception 'a refused change left a trace';
  end if;
end;
$$;

-- 5e. Migration 49: what running the dashboards found.
do $$
declare
  j jsonb;
  current jsonb;
  c jsonb;
begin
  -- A center class that never had a title or a capacity can still be changed.
  insert into public.offerings (id, teacher_id, branch_id, subject_id, group_label, status)
  values ('ic-plain', 'ic-t', 'ic-a-1', 'physics', 'Plain', 'draft');
  insert into public.offering_grades values ('ic-plain', 'secondary-3');
  set local role authenticated;
  perform ic_test.as_user('teacher');
  current := public.teacher_class_for_change('ic-plain') -> 'data';
  j := current || jsonb_build_object('system_id', 'thanaweya-amma', 'grade_ids', jsonb_build_array('secondary-3'),
         'track_scope', 'all', 'track_ids', '[]'::jsonb, 'price_piasters', 22000, 'price_unit', 'per_session',
         'academic_year_id', (select id from public.academic_years
                               where current_date between starts_on and ends_on));
  perform ic_test.expect(public.teacher_propose_class('ic-t', 'ic-a-1', 'ic-plain', j), 'proposed', 'untitled change');
  perform ic_test.expect(public.teacher_propose_class('ic-t', 'ic-a-1', null, j), 'invalid_form',
                         'a new class still needs a title');

  -- A hybrid private group is not reported as "online", is marked independent, and a
  -- class students cannot book is not reported as taking bookings.
  for c in select jsonb_array_elements(public.teacher_classes('ic-t') -> 'classes') loop
    if c ->> 'offering_id' = current_setting('ic.group')
       and (c ->> 'mode' <> 'hybrid' or not (c ->> 'independent')::boolean) then
      raise exception 'private group: %', c;
    end if;
    if c ->> 'offering_id' = 'ic-plain' and (c ->> 'booking_state' <> 'closed' or (c ->> 'independent')::boolean) then
      raise exception 'plain class: %', c;
    end if;
  end loop;
  if jsonb_array_length(public.teacher_classes('ic-t') -> 'classes') < 3 then raise exception 'classes lost'; end if;
  reset role;
  delete from public.class_proposals where offering_id = 'ic-plain';
  delete from public.offerings where id = 'ic-plain';
end;
$$;

-- 5d. Migration 49: anyone may know only whether a listed class takes bookings.
do $$
declare
  v_online text := current_setting('ic.online');
  states jsonb;
begin
  set local role anon;
  select jsonb_object_agg(offering_id, state) into states from public.class_booking_states('ic-t');
  if states ->> v_online <> 'closed' or states ->> current_setting('ic.group') <> 'closed'
     or states ? current_setting('ic.center_class') then
    raise exception 'states of closed and draft classes: %', states;
  end if;
  if ic_test.state_of('select public.class_snapshot(''x'')') <> '42501'
     or ic_test.state_of('select public.class_commitments(''x'')') <> '42501'
     or ic_test.state_of('select public.teacher_class_periods(''x'')') <> '42501' then
    raise exception 'an internal class function is callable by anyone';
  end if;
  reset role;
  set local role authenticated;
  if ic_test.state_of($q$select public.teacher_save_class_unchecked('ic-t', null, '{}')$q$) <> '42501' then
    raise exception 'the unchecked save is callable';
  end if;
  reset role;

  update public.platform_flags set real_bookings_enabled = true;
  update public.booking_periods set bookings_open = true where offering_id = v_online;
  set local role authenticated;
  perform ic_test.as_user('owner');
  perform ic_test.expect(public.admin_set_class_booking(v_online, 'reopen', 'Open again for the test'), 'saved', 're');
  reset role;
  set local role anon;
  select jsonb_object_agg(offering_id, state) into states from public.class_booking_states('ic-t');
  -- The first period's one seat is taken; the second, unbooked one is open.
  if states ->> v_online <> 'open' then raise exception 'open: %', states; end if;
  reset role;
  update public.booking_periods set quota = 0 where offering_id = v_online and label = 'Next';
  set local role anon;
  select jsonb_object_agg(offering_id, state) into states from public.class_booking_states('ic-t');
  if states ->> v_online <> 'full' then raise exception 'full: %', states; end if;
  reset role;
  set local role authenticated;
  perform ic_test.as_user('owner');
  perform ic_test.expect(public.admin_set_class_booking(v_online, 'pause', 'Pausing for the test'), 'saved', 'pause');
  reset role;
  set local role anon;
  select jsonb_object_agg(offering_id, state) into states from public.class_booking_states('ic-t');
  if states ->> v_online <> 'paused' then raise exception 'paused: %', states; end if;
  reset role;
  set local role authenticated;
  perform ic_test.as_user('owner');
  perform ic_test.expect(public.admin_set_class_booking(v_online, 'close', 'Closing after the test'), 'saved', 'close');
  reset role;
  update public.platform_flags set real_bookings_enabled = false;
end;
$$;

-- 6. Lifecycle: disconnect, archive, restore, delete only what has no history.
do $$
declare
  j jsonb;
begin
  set local role authenticated;
  perform ic_test.as_user('staff');
  perform ic_test.expect(public.admin_disconnect_teacher_account('ic-t', 'Account replaced'),
                         'disconnected', 'disconnect');
  perform ic_test.as_user('teacher');
  perform ic_test.expect(public.teacher_profile_extras('ic-t'), 'not_found', 'access after disconnect');
  perform ic_test.expect(public.teacher_booking_requests('ic-t'), 'not_found', 'requests after disconnect');
  perform ic_test.as_user('staff');
  perform ic_test.expect(public.admin_archive_teacher('ic-t', true, 'No longer teaching'), 'archived', 'archive');
  if ic_test.count_of($q$select (public.admin_teachers('IC Teacher', 'all', 0, 20) ->> 'total')::bigint$q$) <> 0
     or ic_test.count_of($q$select (public.admin_teachers('IC Teacher', 'archived', 0, 20) ->> 'total')::bigint$q$) <> 1 then
    raise exception 'archived lists';
  end if;
  reset role;
  set local role anon;
  if ic_test.count_of($q$select count(*) from public.teachers where id = 'ic-t'$q$) <> 0
     or ic_test.count_of(format('select count(*) from public.offerings where id = %L', current_setting('ic.online'))) <> 0
     or ic_test.count_of($q$select count(*) from public.teacher_links where teacher_id = 'ic-t'$q$) <> 0 then
    raise exception 'an archived teacher is still public';
  end if;
  reset role;
  if (select count(*) from public.bookings b join public.booking_periods p on p.id = b.period_id
        join public.offerings o on o.id = p.offering_id where o.teacher_id = 'ic-t') <> 2 then
    raise exception 'history lost';
  end if;
  set local role authenticated;
  perform ic_test.as_user('owner');
  j := ic_test.expect(public.admin_delete_teacher('ic-t', 'IC Teacher', 'Trying to delete'),
                      'has_dependencies', 'delete with history');
  if not (j -> 'blockers') ? 'has_classes' or not (j -> 'blockers') ? 'has_agreement' then
    raise exception 'blockers: %', j;
  end if;
  perform ic_test.expect(public.admin_delete_teacher('ic-empty', 'IC Mistake', 'Entered by mistake'),
                         'has_dependencies', 'delete before archiving');
  perform ic_test.expect(public.admin_archive_teacher('ic-empty', true, 'Entered by mistake'), 'archived', 'archive 2');
  perform ic_test.as_user('staff');
  perform ic_test.expect(public.admin_delete_teacher('ic-empty', 'IC Mistake', 'Entered by mistake'),
                         'owner_only', 'staff delete');
  perform ic_test.as_user('owner');
  perform ic_test.expect(public.admin_delete_teacher('ic-empty', 'Wrong', 'Entered by mistake'),
                         'name_mismatch', 'name');
  perform ic_test.expect(public.admin_delete_teacher('ic-empty', 'IC Mistake', 'Entered by mistake'),
                         'deleted', 'delete');
  perform ic_test.expect(public.admin_archive_teacher('ic-t', false, 'Teaching again'), 'restored', 'restore');
  reset role;
  if (select status from public.teachers where id = 'ic-t') = 'published' then
    raise exception 'restore published the teacher';
  end if;
  raise notice 'teacher independence tests passed';
end;
$$;

-- 6. Deleting a reviewer's account clears the reference on the record and keeps
--    the account ID in the private authorship list only.
do $$
declare
  v_staff uuid := current_setting('ic.staff')::uuid;
  v_missing text;
begin
  select string_agg(a, ', ') into v_missing
    from unnest(array['teacher_archived', 'link_reviewed', 'class_reviewed', 'proposal_decided']) a
   where not exists (select 1 from public.review_authorship r where r.action = a);
  if v_missing is not null then raise exception 'no author recorded for %', v_missing; end if;
  if not exists (select 1 from public.teacher_links where reviewed_by = v_staff) then
    raise exception 'expected a link reviewed by the staff administrator';
  end if;
  delete from auth.users where id = v_staff;
  if exists (select 1 from public.teacher_links where reviewed_by = v_staff)
     or exists (select 1 from public.class_details where reviewed_by = v_staff) then
    raise exception 'the deleted account is still referenced on records';
  end if;
  if not exists (select 1 from public.review_authorship where actor = v_staff and action = 'link_reviewed') then
    raise exception 'the reviewer was forgotten';
  end if;
  if exists (select 1 from public.role_grants where account_id = v_staff) then
    raise exception 'the deleted account kept a role';
  end if;
  -- The kept ID opens nothing. A token issued before the deletion still names
  -- the account until it expires: it is nobody's.
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', v_staff, 'role', 'authenticated', 'aal', 'aal2')::text, true);
  set local role authenticated;
  if public.admin_teacher_lifecycle('ic-t') ->> 'reason' is distinct from 'not_found' then
    raise exception 'a deleted account still reads as an administrator';
  end if;
  if ic_test.state_of('select 1 from public.review_authorship') <> '42501' then
    raise exception 'a client can read who reviewed';
  end if;
  reset role;
  -- Nothing decides access from this table: only its writer names it.
  if (select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
       where n.nspname = 'public' and p.prosrc like '%review_authorship%') <> 1
     or exists (select 1 from pg_policies where coalesce(qual, '') || coalesce(with_check, '') like '%review_authorship%')
     or exists (select 1 from pg_views where schemaname = 'public' and definition like '%review_authorship%') then
    raise exception 'something other than its writer uses review_authorship';
  end if;
  raise notice 'review authorship tests passed';
end;
$$;

rollback;
