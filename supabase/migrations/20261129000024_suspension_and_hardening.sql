-- Thanawia: one meaning of suspension, invitation attempt limit, privilege
-- hygiene (Phase 7E security review).
--
-- SUSPENSION, DEFINED ONCE
-- A suspended account (account_suspensions, lifted_at null) can do nothing
-- with Thanawia data until it is reactivated. Its data is kept and returned on
-- reactivation. Before this migration the roles were already ignored (every
-- role check excludes a suspended account: center, teacher and administrator
-- data, functions, storage, Realtime), sign-in and refresh were blocked
-- (Auth ban, refresh tokens revoked) and new bookings and registrations were
-- refused (migration 20). But an access token issued before the suspension
-- (valid up to one hour) could still read the account's OWN rows (profile,
-- registrations, bookings, signals, role grants, lecture changes of booked
-- periods), receive their Realtime changes, update the study profile and
-- change its own registrations or bookings (edit, cancel, corrections). Now:
-- * Every own-row policy also requires public.is_active_account(): direct API
--   reads and Realtime deliveries stop at once.
-- * Changes made by a suspended account to registrations, bookings,
--   correction requests and retry requests are refused by the database
--   (errcode 23514), whichever function makes them. Changes by others (the
--   center, an administrator, the system) still apply.
-- * my_lifecycle_history answers "not_found" to a suspended account.
-- * Deleting one's own account stays possible (privacy): delete_my_account
--   only deletes, which these checks do not refuse.
--
-- INVITATION CODES
-- Codes stay as they are (about 74 random bits from a v4 UUID, stored as a
-- SHA-256 hash, single use, 7 days, revocable, valid only for the invited
-- confirmed email, one answer for every failure). New: an account with 10
-- failed attempts in the last hour is refused ("too_many_attempts") before the
-- code is even looked at. accept_invitation keeps its name and answers; the
-- previous body is kept as accept_invitation_unlimited (not callable by
-- clients). accept_staff_invitation calls accept_invitation and so is limited
-- too.
--
-- PRIVILEGE HYGIENE
-- * class_catalog runs as the caller (SECURITY INVOKER): every table it reads
--   is public (using true), so it needs no elevated rights (advisor 0028).
-- * Trigger functions are not callable through the API (EXECUTE revoked from
--   anon and authenticated; triggers do not need it).
--
-- Non-destructive. Undo (development only): restore the policies' previous
-- expressions, drop the triggers and the wrapper, rename
-- accept_invitation_unlimited back.

begin;

-- ---------------------------------------------------------------------------
-- 1. Is the signed-in account active?
-- ---------------------------------------------------------------------------
create function public.is_active_account()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  -- About the caller only: no parameter, so nobody can probe another account.
  select auth.uid() is not null and not public.is_suspended(auth.uid())
$$;
revoke all on function public.is_active_account() from public, anon;
grant execute on function public.is_active_account() to authenticated;

-- ---------------------------------------------------------------------------
-- 2. Own-row policies
-- ---------------------------------------------------------------------------
alter policy "students read their bookings" on public.bookings
  using (student_id = (select auth.uid()) and (select public.is_active_account()));
alter policy "students read their registrations" on public.registrations
  using (student_id = (select auth.uid()) and (select public.is_active_account()));
alter policy "students read their retry requests" on public.retry_requests
  using (student_id = (select auth.uid()) and (select public.is_active_account()));
alter policy "students read their own signals" on public.student_events
  using (student_id = (select auth.uid()) and (select public.is_active_account()));
alter policy "students read their own profile" on public.student_profiles
  using (id = (select auth.uid()) and (select public.is_active_account()));
alter policy "students update their own profile" on public.student_profiles
  using (id = (select auth.uid()) and (select public.is_active_account()))
  with check (id = (select auth.uid()) and (select public.is_active_account()));
alter policy "people read their own role grants" on public.role_grants
  using (account_id = (select auth.uid()) and (select public.is_active_account()));
alter policy "booked students and center members read session changes" on public.session_changes
  using ((exists (select 1 from public.bookings b
                   where b.period_id = session_changes.period_id and b.student_id = auth.uid()
                     and b.status = any (array['pending', 'confirmed']))
          and (select public.is_active_account()))
         or public.is_center_member(public.offering_center((select p.offering_id
                                                               from public.booking_periods p
                                                              where p.id = session_changes.period_id))));

-- ---------------------------------------------------------------------------
-- 3. A suspended account changes nothing
-- ---------------------------------------------------------------------------
create function public.refuse_changes_by_suspended()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is not null and public.is_suspended(auth.uid()) then
    raise exception 'this account is suspended' using errcode = '23514';
  end if;
  return new;
end;
$$;
revoke all on function public.refuse_changes_by_suspended() from public, anon, authenticated;
create trigger registrations_refuse_changes_by_suspended before insert or update on public.registrations
  for each row execute function public.refuse_changes_by_suspended();
create trigger bookings_refuse_changes_by_suspended before insert or update on public.bookings
  for each row execute function public.refuse_changes_by_suspended();
create trigger correction_requests_refuse_changes_by_suspended before insert or update on public.correction_requests
  for each row execute function public.refuse_changes_by_suspended();
create trigger retry_requests_refuse_changes_by_suspended before insert or update on public.retry_requests
  for each row execute function public.refuse_changes_by_suspended();

-- The student's own history: nothing for a suspended account.
create or replace function public.my_lifecycle_history(p_entity text, p_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  v_status text;
  v_confirmed timestamptz;
begin
  if me is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;
  if not public.is_active_account() then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_found');
  end if;
  if p_entity = 'registration' then
    select r.status, r.confirmed_at into v_status, v_confirmed
      from public.registrations r where r.id = p_id and r.student_id = me;
  elsif p_entity = 'booking' then
    select b.status, b.confirmed_at into v_status, v_confirmed
      from public.bookings b where b.id = p_id and b.student_id = me;
  end if;
  if v_status is null then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_found');
  end if;
  return jsonb_build_object('outcome', 'history', 'entity', p_entity, 'id', p_id,
                            'status', v_status, 'confirmed_at', v_confirmed)
         || public.lifecycle_timeline(p_entity, p_id, 'student');
end;
$$;

-- ---------------------------------------------------------------------------
-- 4. Invitation codes: at most 10 failed attempts per account per hour
-- ---------------------------------------------------------------------------
create table public.invitation_attempts (
  id bigint generated always as identity primary key,
  account_id uuid not null references auth.users (id) on delete cascade,
  at timestamptz not null default now()
);
create index invitation_attempts_account_at on public.invitation_attempts (account_id, at);
alter table public.invitation_attempts enable row level security;
-- No policy and no privilege: only the function below reads and writes it.
revoke all on public.invitation_attempts from public, anon, authenticated;

alter function public.accept_invitation(text) rename to accept_invitation_unlimited;
revoke all on function public.accept_invitation_unlimited(text) from public, anon, authenticated;

create function public.accept_invitation(p_code text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_me uuid := auth.uid();
  v_answer jsonb;
begin
  if v_me is null then
    return jsonb_build_object('reason', 'not_signed_in');
  end if;
  -- One attempt at a time per account, so parallel guesses are counted too.
  perform pg_advisory_xact_lock(hashtext('invitation_attempts:' || v_me::text));
  delete from public.invitation_attempts a
   where a.account_id = v_me and a.at < now() - interval '1 day';
  if (select count(*) from public.invitation_attempts a
       where a.account_id = v_me and a.at > now() - interval '1 hour') >= 10 then
    return jsonb_build_object('reason', 'too_many_attempts');
  end if;
  v_answer := public.accept_invitation_unlimited(p_code);
  if v_answer ->> 'reason' = 'invalid_code' then
    insert into public.invitation_attempts (account_id) values (v_me);
  end if;
  return v_answer;
end;
$$;
revoke all on function public.accept_invitation(text) from public, anon;
grant execute on function public.accept_invitation(text) to authenticated;

-- ---------------------------------------------------------------------------
-- 5. Privilege hygiene
-- ---------------------------------------------------------------------------
alter function public.class_catalog() security invoker;
revoke execute on function public.touch_updated_at() from public, anon, authenticated;
revoke execute on function public.validate_contact_channel() from public, anon, authenticated;
revoke execute on function public.validate_offering() from public, anon, authenticated;
revoke execute on function public.validate_schedule_slot() from public, anon, authenticated;

commit;
