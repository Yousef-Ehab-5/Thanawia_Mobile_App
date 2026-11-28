-- Tests for 20261128000014_staff_invitations.sql. Everything is rolled back;
-- ids start with "si-". Look for the notice "staff invitation tests passed".

begin;

create schema si_test;
grant usage on schema si_test to authenticated;
create function si_test.call(stmt text) returns jsonb language plpgsql as $$
declare j jsonb; begin execute stmt into j; return j; end; $$;
create function si_test.state_of(stmt text) returns text language plpgsql as $$
begin execute stmt; return '00000'; exception when others then return sqlstate; end; $$;
create function si_test.count_of(stmt text) returns bigint language plpgsql as $$
declare n bigint; begin execute stmt into n; return n; end; $$;
create function si_test.as_user(who text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('si.' || who), 'role', 'authenticated')::text, true);
end; $$;
grant execute on all functions in schema si_test to authenticated;

do $$
declare
  ids uuid[] := array[gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid(),
                      gen_random_uuid(), gen_random_uuid(), gen_random_uuid()];
  names text[] := array['owner_a', 'staff_a', 'owner_b', 'invitee', 'other', 'unconfirmed', 'second'];
  born text := (current_date - interval '16 years')::date::text;
  i integer;
begin
  for i in 1..7 loop
    insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
    values (ids[i], '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            'si-' || names[i] || '@example.test',
            case when names[i] = 'unconfirmed' then null else now() end,
            jsonb_build_object('first_name', 'Test', 'second_name', 'Staff', 'last_name', 'Person', 'date_of_birth', born,
              'area_id', 'shoubra', 'system_id', 'thanaweya-amma', 'grade_id', 'secondary-3', 'track_id', 'ta-science'));
    perform set_config('si.' || names[i], ids[i]::text, true);
  end loop;
  insert into public.centers (id, name, status, is_demo) values
    ('si-a', 'SI A', 'published', true), ('si-b', 'SI B', 'published', true);
  insert into public.role_grants (account_id, role, center_id) values
    (ids[1], 'center_owner', 'si-a'), (ids[2], 'center_staff', 'si-a'), (ids[3], 'center_owner', 'si-b');
end;
$$;

do $$
declare
  j jsonb;
  known jsonb;
  unknown jsonb;
  code text;
  inv uuid;
  old_code text;
begin
  set local role authenticated;

  -- Only the center's owner invites.
  perform si_test.as_user('staff_a');
  j := si_test.call($q$select public.center_invite_staff('si-a', 'si-invitee@example.test')$q$);
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'staff invited: %', j; end if;
  perform si_test.as_user('owner_b');
  j := si_test.call($q$select public.center_invite_staff('si-a', 'si-invitee@example.test')$q$);
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'B invited for A: %', j; end if;
  perform si_test.as_user('invitee');
  j := si_test.call($q$select public.center_invite_staff('si-a', 'si-invitee@example.test')$q$);
  if j ->> 'reason' is distinct from 'not_found' then raise exception 'student invited: %', j; end if;

  -- The answer does not tell whether the email has an account.
  perform si_test.as_user('owner_a');
  j := si_test.call($q$select public.center_invite_staff('si-a', 'not an email')$q$);
  if j ->> 'reason' is distinct from 'invalid_email' then raise exception 'bad email: %', j; end if;
  known := si_test.call($q$select public.center_invite_staff('si-a', '  SI-Invitee@Example.test ')$q$);
  unknown := si_test.call($q$select public.center_invite_staff('si-a', 'nobody-here@example.test')$q$);
  if known ->> 'outcome' is distinct from 'invited' or unknown ->> 'outcome' is distinct from 'invited'
     or (select array_agg(k order by k) from jsonb_object_keys(known) k)
        is distinct from (select array_agg(k order by k) from jsonb_object_keys(unknown) k) then
    raise exception 'answers differ: % / %', known, unknown;
  end if;
  code := known ->> 'code';
  if code !~ '^[0-9A-F]{5}-[0-9A-F]{5}-[0-9A-F]{5}-[0-9A-F]{5}$' then raise exception 'code shape: %', code; end if;
  if (known ->> 'expires_at')::timestamptz < now() + interval '6 days' then raise exception 'expiry: %', known; end if;

  -- The owner lists invitations (never the code); others see none; no table access.
  if si_test.count_of($q$select count(*) from public.center_invitations('si-a') where status = 'pending'$q$) <> 2 then
    raise exception 'owner list';
  end if;
  if si_test.count_of($q$select count(*) from public.center_invitations('si-a') i where to_jsonb(i)::text ilike '%code%'$q$) <> 0 then
    raise exception 'list shows a code';
  end if;
  if si_test.state_of('select count(*) from public.staff_invitations') <> '42501' then
    raise exception 'invitations table readable';
  end if;
  perform si_test.as_user('staff_a');
  if si_test.count_of($q$select count(*) from public.center_invitations('si-a')$q$) <> 0 then raise exception 'staff list'; end if;
  perform si_test.as_user('owner_b');
  if si_test.count_of($q$select count(*) from public.center_invitations('si-a')$q$) <> 0 then raise exception 'B list'; end if;

  -- Only the invited, confirmed address can use the code; wrong codes say the same.
  perform si_test.as_user('other');
  j := si_test.call(format('select public.accept_staff_invitation(%L)', code));
  if j ->> 'reason' is distinct from 'invalid_code' then raise exception 'other account accepted: %', j; end if;
  j := si_test.call($q$select public.accept_staff_invitation('00000-00000-00000-00000')$q$);
  if j ->> 'reason' is distinct from 'invalid_code' then raise exception 'random code: %', j; end if;
  perform si_test.as_user('invitee');
  if public.is_center_member('si-a') then raise exception 'member before accepting'; end if;
  -- Spaces, case and dashes do not matter.
  j := si_test.call(format('select public.accept_staff_invitation(%L)', ' ' || lower(replace(code, '-', ' ')) || ' '));
  if j ->> 'outcome' is distinct from 'joined' or j ->> 'center_id' <> 'si-a' then raise exception 'accept: %', j; end if;
  if not public.is_center_member('si-a') or public.is_center_member('si-b') or public.is_center_owner('si-a') then
    raise exception 'scope after accepting';
  end if;
  j := si_test.call(format('select public.accept_staff_invitation(%L)', code));
  if j ->> 'reason' is distinct from 'invalid_code' then raise exception 'accepted twice: %', j; end if;

  -- An unconfirmed address cannot accept.
  perform si_test.as_user('owner_a');
  j := si_test.call($q$select public.center_invite_staff('si-a', 'si-unconfirmed@example.test')$q$);
  perform si_test.as_user('unconfirmed');
  j := si_test.call(format('select public.accept_staff_invitation(%L)', j ->> 'code'));
  if j ->> 'reason' is distinct from 'invalid_code' then raise exception 'unconfirmed accepted: %', j; end if;

  -- A new invitation replaces the pending one; revoking ends it.
  perform si_test.as_user('owner_a');
  old_code := si_test.call($q$select public.center_invite_staff('si-a', 'si-second@example.test')$q$) ->> 'code';
  j := si_test.call($q$select public.center_invite_staff('si-a', 'si-second@example.test')$q$);
  inv := (j ->> 'invitation_id')::uuid;
  if si_test.count_of($q$select count(*) from public.center_invitations('si-a') where email = 'si-second@example.test' and status = 'pending'$q$) <> 1 then
    raise exception 'replace';
  end if;
  perform si_test.as_user('owner_b');
  if si_test.call(format('select public.center_revoke_invitation(%L, %L)', 'si-a', inv)) ->> 'reason' is distinct from 'not_found'
     or si_test.call(format('select public.center_revoke_invitation(%L, %L)', 'si-b', inv)) ->> 'reason' is distinct from 'not_found' then
    raise exception 'B revoked A invitation';
  end if;
  perform si_test.as_user('owner_a');
  if si_test.call(format('select public.center_revoke_invitation(%L, %L)', 'si-a', inv)) ->> 'outcome' is distinct from 'revoked' then
    raise exception 'revoke';
  end if;
  if si_test.call(format('select public.center_revoke_invitation(%L, %L)', 'si-a', inv)) ->> 'reason' is distinct from 'not_pending' then
    raise exception 'revoked twice';
  end if;
  perform si_test.as_user('second');
  if si_test.call(format('select public.accept_staff_invitation(%L)', old_code)) ->> 'reason' is distinct from 'invalid_code'
     or si_test.call(format('select public.accept_staff_invitation(%L)', j ->> 'code')) ->> 'reason' is distinct from 'invalid_code' then
    raise exception 'replaced or revoked code accepted';
  end if;

  -- Expired: refused and listed as expired.
  perform si_test.as_user('owner_a');
  j := si_test.call($q$select public.center_invite_staff('si-a', 'si-second@example.test')$q$);
  perform set_config('si.expiring', j ->> 'invitation_id', true);
  perform set_config('si.expiring_code', j ->> 'code', true);
  reset role;
end;
$$;

update public.staff_invitations
   set created_at = now() - interval '9 days', expires_at = now() - interval '2 days'
 where id = current_setting('si.expiring')::uuid;

do $$
declare
  j jsonb;
  i integer;
begin
  set local role authenticated;
  perform si_test.as_user('second');
  j := si_test.call(format('select public.accept_staff_invitation(%L)', current_setting('si.expiring_code')));
  if j ->> 'reason' is distinct from 'invalid_code' then raise exception 'expired accepted: %', j; end if;
  perform si_test.as_user('owner_a');
  if si_test.call(format($q$select to_jsonb(i) from public.center_invitations('si-a') i where invitation_id = %L$q$,
                         current_setting('si.expiring'))) ->> 'status' <> 'expired' then
    raise exception 'not listed as expired';
  end if;

  -- No escalation: the owner's own invitation never changes the owner's role;
  -- staff and the invited cannot write grants or call the old function.
  j := si_test.call($q$select public.center_invite_staff('si-a', 'si-owner_a@example.test')$q$);
  j := si_test.call(format('select public.accept_staff_invitation(%L)', j ->> 'code'));
  if j ->> 'outcome' is distinct from 'already_member' then raise exception 'owner self-invite: %', j; end if;
  if si_test.count_of(format($q$select count(*) from public.center_members('si-a') where role = 'center_owner' and is_me$q$)) <> 1
     or si_test.count_of(format($q$select count(*) from public.center_members('si-a') where role = 'center_staff' and is_me$q$)) <> 0 then
    raise exception 'owner role changed';
  end if;
  if si_test.state_of($q$select public.center_add_staff('si-a', 'si-other@example.test')$q$) <> '42501' then
    raise exception 'direct add still callable';
  end if;
  perform si_test.as_user('invitee');
  if si_test.state_of(format($q$insert into public.role_grants (account_id, role, center_id) values (%L, 'center_owner', 'si-a')$q$,
                             current_setting('si.invitee'))) <> '42501' then
    raise exception 'grant write allowed';
  end if;
  if si_test.state_of(format($q$update public.staff_invitations set status = 'pending'$q$)) <> '42501' then
    raise exception 'invitation write allowed';
  end if;
  if si_test.state_of($q$select public.invitation_code_hash('x')$q$) <> '42501' then
    raise exception 'hash function callable';
  end if;

  -- A bounded number of pending invitations.
  perform si_test.as_user('owner_b');
  for i in 1..20 loop
    j := si_test.call(format('select public.center_invite_staff(%L, %L)', 'si-b', 'si-bulk' || i || '@example.test'));
    if j ->> 'outcome' is distinct from 'invited' then raise exception 'bulk %: %', i, j; end if;
  end loop;
  j := si_test.call($q$select public.center_invite_staff('si-b', 'si-bulk21@example.test')$q$);
  if j ->> 'reason' is distinct from 'too_many_invitations' then raise exception 'limit: %', j; end if;

  -- Audit: invite, revoke and accept are recorded, never with a code.
  perform si_test.as_user('owner_a');
  if si_test.count_of($q$select count(*) from public.audit_log where center_id = 'si-a' and entity = 'staff_invitation' and action = 'invite'$q$) < 6
     or si_test.count_of($q$select count(*) from public.audit_log where center_id = 'si-a' and entity = 'staff_invitation' and action = 'revoke'$q$) <> 1
     or si_test.count_of($q$select count(*) from public.audit_log where center_id = 'si-a' and entity = 'staff_invitation' and action = 'accept'$q$) <> 1 then
    raise exception 'audit entries';
  end if;
  if si_test.count_of($q$select count(*) from public.audit_log where center_id = 'si-a' and details ? 'code'$q$) <> 0 then
    raise exception 'audit holds a code';
  end if;
  reset role;
  raise notice 'staff invitation tests passed';
end;
$$;

rollback;
