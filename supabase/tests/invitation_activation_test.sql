-- Account activation through invitations (pre-launch refinement): an account
-- made without student details accepts an invitation and receives exactly the
-- invited role, no student profile and no other role; an existing account
-- adds a second role; the wrong email, an unconfirmed email, a revoked or an
-- expired code is refused and the invitation stays usable (except revoked
-- and expired); an administrator invitation gives the staff level only.
-- Rolled back; emails start with "ia-". Look for "invitation activation
-- tests passed".

begin;

create schema ia_test;
grant usage on schema ia_test to anon, authenticated;
create function ia_test.as_user(who uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', who, 'role', 'authenticated', 'aal', 'aal1')::text, true);
end; $$;
create function ia_test.new_user(email text, confirmed boolean) returns uuid language plpgsql as $$
declare id uuid := gen_random_uuid();
begin
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
  values (id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', email,
          case when confirmed then now() end,
          jsonb_build_object('full_name', 'Ia Person', 'phone', '01012345678', 'account_kind', 'staff'));
  return id;
end; $$;
create function ia_test.invite(role text, center text, teacher text, email text, code text,
                               expires timestamptz default now() + interval '7 days') returns void
language sql as $$
  insert into public.role_invitations (role, center_id, teacher_id, email, code_hash, invited_by, created_at, expires_at)
  values (role, center, teacher, email, public.invitation_code_hash(code), null,
          least(now(), expires - interval '1 minute'), expires)
$$;
grant execute on all functions in schema ia_test to anon, authenticated;

do $$
declare
  owner uuid;
  intruder uuid;
  unconfirmed uuid;
  j jsonb;
begin
  insert into public.centers (id, name, status, is_demo) values
    ('ia-c', 'IA Center', 'published', true), ('ia-c2', 'IA Second Center', 'published', true);
  insert into public.teachers (id, name, main_subject_id, status, is_demo)
  values ('ia-t', 'IA Teacher', 'physics', 'published', true);
  owner := ia_test.new_user('ia-owner@example.test', true);
  intruder := ia_test.new_user('ia-intruder@example.test', true);
  unconfirmed := ia_test.new_user('ia-unconfirmed@example.test', false);
  perform ia_test.invite('center_owner', 'ia-c', null, 'ia-owner@example.test', 'IAOWN-AAAAA-BBBBB-CCCCC');
  perform ia_test.invite('teacher', null, 'ia-t', 'ia-owner@example.test', 'IATEA-AAAAA-BBBBB-CCCCC');
  perform ia_test.invite('thanawia_admin', null, null, 'ia-owner@example.test', 'IAADM-AAAAA-BBBBB-CCCCC');
  perform ia_test.invite('center_owner', 'ia-c', null, 'ia-unconfirmed@example.test', 'IAUNC-AAAAA-BBBBB-CCCCC');
  perform ia_test.invite('center_owner', 'ia-c2', null, 'ia-owner@example.test', 'IAEXP-AAAAA-BBBBB-CCCCC',
                         now() - interval '1 hour');

  set local role authenticated;
  -- Another account cannot use the owner's code, and it stays usable.
  perform ia_test.as_user(intruder);
  if public.accept_invitation('IAOWN-AAAAA-BBBBB-CCCCC') ->> 'reason' <> 'invalid_code' then
    raise exception 'a different email accepted the invitation';
  end if;
  -- An unconfirmed email cannot accept its own invitation.
  perform ia_test.as_user(unconfirmed);
  if public.accept_invitation('IAUNC-AAAAA-BBBBB-CCCCC') ->> 'reason' <> 'invalid_code' then
    raise exception 'an unconfirmed email accepted';
  end if;
  -- The invited account (made without student details) accepts.
  perform ia_test.as_user(owner);
  if public.accept_invitation('IAEXP-AAAAA-BBBBB-CCCCC') ->> 'reason' <> 'invalid_code' then
    raise exception 'an expired code was accepted';
  end if;
  j := public.accept_invitation('IAOWN-AAAAA-BBBBB-CCCCC');
  if j ->> 'outcome' <> 'joined' or j ->> 'role' <> 'center_owner' then raise exception 'owner: %', j; end if;
  -- The same account adds a second role (teacher) with the same identity.
  j := public.accept_invitation('IATEA-AAAAA-BBBBB-CCCCC');
  if j ->> 'outcome' <> 'joined' or j ->> 'role' <> 'teacher' then raise exception 'teacher: %', j; end if;
  -- An administrator invitation gives the staff level, never owner.
  j := public.accept_invitation('IAADM-AAAAA-BBBBB-CCCCC');
  if j ->> 'outcome' <> 'joined' then raise exception 'admin: %', j; end if;
  -- Used: refused.
  if public.accept_invitation('IAOWN-AAAAA-BBBBB-CCCCC') ->> 'reason' <> 'invalid_code' then
    raise exception 'a used code was accepted';
  end if;
  -- Administrator access still needs two-step verification.
  if public.admin_overview() ->> 'reason' <> 'mfa_required' then
    raise exception 'an administrator worked without two-step verification';
  end if;
  reset role;

  if (select string_agg(role || coalesce(':' || admin_level, ''), ',' order by role) from public.role_grants
       where account_id = owner and status = 'active') <> 'center_owner,teacher,thanawia_admin:staff'
     or exists (select 1 from public.role_grants where account_id = intruder)
     or exists (select 1 from public.student_profiles where id = owner)
     or (select account_id from public.teachers where id = 'ia-t') <> owner then
    raise exception 'roles after activation';
  end if;

  -- A revoked invitation is refused.
  perform ia_test.invite('center_owner', 'ia-c', null, 'ia-intruder@example.test', 'IAREV-AAAAA-BBBBB-CCCCC');
  update public.role_invitations set status = 'revoked', revoked_at = now()
   where code_hash = public.invitation_code_hash('IAREV-AAAAA-BBBBB-CCCCC');
  set local role authenticated;
  perform ia_test.as_user(intruder);
  if public.accept_invitation('IAREV-AAAAA-BBBBB-CCCCC') ->> 'reason' <> 'invalid_code' then
    raise exception 'a revoked code was accepted';
  end if;
  reset role;
  raise notice 'invitation activation tests passed';
end;
$$;

rollback;
