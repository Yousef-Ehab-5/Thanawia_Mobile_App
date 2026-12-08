-- PROPOSED migration 50: protection of the terms students have already booked.
--
-- NOT APPLIED ANYWHERE and deliberately not in supabase/migrations, so that
-- `supabase db push` cannot pick it up. It needs the owner's approval; on
-- approval the file moves to supabase/migrations unchanged.
-- Needs migrations 1 to 49.
--
-- "Committed" means what it means in migration 49: a confirmed booking, or a
-- pending request whose seat hold has not expired, in a period that has not
-- ended. While a class has such a booking, ordinary editing cannot change the
-- terms the student agreed to. Nothing is rescheduled, cancelled or deleted:
-- the edit is refused with a reason. The one explicit way to move or cancel a
-- single lecture (center_reschedule_session, with its reason and its record)
-- is unchanged.
--
-- Each guarded function takes the row locks that request_booking takes before it
-- looks, so a request and an edit made at the same moment are decided one after
-- the other. The earlier function is kept under a new name, closed to clients,
-- and called when the change is allowed or the caller is not entitled to it.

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

-- ------------------------------------------------------------------- grants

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
