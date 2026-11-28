-- Thanawia: a suspended account sends no new requests (Phase 6F finding).
--
-- Suspending an account (migration 17) bans it in Auth, revokes its refresh
-- tokens and removes its roles from every check at once. An access token
-- already issued stays valid until it expires (Supabase Auth: up to one
-- hour), so the account could still read its own rows and, before this
-- migration, send a booking request or a registration in that window. New
-- bookings and registrations of a suspended account are now refused by the
-- database (errcode 23514), whatever function inserts them.

begin;

create function public.refuse_requests_of_suspended()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if public.is_suspended(new.student_id) then
    raise exception 'this account is suspended' using errcode = '23514';
  end if;
  return new;
end;
$$;
revoke all on function public.refuse_requests_of_suspended() from public, anon, authenticated;

create trigger bookings_refuse_suspended_student before insert on public.bookings
  for each row execute function public.refuse_requests_of_suspended();
create trigger registrations_refuse_suspended_student before insert on public.registrations
  for each row execute function public.refuse_requests_of_suspended();

commit;
