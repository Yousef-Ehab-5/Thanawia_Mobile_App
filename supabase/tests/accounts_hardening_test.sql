-- Tests for 20261124000003_account_hardening.sql. Run in the Supabase SQL editor
-- AFTER that migration. Everything is rolled back at the end, so it leaves no
-- test account behind. Look for the notice "hardening tests passed". Not run yet.
-- It inserts into auth.users directly, so it proves the database side only; the
-- real sign-up through the app is checked by hand (supabase/README.md).

begin;

do $$
declare
  uid uuid := gen_random_uuid();
  meta jsonb;
  n integer;
begin
  -- The reference tables can be read by students (the first corrective
  -- migration).
  if not has_table_privilege('authenticated', 'public.track_options', 'select')
     or not has_table_privilege('authenticated', 'public.areas', 'select')
     or not has_table_privilege('anon', 'public.grades', 'select') then
    raise exception 'reference tables are not readable';
  end if;
  if has_table_privilege('authenticated', 'public.areas', 'insert')
     or has_table_privilege('authenticated', 'public.track_options', 'update') then
    raise exception 'reference tables are writable from the app';
  end if;

  -- The trigger functions cannot be run by app roles.
  if has_function_privilege('authenticated', 'public.handle_new_user()', 'execute')
     or has_function_privilege('anon', 'public.handle_new_user()', 'execute')
     or has_function_privilege('authenticated', 'public.validate_student_profile()', 'execute')
     or has_function_privilege('anon', 'public.validate_student_profile()', 'execute') then
    raise exception 'a trigger function is executable by an app role';
  end if;

  -- A sign-up still creates the profile ...
  insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data)
  values (
    uid, '00000000-0000-0000-0000-000000000000', 'authenticated',
    'authenticated', 'hardening@example.test',
    jsonb_build_object(
      'first_name', 'Mariam', 'second_name', 'Adel', 'last_name', 'Hassan',
      'date_of_birth', (current_date - interval '16 years')::date::text,
      'area_id', 'shoubra', 'system_id', 'thanaweya-amma',
      'grade_id', 'secondary-3', 'track_id', 'ta-science',
      'theme', 'keep-me'));
  select count(*) into n from public.student_profiles where id = uid;
  if n <> 1 then raise exception 'sign-up did not create a profile'; end if;

  -- ... and no private detail is left in the account's metadata (other keys are
  -- untouched).
  select raw_user_meta_data into meta from auth.users where id = uid;
  if meta ? 'first_name' or meta ? 'second_name' or meta ? 'last_name'
     or meta ? 'date_of_birth' or meta ? 'area_id' or meta ? 'system_id'
     or meta ? 'grade_id' or meta ? 'track_id' then
    raise exception 'private details are still in the user metadata: %', meta;
  end if;
  if meta ->> 'theme' is distinct from 'keep-me' then
    raise exception 'unrelated metadata was removed: %', meta;
  end if;

  -- Existing accounts: put the details back into the metadata, as an account
  -- created before the migration would have them, and run the migration's
  -- backfill statement (1b, repeated here word for word).
  update auth.users
  set raw_user_meta_data = raw_user_meta_data
    || jsonb_build_object('first_name', 'Mariam', 'date_of_birth', '2010-01-01')
  where id = uid;
  update auth.users u
  set raw_user_meta_data = u.raw_user_meta_data
    - 'first_name' - 'second_name' - 'last_name' - 'date_of_birth'
    - 'area_id' - 'system_id' - 'grade_id' - 'track_id'
  where u.raw_user_meta_data ?| array[
      'first_name', 'second_name', 'last_name', 'date_of_birth',
      'area_id', 'system_id', 'grade_id', 'track_id']
    and exists (select 1 from public.student_profiles p where p.id = u.id);
  select raw_user_meta_data into meta from auth.users where id = uid;
  if meta ? 'first_name' or meta ? 'date_of_birth' then
    raise exception 'the backfill left private details in the metadata: %', meta;
  end if;
  if meta ->> 'theme' is distinct from 'keep-me' then
    raise exception 'the backfill removed unrelated metadata: %', meta;
  end if;

  -- The backfill never strips an account that has no profile row (nothing would
  -- hold the details then).
  delete from public.student_profiles where id = uid;
  update auth.users
  set raw_user_meta_data = raw_user_meta_data
    || jsonb_build_object('first_name', 'Mariam')
  where id = uid;
  update auth.users u
  set raw_user_meta_data = u.raw_user_meta_data
    - 'first_name' - 'second_name' - 'last_name' - 'date_of_birth'
    - 'area_id' - 'system_id' - 'grade_id' - 'track_id'
  where u.raw_user_meta_data ?| array[
      'first_name', 'second_name', 'last_name', 'date_of_birth',
      'area_id', 'system_id', 'grade_id', 'track_id']
    and exists (select 1 from public.student_profiles p where p.id = u.id);
  select raw_user_meta_data into meta from auth.users where id = uid;
  if not (meta ? 'first_name') then
    raise exception 'the backfill stripped an account without a profile';
  end if;

  -- Restore the profile for the next check (the metadata still holds the
  -- details of the first sign-up only in part, so insert a valid row directly).
  insert into public.student_profiles (
    id, first_name, second_name, last_name, date_of_birth,
    area_id, system_id, grade_id, track_id
  ) values (
    uid, 'Mariam', 'Adel', 'Hassan', (current_date - interval '16 years')::date,
    'shoubra', 'thanaweya-amma', 'secondary-3', 'ta-science');

  -- A student can still change their study details (the trigger runs without
  -- EXECUTE privilege on its function).
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', uid::text, 'role', 'authenticated')::text, true);
  set local role authenticated;
  update public.student_profiles set area_id = 'ain-shams' where id = uid;
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'a student could not update their area'; end if;
  reset role;

  raise notice 'hardening tests passed';
end;
$$;

rollback;
