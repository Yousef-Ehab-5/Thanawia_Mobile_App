-- Migration 50: protection of what students have already booked.
--
-- Approved by the owner (9 Dec 2026), subject to the SQL and security review.
-- Needs migrations 1 to 49.
--
-- "Committed" means what it means in migration 49: a confirmed booking, or a
-- pending request whose seat hold has not expired, in a period that has not
-- ended. While a class has such a booking, ordinary editing cannot change the
-- terms the student agreed to. Nothing is rescheduled, cancelled or deleted:
-- the edit is refused with a reason. A single lecture can still be moved or
-- cancelled (center_reschedule_session: a reason, a record, a signal to the
-- booked students), except the only lecture left in a period.
--
-- It also keeps bookings whole when a class is hidden or under review, and
-- keeps unreviewed content away from students. Thanawia does not keep versions
-- of approved content, so (temporarily) the content is locked instead: an
-- independent class that has ever been requested keeps its reviewed facts, and
-- a suspended center cannot change its listing.
--
-- Each guarded function takes the row locks that request_booking takes before it
-- looks, so a request and an edit made at the same moment are decided one after
-- the other. The earlier function is kept under a new name, closed to clients,
-- and called when the change is allowed or the caller is not entitled to it.

begin;

-- ------------------------------------------------------------------ helpers

create function public.lock_class_for_edit(p_offering_id text)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  perform 1 from public.offerings o where o.id = p_offering_id for update;
  perform 1 from public.booking_periods p where p.offering_id = p_offering_id order by p.id for update;
end;
$$;

create function public.class_has_commitments(p_offering_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select (public.class_commitments(p_offering_id) ->> 'bookings')::int > 0
$$;

-- Migration 49's rule, with the terms it did not look at: the teacher, the
-- meeting address, the online platform and the payment instructions.
create or replace function public.class_change_problem(p_offering_id text, p_new jsonb)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  c jsonb := public.class_commitments(p_offering_id);
  s jsonb := public.class_snapshot(p_offering_id);
  v_private public.class_private%rowtype;
  v_teacher text;
  k text;
  v_date date;
  v_capacity integer;
begin
  if s is null or (c ->> 'bookings')::int = 0 then return null; end if;
  select o.teacher_id into v_teacher from public.offerings o where o.id = p_offering_id;
  select * into v_private from public.class_private x where x.offering_id = p_offering_id;
  if p_new ? 'teacher_id' and p_new ->> 'teacher_id' is distinct from v_teacher then
    return 'teacher_committed';
  end if;
  if p_new ? 'branch_id' and p_new ->> 'branch_id' is distinct from s ->> 'branch_id' then
    return 'branch_committed';
  end if;
  foreach k in array array['subject_id', 'system_id', 'academic_year_id', 'track_scope'] loop
    -- A class that was never classified may be classified.
    if p_new ? k and s ->> k is not null and p_new ->> k is distinct from s ->> k then
      return 'classification_committed';
    end if;
  end loop;
  if p_new ? 'track_ids' and s ->> 'track_scope' = 'listed'
     and not public.sorted_text_array(p_new -> 'track_ids') @> (s -> 'track_ids') then
    return 'classification_committed';
  end if;
  -- Adding a grade is harmless; removing one is not.
  if p_new ? 'grade_ids' and not public.sorted_text_array(p_new -> 'grade_ids') @> (s -> 'grade_ids') then
    return 'classification_committed';
  end if;
  foreach k in array array['hosting', 'delivery_mode'] loop
    if p_new ? k and p_new ->> k is distinct from s ->> k then return 'delivery_committed'; end if;
  end loop;
  if p_new ? 'online_platform' and s ->> 'online_platform' is not null
     and nullif(btrim(coalesce(p_new ->> 'online_platform', '')), '') is distinct from s ->> 'online_platform' then
    return 'delivery_committed';
  end if;
  if p_new ? 'area_id' and s ->> 'area_id' is not null and p_new ->> 'area_id' is distinct from s ->> 'area_id' then
    return 'location_committed';
  end if;
  if p_new ? 'venue_address' and v_private.venue_address is not null
     and nullif(btrim(coalesce(p_new ->> 'venue_address', '')), '') is distinct from v_private.venue_address then
    return 'location_committed';
  end if;
  if p_new ? 'payment_instructions' and v_private.payment_instructions is not null
     and nullif(btrim(coalesce(p_new ->> 'payment_instructions', '')), '')
         is distinct from v_private.payment_instructions then
    return 'payment_terms_committed';
  end if;
  if p_new ? 'slots' and jsonb_typeof(p_new -> 'slots') = 'array' and jsonb_array_length(p_new -> 'slots') > 0
     and public.normalized_slots(p_new -> 'slots') is distinct from public.normalized_slots(s -> 'slots') then
    return 'times_committed';
  end if;
  begin
    v_capacity := (p_new ->> 'capacity')::integer;
    if v_capacity is not null and v_capacity < (c ->> 'most_in_period')::int then
      return 'capacity_below_used';
    end if;
    v_date := (p_new ->> 'ends_on')::date;
    if v_date is not null and v_date < (c ->> 'last_date')::date then return 'dates_committed'; end if;
    v_date := (p_new ->> 'starts_on')::date;
    if v_date is not null and v_date > (c ->> 'first_date')::date then return 'dates_committed'; end if;
  exception when others then
    return 'invalid_form';
  end;
  return null;
end;
$$;

-- While Thanawia has a center suspended, its listing stays as it was: booked
-- students keep reading it, and nothing unreviewed may appear there.
create function public.center_listing_frozen(p_center_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.centers c where c.id = p_center_id and c.suspended_at is not null)
$$;

-- ------------------------------------------------- center: the class itself

alter function public.center_save_offering(text, text, text, text, text, text, integer, text, text[], boolean)
  rename to center_save_offering_unguarded;

create function public.center_save_offering(
  p_center_id text,
  p_offering_id text,
  p_teacher_id text,
  p_branch_id text,
  p_subject_id text,
  p_group_label text,
  p_price_piasters integer,
  p_price_unit text,
  p_grade_ids text[],
  p_center_handles_inquiries boolean default false
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_problem text;
begin
  if auth.uid() is not null and public.is_center_member(p_center_id) and public.center_listing_frozen(p_center_id) then
    return jsonb_build_object('reason', 'center_suspended');
  end if;
  if p_offering_id is not null and auth.uid() is not null and public.is_center_member(p_center_id)
     and public.offering_center(p_offering_id) = p_center_id then
    perform public.lock_class_for_edit(p_offering_id);
    -- The class's list price is not a term of a booking: a booking is priced by
    -- its period (center_save_period protects that).
    v_problem := public.class_change_problem(p_offering_id, jsonb_build_object(
      'teacher_id', p_teacher_id, 'branch_id', p_branch_id, 'subject_id', p_subject_id,
      'grade_ids', to_jsonb(coalesce(p_grade_ids, '{}'::text[]))));
    if v_problem is not null then return jsonb_build_object('reason', v_problem); end if;
  end if;
  return public.center_save_offering_unguarded(p_center_id, p_offering_id, p_teacher_id, p_branch_id,
    p_subject_id, p_group_label, p_price_piasters, p_price_unit, p_grade_ids, p_center_handles_inquiries);
end;
$$;

alter function public.center_save_class(text, text, text, text, text, text, integer, text, text[], text, text, text[], text, boolean)
  rename to center_save_class_unguarded;

create function public.center_save_class(
  p_center_id text,
  p_offering_id text,
  p_teacher_id text,
  p_branch_id text,
  p_subject_id text,
  p_group_label text,
  p_price_piasters integer,
  p_price_unit text,
  p_grade_ids text[],
  p_system_id text,
  p_track_scope text,
  p_track_ids text[],
  p_academic_year_id text,
  p_center_handles_inquiries boolean default false
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_problem text;
begin
  if auth.uid() is not null and public.is_center_member(p_center_id) and public.center_listing_frozen(p_center_id) then
    return jsonb_build_object('reason', 'center_suspended');
  end if;
  if p_offering_id is not null and auth.uid() is not null and public.is_center_member(p_center_id)
     and public.offering_center(p_offering_id) = p_center_id then
    perform public.lock_class_for_edit(p_offering_id);
    v_problem := public.class_change_problem(p_offering_id, jsonb_build_object(
      'teacher_id', p_teacher_id, 'branch_id', p_branch_id, 'subject_id', p_subject_id,
      'grade_ids', to_jsonb(coalesce(p_grade_ids, '{}'::text[])), 'system_id', p_system_id,
      'academic_year_id', p_academic_year_id, 'track_scope', p_track_scope,
      'track_ids', to_jsonb(coalesce(p_track_ids, '{}'::text[]))));
    if v_problem is not null then return jsonb_build_object('reason', v_problem); end if;
  end if;
  return public.center_save_class_unguarded(p_center_id, p_offering_id, p_teacher_id, p_branch_id,
    p_subject_id, p_group_label, p_price_piasters, p_price_unit, p_grade_ids, p_system_id, p_track_scope,
    p_track_ids, p_academic_year_id, p_center_handles_inquiries);
end;
$$;

alter function public.center_set_slots(text, jsonb) rename to center_set_slots_unguarded;

create function public.center_set_slots(p_offering_id text, p_slots jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_center text := public.offering_center(p_offering_id);
begin
  if auth.uid() is not null and public.is_center_member(public.offering_center(p_offering_id))
     and public.center_listing_frozen(public.offering_center(p_offering_id)) then
    return jsonb_build_object('reason', 'center_suspended');
  end if;
  if auth.uid() is not null and v_center is not null and public.is_center_member(v_center) then
    perform public.lock_class_for_edit(p_offering_id);
    -- Emptying the weekly times is a change too.
    if public.class_has_commitments(p_offering_id) and jsonb_typeof(p_slots) = 'array'
       and public.normalized_slots(p_slots)
           is distinct from public.normalized_slots(public.class_snapshot(p_offering_id) -> 'slots') then
      return jsonb_build_object('reason', 'times_committed');
    end if;
  end if;
  return public.center_set_slots_unguarded(p_offering_id, p_slots);
end;
$$;

alter function public.center_set_class_details(text, jsonb) rename to center_set_class_details_unguarded;

create function public.center_set_class_details(p_offering_id text, p_data jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_center text := public.offering_center(p_offering_id);
  v_delivery text := coalesce(p_data ->> 'delivery_mode', 'in_person');
  v_problem text;
begin
  if auth.uid() is not null and public.is_center_member(public.offering_center(p_offering_id))
     and public.center_listing_frozen(public.offering_center(p_offering_id)) then
    return jsonb_build_object('reason', 'center_suspended');
  end if;
  if auth.uid() is not null and v_center is not null and public.is_center_member(v_center) then
    perform public.lock_class_for_edit(p_offering_id);
    -- The values as they would be saved (a missing key empties the column).
    v_problem := public.class_change_problem(p_offering_id, jsonb_build_object(
      'delivery_mode', v_delivery,
      'online_platform', case when v_delivery <> 'in_person' then p_data ->> 'online_platform' end,
      'starts_on', p_data ->> 'starts_on', 'ends_on', p_data ->> 'ends_on',
      'capacity', p_data ->> 'capacity'));
    if v_problem is not null then return jsonb_build_object('reason', v_problem); end if;
  end if;
  return public.center_set_class_details_unguarded(p_offering_id, p_data);
end;
$$;

-- ------------------------------------------------- center: a booking period

alter function public.center_save_period(text, text, text, text, date, date, date, integer, integer, boolean)
  rename to center_save_period_unguarded;

create function public.center_save_period(
  p_offering_id text,
  p_period_id text,
  p_kind text,
  p_label text,
  p_starts_on date,
  p_ends_on date,
  p_opens_on date,
  p_price_piasters integer,
  p_quota integer,
  p_bookings_open boolean default true
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_center text := public.offering_center(p_offering_id);
  e public.booking_periods%rowtype;
begin
  if auth.uid() is not null and public.is_center_member(public.offering_center(p_offering_id))
     and public.center_listing_frozen(public.offering_center(p_offering_id)) then
    return jsonb_build_object('reason', 'center_suspended');
  end if;
  if p_period_id is not null and auth.uid() is not null and v_center is not null
     and public.is_center_member(v_center) then
    -- The lock request_booking takes.
    select * into e from public.booking_periods p
     where p.id = p_period_id and p.offering_id = p_offering_id for update;
    if e.id is not null and public.period_price_committed(e.id) then
      if p_price_piasters is distinct from e.price_piasters then
        return jsonb_build_object('reason', 'price_committed');
      end if;
      -- What was sold (a month, a course) stays what it was.
      if p_kind is distinct from e.kind then
        return jsonb_build_object('reason', 'terms_committed');
      end if;
    end if;
  end if;
  return public.center_save_period_unguarded(p_offering_id, p_period_id, p_kind, p_label, p_starts_on,
    p_ends_on, p_opens_on, p_price_piasters, p_quota, p_bookings_open);
end;
$$;

-- Asking for an annual registration after a student has requested a seat without
-- one would stop that request from being confirmed.
alter function public.center_set_booking_settings(text, boolean, boolean)
  rename to center_set_booking_settings_unguarded;

create function public.center_set_booking_settings(p_offering_id text, p_enabled boolean, p_requires_registration boolean)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_center text := public.offering_center(p_offering_id);
begin
  if auth.uid() is not null and v_center is not null and public.is_center_member(v_center) then
    perform public.lock_class_for_edit(p_offering_id);
    if coalesce(p_requires_registration, true)
       and exists (select 1 from public.group_booking_settings s
                    where s.offering_id = p_offering_id and not s.requires_registration)
       and exists (select 1 from public.bookings b join public.booking_periods p on p.id = b.period_id
                    where p.offering_id = p_offering_id and b.status = 'pending'
                      and public.booking_holds_seat(b, public.app_now())) then
      return jsonb_build_object('reason', 'terms_committed');
    end if;
  end if;
  return public.center_set_booking_settings_unguarded(p_offering_id, p_enabled, p_requires_registration);
end;
$$;

-- --------------------------------------------------------- center: the place

alter function public.center_save_branch(text, text, text, text, text, text, text)
  rename to center_save_branch_unguarded;

create function public.center_save_branch(
  p_center_id text,
  p_branch_id text,
  p_name text,
  p_area_id text,
  p_address text,
  p_opening_information text,
  p_status text default 'published'
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  b public.branches%rowtype;
  v_class text;
  v_committed boolean := false;
begin
  if auth.uid() is not null and public.is_center_owner(p_center_id) and public.center_listing_frozen(p_center_id) then
    return jsonb_build_object('reason', 'center_suspended');
  end if;
  if p_branch_id is not null and auth.uid() is not null and public.is_center_owner(p_center_id) then
    select * into b from public.branches x where x.id = p_branch_id and x.center_id = p_center_id;
    if b.id is not null then
      for v_class in select o.id from public.offerings o where o.branch_id = p_branch_id order by o.id loop
        perform public.lock_class_for_edit(v_class);
        v_committed := v_committed or public.class_has_commitments(v_class);
      end loop;
      -- The name and the opening information may change, and a missing address
      -- may be added. Where the lectures are held may not.
      if v_committed and (
           p_area_id is distinct from b.area_id
           or (b.address is not null and nullif(btrim(coalesce(p_address, '')), '') is distinct from b.address)
           -- Published classes already refuse this (branch_has_classes); this
           -- covers booked classes that are no longer listed.
           or (b.status = 'published' and p_status is distinct from 'published'
               and not exists (select 1 from public.offerings o
                                where o.branch_id = p_branch_id and o.status = 'published'))) then
        return jsonb_build_object('reason', 'location_committed');
      end if;
    end if;
  end if;
  return public.center_save_branch_unguarded(p_center_id, p_branch_id, p_name, p_area_id, p_address,
    p_opening_information, p_status);
end;
$$;

alter function public.center_save_branch_location(text, numeric, numeric)
  rename to center_save_branch_location_unguarded;

create function public.center_save_branch_location(p_branch_id text, p_latitude numeric, p_longitude numeric)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  b public.branches%rowtype;
  v_class text;
begin
  if auth.uid() is not null and exists (select 1 from public.branches x where x.id = p_branch_id
     and public.is_center_owner(x.center_id) and public.center_listing_frozen(x.center_id)) then
    return jsonb_build_object('reason', 'center_suspended');
  end if;
  select * into b from public.branches x where x.id = p_branch_id;
  if auth.uid() is not null and b.id is not null and public.is_center_owner(b.center_id)
     and b.latitude is not null
     -- A half or impossible position gets the usual answer.
     and (p_latitude is null) = (p_longitude is null)
     and coalesce(p_latitude between -90 and 90 and p_longitude between -180 and 180, true)
     and (round(p_latitude, 6) is distinct from b.latitude or round(p_longitude, 6) is distinct from b.longitude) then
    for v_class in select o.id from public.offerings o where o.branch_id = p_branch_id order by o.id loop
      perform public.lock_class_for_edit(v_class);
      if public.class_has_commitments(v_class) then
        return jsonb_build_object('reason', 'location_committed');
      end if;
    end loop;
  end if;
  return public.center_save_branch_location_unguarded(p_branch_id, p_latitude, p_longitude);
end;
$$;

-- ----------------------------------------- center: the cancellation deadline

-- cancel_booking reads the notice period when the student cancels, so a longer
-- one would shorten the time already promised. A shorter one is allowed.
alter function public.center_set_registration_policy(text, text, boolean, date, date, integer, integer, integer, integer)
  rename to center_set_registration_policy_unguarded;

create function public.center_set_registration_policy(
  p_center_id text,
  p_academic_year_id text,
  p_enabled boolean,
  p_opens_on date,
  p_closes_on date,
  p_fee_piasters integer,
  p_submission_limit integer,
  p_hold_hours integer,
  p_cancel_notice_hours integer
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_current integer;
begin
  if auth.uid() is not null and public.is_center_owner(p_center_id) then
    select coalesce((select rp.cancel_notice_hours from public.registration_policies rp
                      where rp.center_id = p_center_id and rp.academic_year_id = p_academic_year_id), 24)
      into v_current;
    if p_cancel_notice_hours > v_current then
      perform 1 from public.booking_periods p
        join public.offerings o on o.id = p.offering_id
        join public.branches br on br.id = o.branch_id and br.center_id = p_center_id
        join public.academic_years y on y.id = p_academic_year_id and p.starts_on between y.starts_on and y.ends_on
       order by p.offering_id, p.id
         for update of p;
      if exists (
        select 1 from public.bookings b
          join public.booking_periods p on p.id = b.period_id
          join public.offerings o on o.id = p.offering_id
          join public.branches br on br.id = o.branch_id and br.center_id = p_center_id
          join public.academic_years y on y.id = p_academic_year_id and p.starts_on between y.starts_on and y.ends_on
         where p.ends_on >= public.cairo_today(public.app_now())
           and public.booking_holds_seat(b, public.app_now())) then
        return jsonb_build_object('reason', 'cancel_terms_committed');
      end if;
    end if;
  end if;
  return public.center_set_registration_policy_unguarded(p_center_id, p_academic_year_id, p_enabled,
    p_opens_on, p_closes_on, p_fee_piasters, p_submission_limit, p_hold_hours, p_cancel_notice_hours);
end;
$$;

-- ------------------------------------------------ administrator: classification

alter function public.admin_classify_offering(text, text, text, text[], text, text)
  rename to admin_classify_offering_unguarded;

create function public.admin_classify_offering(
  p_offering_id text,
  p_system_id text,
  p_track_scope text,
  p_track_ids text[],
  p_academic_year_id text,
  p_reason text
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_problem text;
begin
  if public.admin_gate() is null then
    perform public.lock_class_for_edit(p_offering_id);
    v_problem := public.class_change_problem(p_offering_id, jsonb_build_object(
      'system_id', p_system_id, 'academic_year_id', p_academic_year_id, 'track_scope', p_track_scope,
      'track_ids', to_jsonb(coalesce(p_track_ids, '{}'::text[]))));
    if v_problem is not null then return jsonb_build_object('reason', v_problem); end if;
  end if;
  return public.admin_classify_offering_unguarded(p_offering_id, p_system_id, p_track_scope, p_track_ids,
    p_academic_year_id, p_reason);
end;
$$;

-- --------------------------------------------------- one lecture at a time

-- A period always has a lecture: cancelling every one would end a booking without
-- saying so, and the applications cannot show a period with none. The last one
-- can be moved; a booking is ended by cancelling the booking.
alter function public.center_reschedule_session(text, date, time, date, time, time, text)
  rename to center_reschedule_session_unguarded;

create function public.center_reschedule_session(
  p_period_id text,
  p_old_date date,
  p_old_start time,
  p_new_date date,
  p_new_start time,
  p_new_end time,
  p_reason text
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_center text;
begin
  select public.offering_center(p.offering_id) into v_center from public.booking_periods p where p.id = p_period_id;
  -- Students still need to hear of a moved lecture; the wording is Thanawia's.
  if public.center_listing_frozen(v_center) and btrim(coalesce(p_reason, '')) <> '' then
    p_reason := 'Changed while the center is under review';
  end if;
  if p_new_date is null and auth.uid() is not null and v_center is not null and public.is_center_member(v_center)
     and btrim(coalesce(p_reason, '')) <> '' then
    perform 1 from public.booking_periods p where p.id = p_period_id for update;
    if (select count(*) from public.period_sessions s where s.period_id = p_period_id) = 1
       and exists (select 1 from public.period_sessions s where s.period_id = p_period_id
                    and s.session_date = p_old_date and s.start_time = p_old_start) then
      return jsonb_build_object('reason', 'last_lecture');
    end if;
  end if;
  return public.center_reschedule_session_unguarded(p_period_id, p_old_date, p_old_start, p_new_date,
    p_new_start, p_new_end, p_reason);
end;
$$;

-- ----------------------------------------------- the student's right to cancel

-- The first lecture as it stood when the seat was requested. A lecture moved
-- earlier afterwards does not shorten the time to cancel; one moved later gives
-- more. Bookings made before this migration have none and are counted from the
-- schedule as it is, as before.
alter table public.bookings add column promised_first_start timestamptz;

create function public.remember_promised_start()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  select min(public.cairo_instant(s.session_date, s.start_time)) into new.promised_first_start
    from public.period_sessions s where s.period_id = new.period_id;
  return new;
end;
$$;
create trigger bookings_remember_promised_start before insert on public.bookings
  for each row execute function public.remember_promised_start();

-- Migration 7's function with the promised start and, for the bookings that
-- have one, attendance: someone who has been to a lecture asks the center.
create or replace function public.cancel_booking(p_booking_id uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  at_time timestamptz := public.app_now();
  b public.bookings;
  first_start timestamptz;
  period_end timestamptz;
  notice integer := 24;
  center text;
  year_id text;
begin
  if me is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;
  select * into b from public.bookings where id = p_booking_id and student_id = me for update;
  if not found then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_found');
  end if;
  select min(public.cairo_instant(x.session_date, x.start_time)),
         max(public.cairo_instant(x.session_date, x.end_time))
    into first_start, period_end
    from public.period_sessions x where x.period_id = b.period_id;
  if b.status = 'pending' and at_time < b.hold_ends_at then
    update public.bookings set status = 'canceled', ended_by = 'student', decided_at = at_time
     where id = b.id;
    return jsonb_build_object('outcome', 'canceled', 'booking_id', b.id);
  end if;
  if b.status = 'confirmed' and at_time < period_end then
    select bc.center_id, y.id into center, year_id
      from public.booking_periods q
      join public.offerings o on o.id = q.offering_id
      left join public.branches bc on bc.id = o.branch_id
      join public.academic_years y on q.starts_on between y.starts_on and y.ends_on
     where q.id = b.period_id;
    select coalesce(rp.cancel_notice_hours, 24) into notice from public.registration_policies rp
     where rp.center_id = center and rp.academic_year_id = year_id;
    first_start := greatest(first_start, b.promised_first_start);
    -- A booking made before this migration keeps exactly its earlier rule.
    if at_time >= first_start
       or (b.promised_first_start is not null and exists (
             select 1 from public.attendance_records a
              where a.booking_id = b.id and a.status in ('present', 'late'))) then
      return jsonb_build_object('outcome', 'contact_center', 'reason', 'period_started');
    end if;
    if at_time > first_start - make_interval(hours => coalesce(notice, 24)) then
      return jsonb_build_object('outcome', 'contact_center', 'reason', 'deadline_passed');
    end if;
    update public.bookings set status = 'canceled', ended_by = 'student', decided_at = at_time
     where id = b.id;
    return jsonb_build_object('outcome', 'canceled', 'booking_id', b.id);
  end if;
  return jsonb_build_object('outcome', 'refused', 'reason', 'not_cancelable');
end;
$$;

-- ----------------------------------------- waiting requests during moderation

-- While Thanawia reviews an edited class, or has suspended a teacher or center,
-- nothing can be confirmed. A request that was waiting must not run out because
-- of that: it is held until joining closes. The student can cancel at any time.
-- An already expired request is not revived.
create function public.hold_waiting_requests(p_offering_id text)
returns void
language sql
volatile
security definer
set search_path = ''
as $$
  update public.bookings b
     set hold_ends_at = greatest(b.hold_ends_at, coalesce(p.join_deadline,
           (select min(public.cairo_instant(s.session_date, s.start_time))
              from public.period_sessions s where s.period_id = p.id)))
    from public.booking_periods p
   where p.id = b.period_id and p.offering_id = p_offering_id
     and b.status = 'pending' and public.app_now() < b.hold_ends_at
$$;

create function public.hold_requests_during_class_review()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if old.review_status = 'approved' and new.review_status <> 'approved' then
    perform public.hold_waiting_requests(new.offering_id);
  end if;
  return null;
end;
$$;
create trigger class_details_hold_requests after update of review_status on public.class_details
  for each row execute function public.hold_requests_during_class_review();

-- Argument: 'teacher' or 'center'.
create function public.hold_requests_during_suspension()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if old.suspended_at is null and new.suspended_at is not null then
    perform public.hold_waiting_requests(o.id)
       from public.offerings o
       left join public.branches br on br.id = o.branch_id
      where case tg_argv[0] when 'teacher' then o.teacher_id = new.id else br.center_id = new.id end;
  end if;
  return null;
end;
$$;
create trigger teachers_hold_requests after update of suspended_at on public.teachers
  for each row execute function public.hold_requests_during_suspension('teacher');
create trigger centers_hold_requests after update of suspended_at on public.centers
  for each row execute function public.hold_requests_during_suspension('center');

-- ------------------------------------------- a booked student keeps the class

-- Row level security showed a class only while it was listed (or to its staff).
-- A student with a booking then lost the class, its periods and its lectures as
-- soon as it was unlisted, sent to review or suspended, and the application
-- could not load their bookings at all. They keep reading what they booked; the
-- same columns as the public, nothing private.
create function public.my_booked_offering_ids()
returns setof text
language sql
stable
security definer
set search_path = ''
as $$
  select p.offering_id from public.bookings b
    join public.booking_periods p on p.id = b.period_id
   where b.student_id = auth.uid() and public.is_active_account()
$$;

create function public.my_booked_teacher_ids()
returns setof text
language sql
stable
security definer
set search_path = ''
as $$
  select o.teacher_id from public.offerings o where o.id in (select public.my_booked_offering_ids())
$$;

create function public.my_booked_branch_ids()
returns setof text
language sql
stable
security definer
set search_path = ''
as $$
  select o.branch_id from public.offerings o
   where o.id in (select public.my_booked_offering_ids()) and o.branch_id is not null
$$;

create function public.my_booked_center_ids()
returns setof text
language sql
stable
security definer
set search_path = ''
as $$
  select b.center_id from public.branches b where b.id in (select public.my_booked_branch_ids())
$$;

-- Periods, lectures, weekly times, grades, settings and class details follow the
-- class through their existing policies.
create policy "students read the classes they booked" on public.offerings
  for select to authenticated using (id in (select public.my_booked_offering_ids()));
create policy "students read the teachers they booked" on public.teachers
  for select to authenticated using (id in (select public.my_booked_teacher_ids()));
create policy "students read the branches they booked" on public.branches
  for select to authenticated using (id in (select public.my_booked_branch_ids()));
create policy "students read the centers they booked" on public.centers
  for select to authenticated using (id in (select public.my_booked_center_ids()));

-- The student is told that a waiting request is on hold; hold_ends_at says until
-- when.
create function public.my_requests_under_review()
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select b.id from public.bookings b
    join public.booking_periods p on p.id = b.period_id
    join public.offerings o on o.id = p.offering_id
    join public.teachers t on t.id = o.teacher_id
    left join public.branches br on br.id = o.branch_id
    left join public.centers c on c.id = br.center_id
    left join public.class_details d on d.offering_id = o.id
   where b.student_id = auth.uid() and public.is_active_account()
     and b.status = 'pending' and public.app_now() < b.hold_ends_at
     and (t.suspended_at is not null or c.suspended_at is not null
          or coalesce(d.hosting <> 'center' and d.review_status <> 'approved', false))
$$;

-- -------------------------------------- the joining link, only while approved

-- Migration 46's answer; the link is withheld while the class is not approved or
-- its teacher is suspended or archived. The other terms are locked while booked.
create or replace function public.my_class_access(p_booking_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v jsonb;
begin
  select jsonb_build_object('outcome', 'access', 'hosting', d.hosting, 'delivery_mode', d.delivery_mode,
           'venue_address', x.venue_address, 'online_platform', d.online_platform,
           'join_url', case when not w.withheld then x.join_url end,
           'link_withheld', w.withheld and x.join_url is not null,
           'payment_instructions', x.payment_instructions)
    into v
    from public.bookings b
    join public.booking_periods p on p.id = b.period_id
    join public.offerings o on o.id = p.offering_id
    join public.teachers t on t.id = o.teacher_id
    join public.class_details d on d.offering_id = p.offering_id
    left join public.class_private x on x.offering_id = p.offering_id
    cross join lateral (select d.review_status not in ('approved', 'not_required')
        or t.suspended_at is not null or t.archived_at is not null as withheld) w
   where b.id = p_booking_id and b.student_id = auth.uid() and b.status = 'confirmed'
     and not public.is_suspended(auth.uid());
  return coalesce(v, jsonb_build_object('reason', 'not_found'));
end;
$$;

-- ------------------------------------- a requested independent class is locked

create function public.class_ever_booked(p_offering_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.bookings b
                   join public.booking_periods p on p.id = b.period_id
                  where p.offering_id = p_offering_id)
$$;

-- Migration 49's save, and: once students have asked for the class (whatever
-- became of the request, they can still read it) nothing that review covers may
-- change. The number of seats may.
create or replace function public.teacher_save_class(p_teacher_id text, p_offering_id text, p_data jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_problem text;
  v_before jsonb;
  v_result jsonb;
  v_locked boolean := false;
begin
  -- Anyone else falls through to the checks of the save itself.
  if p_offering_id is not null and auth.uid() is not null and public.is_teacher_account(p_teacher_id)
     and public.owns_independent_class(p_offering_id) = p_teacher_id then
    perform public.lock_class_for_edit(p_offering_id);
    v_problem := public.class_change_problem(p_offering_id, p_data);
    if v_problem is not null then return jsonb_build_object('reason', v_problem); end if;
    v_locked := public.class_ever_booked(p_offering_id);
  end if;
  if not v_locked then
    return public.teacher_save_class_unchecked(p_teacher_id, p_offering_id, p_data);
  end if;
  v_before := public.class_material(p_offering_id);
  begin
    v_result := public.teacher_save_class_unchecked(p_teacher_id, p_offering_id, p_data);
    if public.class_material(p_offering_id) is distinct from v_before then
      -- Undoes the whole save.
      raise exception 'content_committed';
    end if;
  exception when raise_exception then
    return jsonb_build_object('reason', sqlerrm);
  end;
  return v_result;
end;
$$;

alter function public.teacher_save_period(text, text, text, date, date, date, integer, integer, boolean)
  rename to teacher_save_period_unguarded;

create function public.teacher_save_period(
  p_offering_id text, p_period_id text, p_label text, p_starts_on date, p_ends_on date, p_opens_on date,
  p_price_piasters integer, p_quota integer, p_bookings_open boolean default true)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  if auth.uid() is not null and public.owns_independent_class(p_offering_id) is not null then
    perform public.lock_class_for_edit(p_offering_id);
    if public.class_ever_booked(p_offering_id) then
      if not exists (select 1 from public.class_details d
                      where d.offering_id = p_offering_id and d.review_status = 'approved') then
        return jsonb_build_object('reason', 'not_approved');
      end if;
      if exists (select 1 from public.booking_periods p
                  where p.id = p_period_id and p.offering_id = p_offering_id
                    and p.label is distinct from btrim(coalesce(p_label, ''))) then
        return jsonb_build_object('reason', 'content_committed');
      end if;
    end if;
  end if;
  return public.teacher_save_period_unguarded(p_offering_id, p_period_id, p_label, p_starts_on, p_ends_on,
    p_opens_on, p_price_piasters, p_quota, p_bookings_open);
end;
$$;

-- ----------------------------------------- a suspended center's own listing

alter function public.center_save_profile(text, text, text) rename to center_save_profile_unguarded;

create function public.center_save_profile(p_center_id text, p_description text, p_cover_path text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  if auth.uid() is not null and public.is_center_owner(p_center_id) and public.center_listing_frozen(p_center_id) then
    return jsonb_build_object('reason', 'center_suspended');
  end if;
  return public.center_save_profile_unguarded(p_center_id, p_description, p_cover_path);
end;
$$;

alter function public.center_save_details(text, text, text, text, text) rename to center_save_details_unguarded;

create function public.center_save_details(p_center_id text, p_name_ar text, p_business_email text,
                                           p_website text, p_logo_path text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  if auth.uid() is not null and public.is_center_owner(p_center_id) and public.center_listing_frozen(p_center_id) then
    return jsonb_build_object('reason', 'center_suspended');
  end if;
  return public.center_save_details_unguarded(p_center_id, p_name_ar, p_business_email, p_website, p_logo_path);
end;
$$;

-- ------------------------------------------------------------------- grants

revoke all on function
  public.center_reschedule_session_unguarded(text, date, time, date, time, time, text),
  public.remember_promised_start(),
  public.hold_waiting_requests(text),
  public.hold_requests_during_class_review(),
  public.hold_requests_during_suspension()
  from public, anon, authenticated;

revoke all on function
  public.center_reschedule_session(text, date, time, date, time, time, text),
  public.my_booked_offering_ids(),
  public.my_booked_teacher_ids(),
  public.my_booked_branch_ids(),
  public.my_booked_center_ids()
  from public, anon;

grant execute on function
  public.center_reschedule_session(text, date, time, date, time, time, text),
  public.my_booked_offering_ids(),
  public.my_booked_teacher_ids(),
  public.my_booked_branch_ids(),
  public.my_booked_center_ids()
  to authenticated;

-- The helpers and the earlier functions are not callable by clients.
revoke all on function
  public.lock_class_for_edit(text),
  public.class_has_commitments(text),
  public.center_save_offering_unguarded(text, text, text, text, text, text, integer, text, text[], boolean),
  public.center_save_class_unguarded(text, text, text, text, text, text, integer, text, text[], text, text, text[], text, boolean),
  public.center_set_slots_unguarded(text, jsonb),
  public.center_set_class_details_unguarded(text, jsonb),
  public.center_save_period_unguarded(text, text, text, text, date, date, date, integer, integer, boolean),
  public.center_set_booking_settings_unguarded(text, boolean, boolean),
  public.center_save_branch_unguarded(text, text, text, text, text, text, text),
  public.center_save_branch_location_unguarded(text, numeric, numeric),
  public.center_set_registration_policy_unguarded(text, text, boolean, date, date, integer, integer, integer, integer),
  public.admin_classify_offering_unguarded(text, text, text, text[], text, text)
  from public, anon, authenticated;

revoke all on function
  public.center_save_offering(text, text, text, text, text, text, integer, text, text[], boolean),
  public.center_save_class(text, text, text, text, text, text, integer, text, text[], text, text, text[], text, boolean),
  public.center_set_slots(text, jsonb),
  public.center_set_class_details(text, jsonb),
  public.center_save_period(text, text, text, text, date, date, date, integer, integer, boolean),
  public.center_set_booking_settings(text, boolean, boolean),
  public.center_save_branch(text, text, text, text, text, text, text),
  public.center_save_branch_location(text, numeric, numeric),
  public.center_set_registration_policy(text, text, boolean, date, date, integer, integer, integer, integer),
  public.admin_classify_offering(text, text, text, text[], text, text)
  from public, anon;

grant execute on function
  public.center_save_offering(text, text, text, text, text, text, integer, text, text[], boolean),
  public.center_save_class(text, text, text, text, text, text, integer, text, text[], text, text, text[], text, boolean),
  public.center_set_slots(text, jsonb),
  public.center_set_class_details(text, jsonb),
  public.center_save_period(text, text, text, text, date, date, date, integer, integer, boolean),
  public.center_set_booking_settings(text, boolean, boolean),
  public.center_save_branch(text, text, text, text, text, text, text),
  public.center_save_branch_location(text, numeric, numeric),
  public.center_set_registration_policy(text, text, boolean, date, date, integer, integer, integer, integer),
  public.admin_classify_offering(text, text, text, text[], text, text)
  to authenticated;

revoke all on function
  public.center_listing_frozen(text),
  public.class_ever_booked(text),
  public.teacher_save_period_unguarded(text, text, text, date, date, date, integer, integer, boolean),
  public.center_save_profile_unguarded(text, text, text),
  public.center_save_details_unguarded(text, text, text, text, text)
  from public, anon, authenticated;

revoke all on function
  public.teacher_save_period(text, text, text, date, date, date, integer, integer, boolean),
  public.center_save_profile(text, text, text),
  public.center_save_details(text, text, text, text, text),
  public.my_requests_under_review()
  from public, anon;

grant execute on function
  public.teacher_save_period(text, text, text, date, date, date, integer, integer, boolean),
  public.center_save_profile(text, text, text),
  public.center_save_details(text, text, text, text, text),
  public.my_requests_under_review()
  to authenticated;

commit;
