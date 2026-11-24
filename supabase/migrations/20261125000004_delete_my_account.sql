-- Account deletion (authentication completion phase, step S7).
--
-- A student can delete their own account from the app. The app asks for the
-- password again (which signs in afresh) and then calls this function.
--
-- WHAT IT DOES
--   Deletes the caller's row in auth.users. Everything that belongs to the
--   account goes with it, because the tables reference auth.users with
--   "on delete cascade": student_profiles, and Supabase's own identities,
--   sessions and refresh tokens. The refresh tokens stop working at once; an
--   access token already issued stays valid until it expires (about an hour) but
--   every row it could read is gone.
--
-- SAFETY
--   * It takes NO parameters: it can only delete the caller (auth.uid()), so
--     nobody can name another user.
--   * It refuses a session that is older than 5 minutes (read from auth.sessions
--     through the session_id claim), so a token that was lying around cannot
--     delete the account: the app signs in again just before calling it.
--   * SECURITY DEFINER with an empty search_path (every name is qualified);
--     EXECUTE is revoked from public and anon and granted to authenticated only.
--   * It never deletes anything for an anonymous caller.
--
-- RULE FOR FUTURE TABLES (decision A8): every table that holds a student's data
-- must reference auth.users (or student_profiles) with "on delete cascade", or be
-- on an approved exception list. supabase/tests/delete_account_test.sql fails if
-- a table in the public schema references auth.users without cascading.
--
-- Run once in the SQL editor. Undo: supabase/rollbacks/20261125000004_rollback.sql
-- (it only drops the function; a deleted account can never be restored).

begin;

create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller uuid := auth.uid();
  session_started timestamptz;
begin
  if caller is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;

  -- The session must be fresh: the app signs in again right before this call.
  select s.created_at
    into session_started
    from auth.sessions s
   where s.id = nullif(auth.jwt() ->> 'session_id', '')::uuid
     and s.user_id = caller;

  if session_started is null or session_started < now() - interval '5 minutes' then
    raise exception 'sign in again to delete the account' using errcode = '28000';
  end if;

  delete from auth.users where id = caller;
end;
$$;

revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;

commit;
