-- Undoes supabase/migrations/20261124000003_account_hardening.sql.
-- Use it only if sign-up or profile updates break after that migration, and tell
-- the developer the error message first. It lives outside migrations/ on purpose,
-- so a migration tool never runs it by itself. One transaction.
--
-- What it restores:
--   * handle_new_user goes back to the version of 20261124000001_accounts.sql
--     (it creates the profile and no longer clears the metadata copy).
--   * EXECUTE on the two trigger functions goes back to the Postgres default.
-- What it cannot restore, and does not need to: the private details that the
-- hardening migration removed from auth.users metadata. They are still in
-- public.student_profiles (the real copy), so no data is lost, and the app never
-- reads the metadata.

begin;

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
  return new;
end;
$$;

grant execute on function public.handle_new_user() to public, anon, authenticated;
grant execute on function public.validate_student_profile() to public, anon, authenticated;

commit;
