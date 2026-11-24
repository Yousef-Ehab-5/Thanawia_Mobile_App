-- Undoes supabase/migrations/20261125000004_delete_my_account.sql.
-- It only removes the function. Accounts that were already deleted stay deleted
-- (that is what the function is for, and it cannot be reversed). The app's
-- "Delete account" button then shows an error until the function exists again.
-- Lives outside migrations/ on purpose, so a migration tool never runs it.

begin;

drop function if exists public.delete_my_account();

commit;
