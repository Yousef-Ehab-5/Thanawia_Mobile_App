-- Annual registration follows the same gate as booking.
--
-- Found on 7 Dec 2026 during the hosted real-catalog verification: the four
-- conditions of migration 29 (center verified, not suspended, written agreement
-- in effect, platform switch real_bookings_enabled) were applied to bookings
-- only. A real center with an enabled registration policy was still offered to
-- students, and submit_registration would have stored their details while real
-- bookings were closed. The approved rule is that real registration AND booking
-- stay closed until all of this is in place.
--
-- Demo centers are unchanged (booking_block_reasons is empty for them). No row
-- is changed or deleted: the center keeps its policy, which takes effect when
-- the gate opens.

create function public.registration_open_for(p_center_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(cardinality(public.booking_block_reasons(p_center_id)) = 0, false)
$$;
revoke all on function public.registration_open_for(text) from public, anon, authenticated;

-- Who is shown a center's registration policy: everyone once registration is
-- open; before that, the center's own members (to prepare it) and a student who
-- already has a registration there.
create function public.registration_policy_visible(p_center_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.registration_open_for(p_center_id)
      or public.is_center_member(p_center_id)
      or exists (select 1 from public.registrations r
                  where r.center_id = p_center_id and r.student_id = auth.uid())
$$;
revoke all on function public.registration_policy_visible(text) from public;
grant execute on function public.registration_policy_visible(text) to anon, authenticated;

create policy "unopened real centers offer no registration" on public.registration_policies
  as restrictive for select to anon, authenticated
  using (public.registration_policy_visible(center_id));

-- The write itself is refused too, whatever the client shows.
create function public.refuse_unopened_real_registration()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.registration_open_for(new.center_id) then
    raise exception 'registration at this center is not open' using errcode = '23514';
  end if;
  return new;
end;
$$;
revoke all on function public.refuse_unopened_real_registration() from public, anon, authenticated;
create trigger registrations_refuse_unopened_real before insert on public.registrations
  for each row execute function public.refuse_unopened_real_registration();
