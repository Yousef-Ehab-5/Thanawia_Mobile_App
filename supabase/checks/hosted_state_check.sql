-- Read-only check of the hosted database against what the three account
-- migrations should have produced. It changes NOTHING (select statements only), so
-- it is safe to run on the live project any number of times, and it prints counts,
-- never names, emails or dates of birth.
--
-- How to use: paste into the Supabase SQL editor and run. Every row of the result
-- has a "result" column: ok or CHECK. Send me any row that says CHECK.
--
-- This script does not replace supabase/tests/accounts_test.sql and
-- supabase/tests/accounts_hardening_test.sql: those exercise behaviour (and roll
-- back); this one only inspects the state that is there.

with
reference_tables(t) as (
  values ('areas'), ('education_systems'), ('grades'), ('academic_tracks'), ('track_options')
),
all_tables(t) as (
  select t from reference_tables union all select 'student_profiles'
),
checks as (
  select 1 as n, 'the six account tables exist' as check_name, '6' as expected,
    (select count(*) from information_schema.tables
      where table_schema = 'public'
        and table_name in (select t from all_tables))::text as actual

  union all select 2, 'Row Level Security is on for all six', '6',
    (select count(*) from pg_class c
       join pg_namespace s on s.oid = c.relnamespace
      where s.nspname = 'public' and c.relname in (select t from all_tables)
        and c.relrowsecurity)::text

  union all select 3, 'student_profiles has exactly 2 policies (read own, update own)', '2',
    (select count(*) from pg_policies
      where schemaname = 'public' and tablename = 'student_profiles')::text

  union all select 4, 'each reference table has its public-read policy', '5',
    (select count(*) from pg_policies
      where schemaname = 'public' and policyname = 'reference lists are public'
        and tablename in (select t from reference_tables))::text

  union all select 5, 'authenticated can SELECT all five reference tables (000002)', '5',
    (select count(*) from reference_tables
      where has_table_privilege('authenticated', 'public.' || t, 'select'))::text

  union all select 6, 'anon can SELECT all five reference tables (000002)', '5',
    (select count(*) from reference_tables
      where has_table_privilege('anon', 'public.' || t, 'select'))::text

  union all select 7, 'nobody in the app can write a reference table', '0',
    (select count(*) from reference_tables r, unnest(array['anon', 'authenticated']) as role_name,
       unnest(array['insert', 'update', 'delete']) as privilege_name
      where has_table_privilege(role_name, 'public.' || r.t, privilege_name))::text

  union all select 8, 'authenticated can read student_profiles but not insert or delete', 'true,false,false',
    concat_ws(',',
      has_table_privilege('authenticated', 'public.student_profiles', 'select')::text,
      has_table_privilege('authenticated', 'public.student_profiles', 'insert')::text,
      has_table_privilege('authenticated', 'public.student_profiles', 'delete')::text)

  union all select 9, 'students may update only area, system, grade and branch', '4',
    (select count(*) from information_schema.columns
      where table_schema = 'public' and table_name = 'student_profiles'
        and has_column_privilege('authenticated', 'public.student_profiles', column_name, 'update'))::text

  union all select 10, 'the four updatable columns are the right ones', 'area_id,grade_id,system_id,track_id',
    (select string_agg(column_name, ',' order by column_name) from information_schema.columns
      where table_schema = 'public' and table_name = 'student_profiles'
        and has_column_privilege('authenticated', 'public.student_profiles', column_name, 'update'))

  union all select 11, 'anon has no access to student_profiles', 'false',
    has_table_privilege('anon', 'public.student_profiles', 'select, insert, update, delete')::text

  union all select 12, 'the sign-up trigger and the validation trigger exist', '2',
    ((select count(*) from pg_trigger where tgname = 'on_auth_user_created' and not tgisinternal)
   + (select count(*) from pg_trigger where tgname = 'student_profiles_validate' and not tgisinternal))::text

  union all select 13, 'handle_new_user is security definer with an empty search_path', 'true,true',
    (select concat_ws(',', p.prosecdef::text,
        coalesce('search_path=""' = any (p.proconfig), false)::text)
       from pg_proc p join pg_namespace s on s.oid = p.pronamespace
      where s.nspname = 'public' and p.proname = 'handle_new_user')

  union all select 14, 'handle_new_user is the hardened version (000003 clears the metadata)', 'true',
    (select (pg_get_functiondef(p.oid) ilike '%update auth.users%'
         and pg_get_functiondef(p.oid) like '%''date_of_birth''%')::text
       from pg_proc p join pg_namespace s on s.oid = p.pronamespace
      where s.nspname = 'public' and p.proname = 'handle_new_user')

  union all select 15, 'app roles cannot run the two trigger functions (000003)', '0',
    (select count(*) from unnest(array['anon', 'authenticated']) as role_name,
       unnest(array['public.handle_new_user()', 'public.validate_student_profile()']) as fn
      where has_function_privilege(role_name, fn, 'execute'))::text

  union all select 16, 'every account has a profile (accounts without one)', '0',
    (select count(*) from auth.users u
      where not exists (select 1 from public.student_profiles p where p.id = u.id))::text

  union all select 17, 'no account with a profile still holds private details in its metadata', '0',
    (select count(*) from auth.users u
      where u.raw_user_meta_data ?| array['first_name', 'second_name', 'last_name',
          'date_of_birth', 'area_id', 'system_id', 'grade_id', 'track_id']
        and exists (select 1 from public.student_profiles p where p.id = u.id))::text
)
select n, check_name, expected, actual,
       case when expected = actual then 'ok' else 'CHECK' end as result
from checks
union all
-- Information only (no pass or fail): counts, and whether the project keeps a
-- migration history table. Migrations run in the SQL editor are not recorded in it.
select 100, 'info: accounts / profiles', '',
  (select count(*) from auth.users)::text || ' / ' || (select count(*) from public.student_profiles)::text, 'info'
union all
select 101, 'info: migration history table (supabase_migrations.schema_migrations)', '',
  coalesce(to_regclass('supabase_migrations.schema_migrations')::text, 'not present'), 'info'
order by n;
