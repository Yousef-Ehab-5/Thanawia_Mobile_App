-- Tests for 20261125000004_delete_my_account.sql. Run in the Supabase SQL editor
-- (or the local stack) AFTER that migration. Everything is rolled back at the
-- end, so it leaves no test account behind. Look for the notice
-- "delete account tests passed". Not run yet: written without a database.
--
-- It inserts into auth.users and auth.sessions directly, so it proves the
-- database side only; the app's flow (sign in again, then call the function) is
-- checked by hand and by the Supabase integration tests.

begin;

do $$
declare
  alice uuid := gen_random_uuid();
  bob uuid := gen_random_uuid();
  alice_session uuid := gen_random_uuid();
  stale_session uuid := gen_random_uuid();
  n integer;
  born text := (current_date - interval '16 years')::date::text;
  refused boolean;
begin
  -- Privileges: authenticated may call it, anon and public may not.
  if not has_function_privilege('authenticated', 'public.delete_my_account()', 'execute') then
    raise exception 'authenticated cannot execute delete_my_account';
  end if;
  if has_function_privilege('anon', 'public.delete_my_account()', 'execute') then
    raise exception 'anon can execute delete_my_account';
  end if;

  -- Two students with profiles (the sign-up trigger creates the profiles).
  insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data)
  values
    (alice, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
     'alice@example.test',
     jsonb_build_object('first_name', 'Alice', 'second_name', 'Adel', 'last_name', 'Hassan',
       'date_of_birth', born, 'area_id', 'shoubra', 'system_id', 'thanaweya-amma',
       'grade_id', 'secondary-3', 'track_id', 'ta-science')),
    (bob, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
     'bob@example.test',
     jsonb_build_object('first_name', 'Bob', 'second_name', 'Adel', 'last_name', 'Hassan',
       'date_of_birth', born, 'area_id', 'shoubra', 'system_id', 'thanaweya-amma',
       'grade_id', 'secondary-3', 'track_id', 'ta-science'));

  -- Alice has a fresh session and an old one.
  insert into auth.sessions (id, user_id, created_at)
  values (alice_session, alice, now()), (stale_session, alice, now() - interval '10 minutes');

  -- An anonymous caller (no claims) is refused.
  perform set_config('request.jwt.claims', '', true);
  refused := false;
  begin
    perform public.delete_my_account();
  exception when others then
    refused := true;
  end;
  if not refused then raise exception 'an anonymous call was not refused'; end if;

  -- A stale session is refused, and the account is still there.
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', alice::text, 'role', 'authenticated',
      'session_id', stale_session::text)::text, true);
  refused := false;
  begin
    perform public.delete_my_account();
  exception when others then
    refused := true;
  end;
  if not refused then raise exception 'a stale session was not refused'; end if;
  select count(*) into n from auth.users where id = alice;
  if n <> 1 then raise exception 'the account was deleted by a stale session'; end if;

  -- A session id that belongs to someone else is refused too.
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', bob::text, 'role', 'authenticated',
      'session_id', alice_session::text)::text, true);
  refused := false;
  begin
    perform public.delete_my_account();
  exception when others then
    refused := true;
  end;
  if not refused then raise exception 'another user''s session was accepted'; end if;
  select count(*) into n from auth.users where id in (alice, bob);
  if n <> 2 then raise exception 'an account was deleted by a foreign session'; end if;

  -- A fresh session deletes the caller's account, and the profile with it.
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', alice::text, 'role', 'authenticated',
      'session_id', alice_session::text)::text, true);
  set local role authenticated;
  perform public.delete_my_account();
  reset role;

  select count(*) into n from auth.users where id = alice;
  if n <> 0 then raise exception 'the account was not deleted'; end if;
  select count(*) into n from public.student_profiles where id = alice;
  if n <> 0 then raise exception 'the profile was not deleted with the account'; end if;
  select count(*) into n from auth.sessions where user_id = alice;
  if n <> 0 then raise exception 'sessions were not deleted with the account'; end if;

  -- The other student is untouched.
  select count(*) into n from auth.users where id = bob;
  if n <> 1 then raise exception 'another account was deleted'; end if;
  select count(*) into n from public.student_profiles where id = bob;
  if n <> 1 then raise exception 'another profile was deleted'; end if;

  -- The rule for future tables (decision A8): every table in public that
  -- references the account must cascade when the account is deleted. The only
  -- exceptions are authorship and link columns that must SURVIVE the deletion
  -- (the teacher listing and who approved what stay; the reference is cleared):
  -- each is listed here by table.column and must be "on delete set null". Add an
  -- exception only with the owner's decision.
  select count(*) into n
    from pg_constraint c
    join pg_class t on t.oid = c.conrelid
    join pg_namespace s on s.oid = t.relnamespace
    join pg_attribute a on a.attrelid = c.conrelid and a.attnum = any (c.conkey)
   where c.contype = 'f'
     and s.nspname = 'public'
     and c.confrelid = 'auth.users'::regclass
     and not (
       c.confdeltype = 'c'
       or (c.confdeltype = 'n'
           and (t.relname || '.' || a.attname) in (
             'teachers.account_id',
             'teacher_center_affiliations.requested_by',
             'teacher_center_affiliations.decided_by',
             'role_grants.granted_by',
             'registrations.decided_by',
             'bookings.decided_by',
             'retry_requests.decided_by',
             'audit_log.actor',
             -- Tickets, attendance and cash receipts (migrations 31 and 32): the
             -- record stays when the staff member's account is deleted.
             'class_capacity.updated_by',
             'attendance_records.recorded_by',
             'attendance_events.actor_id',
             'ticket_scans.actor_id',
             'payment_records.recorded_by',
             'payment_records.voided_by',
             -- Teacher lifecycle, links and class reviews (migrations 44 to 46):
             -- the record stays when the reviewer's account is deleted.
             'teachers.archived_by',
             'teacher_links.reviewed_by',
             'class_details.reviewed_by',
             'class_proposals.proposed_by',
             'class_proposals.decided_by',
             'center_registration_authorizations.updated_by'))
     );
  if n <> 0 then
    raise exception 'a table references auth.users without on delete cascade';
  end if;

  raise notice 'delete account tests passed';
end;
$$;

rollback;
