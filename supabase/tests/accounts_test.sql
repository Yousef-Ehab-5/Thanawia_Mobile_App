-- Database tests for the accounts migration (20261124000001_accounts.sql).
--
-- Run in the Supabase SQL editor AFTER the migration. Everything runs inside one
-- transaction that is rolled back at the end, so no data is left behind. Each
-- check raises an exception with a clear message if it fails; if the script
-- finishes with "tests passed", they all held.
--
-- NOTE: these have not been run yet (no database existed when they were
-- written). Run them as soon as the project is created and report any failure.

begin;

do $$
declare
  ok_id uuid := gen_random_uuid();
  bad_id uuid := gen_random_uuid();
  failed boolean;
  n integer;
begin
  -- 1. A valid sign-up creates a profile automatically.
  insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data)
  values (
    ok_id, '00000000-0000-0000-0000-000000000000', 'authenticated',
    'authenticated', 'ok@example.test',
    jsonb_build_object(
      'first_name', 'Mariam', 'second_name', 'Adel', 'last_name', 'Hassan',
      'date_of_birth', (current_date - interval '16 years')::date::text,
      'area_id', 'shoubra', 'system_id', 'thanaweya-amma',
      'grade_id', 'secondary-3', 'track_id', 'ta-science'));
  select count(*) into n from public.student_profiles where id = ok_id;
  if n <> 1 then raise exception 'valid sign-up did not create a profile'; end if;

  -- 2. Secondary 1 needs no track and rejects one.
  failed := false;
  begin
    insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data)
    values (
      bad_id, '00000000-0000-0000-0000-000000000000', 'authenticated',
      'authenticated', 'bad1@example.test',
      jsonb_build_object(
        'first_name', 'Omar', 'second_name', 'Nabil', 'last_name', 'Samy',
        'date_of_birth', (current_date - interval '15 years')::date::text,
        'area_id', 'shoubra', 'system_id', 'thanaweya-amma',
        'grade_id', 'secondary-1', 'track_id', 'ta-science'));
  exception when others then failed := true;
  end;
  if not failed then raise exception 'a track in Secondary 1 was accepted'; end if;

  -- 3. Secondary 2 of Thanaweya Amma requires a track.
  failed := false;
  begin
    insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data)
    values (
      gen_random_uuid(), '00000000-0000-0000-0000-000000000000', 'authenticated',
      'authenticated', 'bad2@example.test',
      jsonb_build_object(
        'first_name', 'Omar', 'second_name', 'Nabil', 'last_name', 'Samy',
        'date_of_birth', (current_date - interval '16 years')::date::text,
        'area_id', 'shoubra', 'system_id', 'thanaweya-amma',
        'grade_id', 'secondary-2'));
  exception when others then failed := true;
  end;
  if not failed then raise exception 'Secondary 2 without a track was accepted'; end if;

  -- 4. A track of the other system is rejected.
  failed := false;
  begin
    insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data)
    values (
      gen_random_uuid(), '00000000-0000-0000-0000-000000000000', 'authenticated',
      'authenticated', 'bad3@example.test',
      jsonb_build_object(
        'first_name', 'Omar', 'second_name', 'Nabil', 'last_name', 'Samy',
        'date_of_birth', (current_date - interval '16 years')::date::text,
        'area_id', 'shoubra', 'system_id', 'thanaweya-amma',
        'grade_id', 'secondary-2', 'track_id', 'eb-business'));
  exception when others then failed := true;
  end;
  if not failed then raise exception 'a Baccalaureate track for Thanaweya Amma was accepted'; end if;

  -- 5. Someone far too young or too old is rejected.
  failed := false;
  begin
    insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data)
    values (
      gen_random_uuid(), '00000000-0000-0000-0000-000000000000', 'authenticated',
      'authenticated', 'bad4@example.test',
      jsonb_build_object(
        'first_name', 'Omar', 'second_name', 'Nabil', 'last_name', 'Samy',
        'date_of_birth', (current_date - interval '5 years')::date::text,
        'area_id', 'shoubra', 'system_id', 'thanaweya-amma',
        'grade_id', 'secondary-1'));
  exception when others then failed := true;
  end;
  if not failed then raise exception 'a 5-year-old was accepted'; end if;

  -- 6. An unknown area is rejected.
  failed := false;
  begin
    insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data)
    values (
      gen_random_uuid(), '00000000-0000-0000-0000-000000000000', 'authenticated',
      'authenticated', 'bad5@example.test',
      jsonb_build_object(
        'first_name', 'Omar', 'second_name', 'Nabil', 'last_name', 'Samy',
        'date_of_birth', (current_date - interval '16 years')::date::text,
        'area_id', 'atlantis', 'system_id', 'thanaweya-amma',
        'grade_id', 'secondary-1'));
  exception when others then failed := true;
  end;
  if not failed then raise exception 'an unknown area was accepted'; end if;

  -- 7. Row Level Security: a student sees only their own profile, and cannot
  --    change their name.
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', ok_id::text, 'role', 'authenticated')::text, true);
  set local role authenticated;

  select count(*) into n from public.student_profiles;
  if n <> 1 then raise exception 'a student can see % profiles, expected 1', n; end if;

  update public.student_profiles set area_id = 'ain-shams' where id = ok_id;
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'a student could not update their own area'; end if;

  failed := false;
  begin
    update public.student_profiles set first_name = 'Hacker' where id = ok_id;
  exception when insufficient_privilege then failed := true;
  end;
  if not failed then raise exception 'a student could change their name'; end if;

  failed := false;
  begin
    delete from public.student_profiles where id = ok_id;
    get diagnostics n = row_count;
    if n = 0 then failed := true; end if;
  exception when insufficient_privilege then failed := true;
  end;
  if not failed then raise exception 'a student could delete their profile'; end if;

  reset role;
  raise notice 'tests passed';
end;
$$;

rollback;
