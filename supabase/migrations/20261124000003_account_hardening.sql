-- Hardening for the accounts migration (found in the security review, 24 Nov 2026).
-- NOT YET APPLIED: run it in the SQL editor, then run
-- supabase/tests/accounts_hardening_test.sql and supabase/tests/accounts_test.sql.
-- Everything below is ONE transaction: if any statement fails, nothing changes.
-- To undo it, run supabase/rollbacks/20261124000003_rollback.sql.
--
-- 1. PRIVATE DETAILS WERE COPIED INTO THE ACCOUNT'S USER METADATA.
--    The app sends the names, date of birth and study choices with the sign-up so
--    the database can create the profile. Supabase also keeps whatever is sent in
--    auth.users.raw_user_meta_data, and that metadata is copied into every access
--    token (JWT) the student's phone sends with every request, and the student
--    can edit it. The profile table is the one real place for these details, so
--    once the profile exists the copy is removed from the metadata.
--    (a) New accounts: handle_new_user removes the copy right after it creates the
--        profile.
--    (b) Existing accounts: one statement below removes it from accounts created
--        before this file, but only where the profile row exists, so nothing is
--        lost. The app never reads this metadata.
--
-- 2. THE TRIGGER FUNCTIONS WERE CALLABLE BY ANYONE.
--    Postgres lets everybody run a new function by default. These two are trigger
--    functions (they cannot be called directly), but the privilege is revoked
--    anyway: handle_new_user is SECURITY DEFINER (runs with its owner's powers),
--    and Supabase's security advisor flags any such function in the public schema.
--    A trigger does not need its function's EXECUTE privilege when it fires (only
--    when the trigger is created), so sign-up and profile updates keep working;
--    the tests check both.
--
-- Known limit: the access token issued by the sign-up request itself is built
-- before this trigger runs, so that one token (and the sign-up response) still
-- carries the details until it is refreshed, within about an hour. Every later
-- token is clean. Removing the details from the sign-up request would need a
-- server function instead of a trigger (a later step).

begin;

-- 1a. Replace the function: same profile creation, then clear the metadata copy.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.student_profiles (
    id, first_name, second_name, last_name, date_of_birth,
    area_id, system_id, grade_id, track_id
  ) values (
    new.id,
    new.raw_user_meta_data ->> 'first_name',
    new.raw_user_meta_data ->> 'second_name',
    new.raw_user_meta_data ->> 'last_name',
    (new.raw_user_meta_data ->> 'date_of_birth')::date,
    new.raw_user_meta_data ->> 'area_id',
    new.raw_user_meta_data ->> 'system_id',
    new.raw_user_meta_data ->> 'grade_id',
    nullif(new.raw_user_meta_data ->> 'track_id', '')
  );

  update auth.users
  set raw_user_meta_data = coalesce(raw_user_meta_data, '{}'::jsonb)
    - 'first_name' - 'second_name' - 'last_name' - 'date_of_birth'
    - 'area_id' - 'system_id' - 'grade_id' - 'track_id'
  where id = new.id;

  return new;
end;
$$;

-- 1b. Accounts created before this file: remove the same eight keys, only where
-- the profile row exists and only where a key is present. Safe to repeat.
update auth.users u
set raw_user_meta_data = u.raw_user_meta_data
  - 'first_name' - 'second_name' - 'last_name' - 'date_of_birth'
  - 'area_id' - 'system_id' - 'grade_id' - 'track_id'
where u.raw_user_meta_data ?| array[
    'first_name', 'second_name', 'last_name', 'date_of_birth',
    'area_id', 'system_id', 'grade_id', 'track_id']
  and exists (select 1 from public.student_profiles p where p.id = u.id);

-- 2. Nobody calls the trigger functions; only the triggers run them.
revoke all on function public.handle_new_user() from public, anon, authenticated;
revoke all on function public.validate_student_profile() from public, anon, authenticated;

commit;
