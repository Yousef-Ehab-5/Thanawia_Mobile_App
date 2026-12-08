-- Tests for 20261127000010_center_team_and_profile.sql. Everything is rolled
-- back; ids start with "ct-". Look for the notice "center team tests passed".

begin;

create schema ct_test;
grant usage on schema ct_test to authenticated;
create function ct_test.call(stmt text) returns jsonb language plpgsql as $$
declare j jsonb; begin execute stmt into j; return j; end; $$;
create function ct_test.state_of(stmt text) returns text language plpgsql as $$
begin execute stmt; return '00000'; exception when others then return sqlstate; end; $$;
create function ct_test.count_of(stmt text) returns bigint language plpgsql as $$
declare n bigint; begin execute stmt into n; return n; end; $$;
create function ct_test.as_user(who text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('ct.' || who), 'role', 'authenticated')::text, true);
end; $$;
grant execute on all functions in schema ct_test to authenticated;

do $$
declare
  ids uuid[] := array[gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid(),
                      gen_random_uuid(), gen_random_uuid()];
  names text[] := array['owner_a', 'staff_a', 'owner_b', 'teacher3', 'teacher5', 'newcomer'];
  born text := (current_date - interval '16 years')::date::text;
  i integer;
begin
  for i in 1..6 loop
    insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
    values (ids[i], '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            'ct-' || names[i] || '@example.test', now(),
            jsonb_build_object('first_name', 'Test', 'second_name', 'Center', 'last_name', 'Person', 'date_of_birth', born,
              'area_id', 'shoubra', 'system_id', 'thanaweya-amma', 'grade_id', 'secondary-3', 'track_id', 'ta-science'));
    perform set_config('ct.' || names[i], ids[i]::text, true);
  end loop;
  insert into public.centers (id, name, status, is_demo) values
    ('ct-a', 'CT A', 'published', true), ('ct-b', 'CT B', 'published', false);
  insert into public.branches (id, center_id, name, area_id, status, verified_on, is_demo) values
    ('ct-a-1', 'ct-a', 'A one', 'shoubra', 'published', current_date, true);
  insert into public.teachers (id, name, main_subject_id, status, is_demo) values
    ('ct-t1', 'CT Listed', 'physics', 'published', true),   -- active, with a listed class at A
    ('ct-t2', 'CT Real', 'math', 'published', false),       -- real: not for a demo center
    ('ct-t3', 'CT Demo', 'physics', 'published', true),
    ('ct-t4', 'CT Draft', 'physics', 'draft', true),
    ('ct-t5', 'CT Other', 'physics', 'published', true);
  insert into public.teacher_center_affiliations (teacher_id, center_id, status) values
    ('ct-t1', 'ct-a', 'active');
  insert into public.offerings (id, teacher_id, branch_id, subject_id, status, is_demo)
  values ('ct-o1', 'ct-t1', 'ct-a-1', 'physics', 'published', true);
  insert into public.role_grants (account_id, role, center_id) values
    (ids[1], 'center_owner', 'ct-a'), (ids[2], 'center_staff', 'ct-a'), (ids[3], 'center_owner', 'ct-b');
  insert into public.role_grants (account_id, role, teacher_id) values
    (ids[4], 'teacher', 'ct-t3'), (ids[5], 'teacher', 'ct-t5');
  insert into storage.objects (bucket_id, name) values
    ('center-photos', 'ct-a/cover.png'), ('center-photos', 'ct-b/cover.png');
end;
$$;

do $$
declare
  j jsonb;
  staff_grant uuid;
  owner_grant uuid;
begin
  set local role authenticated;

  -- Assignments: owner only; published teachers of the same kind (demo/real).
  perform ct_test.as_user('staff_a');
  j := ct_test.call($q$select public.center_request_teacher('ct-a', 'ct-t3')$q$);
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'staff requested: %', j; end if;
  perform ct_test.as_user('owner_b');
  j := ct_test.call($q$select public.center_request_teacher('ct-a', 'ct-t3')$q$);
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'B requested for A: %', j; end if;
  perform ct_test.as_user('owner_a');
  j := ct_test.call($q$select public.center_request_teacher('ct-a', 'ct-t2')$q$);
  if j ->> 'reason' is distinct from 'invalid_teacher' then raise exception 'real teacher at demo center: %', j; end if;
  j := ct_test.call($q$select public.center_request_teacher('ct-a', 'ct-t4')$q$);
  if j ->> 'reason' is distinct from 'invalid_teacher' then raise exception 'draft teacher: %', j; end if;
  j := ct_test.call($q$select public.center_request_teacher('ct-a', 'ct-t3')$q$);
  if j ->> 'outcome' is distinct from 'requested' then raise exception 'request: %', j; end if;
  j := ct_test.call($q$select public.center_request_teacher('ct-a', 'ct-t3')$q$);
  if j ->> 'reason' is distinct from 'already_assigned' then raise exception 'twice: %', j; end if;

  -- A pending teacher cannot be given a class, and the center cannot activate it.
  j := ct_test.call($q$select public.center_save_offering('ct-a', null, 'ct-t3', 'ct-a-1', 'physics', null, 20000, 'per_session', array['secondary-3'])$q$);
  if j ->> 'reason' is distinct from 'teacher_not_assigned' then raise exception 'pending teacher got a class: %', j; end if;
  j := ct_test.call($q$select public.decide_teacher_assignment('ct-t3', 'ct-a', true)$q$);
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'center accepted for teacher: %', j; end if;
  if ct_test.state_of($q$update public.teacher_center_affiliations set status = 'active' where teacher_id = 'ct-t3'$q$) <> '42501' then
    raise exception 'direct assignment write allowed';
  end if;

  -- Another teacher cannot answer; the teacher accepts; the class can be created.
  perform ct_test.as_user('teacher5');
  j := ct_test.call($q$select public.decide_teacher_assignment('ct-t3', 'ct-a', true)$q$);
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'other teacher decided: %', j; end if;
  perform ct_test.as_user('teacher3');
  j := ct_test.call($q$select public.decide_teacher_assignment('ct-t3', 'ct-a', true)$q$);
  if j ->> 'outcome' is distinct from 'active' then raise exception 'accept: %', j; end if;
  j := ct_test.call($q$select public.decide_teacher_assignment('ct-t3', 'ct-a', false)$q$);
  if j ->> 'reason' is distinct from 'not_pending' then raise exception 'decided twice: %', j; end if;
  perform ct_test.as_user('staff_a');
  j := ct_test.call($q$select public.center_save_offering('ct-a', null, 'ct-t3', 'ct-a-1', 'physics', null, 20000, 'per_session', array['secondary-3'])$q$);
  if j ->> 'outcome' is distinct from 'saved' then raise exception 'class for accepted teacher: %', j; end if;

  -- Ending: refused while a class is listed; a draft class does not block it.
  perform ct_test.as_user('owner_a');
  j := ct_test.call($q$select public.center_end_teacher('ct-a', 'ct-t1')$q$);
  if j ->> 'reason' is distinct from 'teacher_has_classes' then raise exception 'ended with listed class: %', j; end if;
  j := ct_test.call($q$select public.center_end_teacher('ct-a', 'ct-t3')$q$);
  if j ->> 'outcome' is distinct from 'ended' then raise exception 'end: %', j; end if;
  j := ct_test.call($q$select public.center_end_teacher('ct-a', 'ct-t3')$q$);
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'ended twice: %', j; end if;
  -- Asking again starts a new pending request.
  j := ct_test.call($q$select public.center_request_teacher('ct-a', 'ct-t3')$q$);
  if j ->> 'outcome' is distinct from 'requested' then raise exception 're-request: %', j; end if;
  if ct_test.count_of($q$select count(*) from public.teacher_center_affiliations where teacher_id = 'ct-t3' and status = 'pending'$q$) <> 1 then
    raise exception 're-request not pending';
  end if;

  -- Staff: the owner sees the members; staff and other centers see none.
  if ct_test.count_of($q$select count(*) from public.center_members('ct-a')$q$) <> 2 then
    raise exception 'owner members';
  end if;
  select m.grant_id into owner_grant from public.center_members('ct-a') m where m.role = 'center_owner';
  perform ct_test.as_user('staff_a');
  if ct_test.count_of($q$select count(*) from public.center_members('ct-a')$q$) <> 0 then raise exception 'staff lists members'; end if;
  j := ct_test.call($q$select public.center_invite_staff('ct-a', 'ct-newcomer@example.test')$q$);
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'staff invited staff: %', j; end if;
  perform ct_test.as_user('owner_b');
  if ct_test.count_of($q$select count(*) from public.center_members('ct-a')$q$) <> 0 then raise exception 'B lists A members'; end if;

  -- Staff join by invitation (migration 14, tested in staff_invitations_test.sql).
  perform ct_test.as_user('owner_a');
  j := ct_test.call($q$select public.center_invite_staff('ct-a', '  CT-Newcomer@Example.test ')$q$);
  if j ->> 'outcome' is distinct from 'invited' then raise exception 'invite staff: %', j; end if;
  perform ct_test.as_user('newcomer');
  j := ct_test.call(format('select public.accept_staff_invitation(%L)', j ->> 'code'));
  if j ->> 'outcome' is distinct from 'joined' then raise exception 'accept: %', j; end if;
  perform ct_test.as_user('owner_a');
  select m.grant_id into staff_grant from public.center_members('ct-a') m where m.role = 'center_staff'
     and m.email = 'ct-newcomer@example.test';
  -- Always staff, never owner.
  if ct_test.call(format($q$select to_jsonb(m) from public.center_members('ct-a') m where m.grant_id = %L$q$, staff_grant)) ->> 'role'
     is distinct from 'center_staff' then
    raise exception 'new member is not staff';
  end if;

  -- The newcomer is a member of A now, not of B.
  perform ct_test.as_user('newcomer');
  if not public.is_center_member('ct-a') or public.is_center_member('ct-b') then raise exception 'newcomer scope'; end if;

  -- Removing: B cannot remove A's staff; owners are not removed here.
  perform ct_test.as_user('owner_b');
  j := ct_test.call(format('select public.center_remove_staff(%L, %L)', 'ct-a', staff_grant));
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'B removed A staff: %', j; end if;
  j := ct_test.call(format('select public.center_remove_staff(%L, %L)', 'ct-b', staff_grant));
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'grant moved centers: %', j; end if;
  perform ct_test.as_user('owner_a');
  j := ct_test.call(format('select public.center_remove_staff(%L, %L)', 'ct-a', owner_grant));
  if j ->> 'reason' is distinct from 'owner_grant' then raise exception 'owner removed: %', j; end if;
  j := ct_test.call(format('select public.center_remove_staff(%L, %L)', 'ct-a', staff_grant));
  if j ->> 'outcome' is distinct from 'removed' then raise exception 'remove: %', j; end if;
  perform ct_test.as_user('newcomer');
  if public.is_center_member('ct-a') then raise exception 'removed staff still a member'; end if;

  -- No direct grant writes.
  if ct_test.state_of(format($q$insert into public.role_grants (account_id, role, center_id) values (%L, 'center_owner', 'ct-a')$q$,
                             current_setting('ct.newcomer'))) <> '42501' then
    raise exception 'direct grant write allowed';
  end if;

  -- Profile: owner only, own folder, existing file, bounded text.
  perform ct_test.as_user('staff_a');
  j := ct_test.call($q$select public.center_save_profile('ct-a', 'About A', null)$q$);
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'staff saved profile: %', j; end if;
  perform ct_test.as_user('owner_a');
  j := ct_test.call($q$select public.center_save_profile('ct-a', 'About A', 'ct-b/cover.png')$q$);
  if j ->> 'reason' is distinct from 'invalid_photo' then raise exception 'other folder: %', j; end if;
  j := ct_test.call($q$select public.center_save_profile('ct-a', 'About A', 'ct-a/missing.png')$q$);
  if j ->> 'reason' is distinct from 'invalid_photo' then raise exception 'missing file: %', j; end if;
  j := ct_test.call(format('select public.center_save_profile(%L, %L, null)', 'ct-a', repeat('x', 1001)));
  if j ->> 'reason' is distinct from 'invalid_description' then raise exception 'long text: %', j; end if;
  j := ct_test.call($q$select public.center_save_profile('ct-a', '  About A  ', 'ct-a/cover.png')$q$);
  if j ->> 'outcome' is distinct from 'saved' then raise exception 'profile: %', j; end if;
  if ct_test.call($q$select jsonb_build_object('description', c.description) from public.centers c where c.id = 'ct-a'$q$) ->> 'description' <> 'About A' then
    raise exception 'description not saved';
  end if;

  -- The owner's audit log has the team changes.
  if ct_test.count_of($q$select count(*) from public.audit_log where center_id = 'ct-a' and entity in ('teacher_assignment', 'staff', 'staff_invitation', 'center_profile')$q$) < 8 then
    raise exception 'audit entries missing';
  end if;
  reset role;
  raise notice 'center team tests passed';
end;
$$;

rollback;
