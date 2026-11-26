-- Thanawia: the complete registration workflow, center cancellation, hold expiry
-- and the server clock (Phase B, step B7, second part). Builds on
-- 20261126000006_registration_booking.sql and recreates its functions.
--
-- WHAT THIS ADDS
--   * public.app_now(): the time every rule uses. In production it is now(). A
--     local test database can move it with the setting thanawia.clock_offset
--     (set only by the local test harness; no API function can set it).
--   * Registration versions (every saved form is kept), return-for-correction and
--     resubmission, contact updates and correction requests on a confirmed
--     registration, retry requests after the submission limit and the center's
--     grant of another submission, resubmission after a rejection (previous_id),
--     idempotent submission (the same key returns the same registration), and
--     optimistic decisions (the center decides on the version it saw).
--   * Center cancellation of a booking (with a reason), and expire_holds() that
--     closes expired pending requests (for a scheduled job; read-time rules
--     already ignore them).
--   * group_availability(): every period of a group with its seats, in one call.
--
-- Undo (development only, destructive): supabase/rollbacks/20261126000007_rollback.sql

begin;

-- ---------------------------------------------------------------------------
-- 0. The server clock
-- ---------------------------------------------------------------------------

create function public.app_now()
returns timestamptz
language sql
stable
set search_path = ''
as $$
  select now() + coalesce(nullif(current_setting('thanawia.clock_offset', true), '')::interval,
                          interval '0')
$$;
grant execute on function public.app_now() to anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 1. Registration workflow data
-- ---------------------------------------------------------------------------

alter table public.registrations
  add column consent_text_version text not null default 'unspecified',
  add column decided_version integer,
  add column correction_message text,
  add column previous_id uuid references public.registrations (id) on delete set null,
  add column idempotency_key text check (idempotency_key is null or char_length(idempotency_key) between 8 and 100);
create unique index registrations_idempotent on public.registrations (student_id, idempotency_key)
  where idempotency_key is not null;

create table public.registration_versions (
  registration_id uuid not null references public.registrations (id) on delete cascade,
  version integer not null check (version >= 1),
  form jsonb not null check (jsonb_typeof(form) = 'object'),
  saved_at timestamptz not null,
  saved_by text not null check (saved_by in ('student', 'center')),
  primary key (registration_id, version)
);

create table public.correction_requests (
  id uuid primary key default gen_random_uuid(),
  registration_id uuid not null references public.registrations (id) on delete cascade,
  proposed_form jsonb not null check (jsonb_typeof(proposed_form) = 'object'),
  note text not null,
  status text not null default 'pending' check (status in ('pending', 'applied', 'declined')),
  created_at timestamptz not null,
  decided_at timestamptz
);
create unique index correction_requests_one_pending on public.correction_requests (registration_id)
  where status = 'pending';

create table public.retry_requests (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references auth.users (id) on delete cascade,
  center_id text not null references public.centers (id) on delete cascade,
  academic_year_id text not null references public.academic_years (id),
  message text,
  status text not null default 'pending' check (status in ('pending', 'granted', 'declined')),
  created_at timestamptz not null,
  decided_at timestamptz,
  decided_by uuid references auth.users (id) on delete set null
);
create unique index retry_requests_one_pending on public.retry_requests (student_id, center_id, academic_year_id)
  where status = 'pending';

alter table public.registration_versions enable row level security;
alter table public.correction_requests enable row level security;
alter table public.retry_requests enable row level security;
revoke all on public.registration_versions, public.correction_requests, public.retry_requests
  from anon, authenticated;
grant select on public.registration_versions, public.correction_requests, public.retry_requests
  to authenticated;

create policy "versions follow their registration" on public.registration_versions
  for select to authenticated
  using (exists (select 1 from public.registrations r where r.id = registration_id));
create policy "corrections follow their registration" on public.correction_requests
  for select to authenticated
  using (exists (select 1 from public.registrations r where r.id = registration_id));
create policy "students read their retry requests" on public.retry_requests
  for select to authenticated using (student_id = (select auth.uid()));
create policy "center members read their retry requests" on public.retry_requests
  for select to authenticated using (public.is_center_member(center_id));

-- ---------------------------------------------------------------------------
-- 2. Helpers
-- ---------------------------------------------------------------------------

-- The policy of a center for the academic year that contains a day.
create function public.current_policy(p_center_id text, p_day date)
returns public.registration_policies
language sql
stable
security definer
set search_path = ''
as $$
  select rp.* from public.registration_policies rp
    join public.academic_years y on y.id = rp.academic_year_id
   where rp.center_id = p_center_id and p_day between y.starts_on and y.ends_on
   limit 1
$$;

-- A form the server can store: an object with the required fields filled in.
-- (The app checks the details first, with field-by-field messages.)
create function public.form_is_complete(f jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select jsonb_typeof(f) = 'object'
     and coalesce(btrim(f ->> 'student_name'), '') <> ''
     and coalesce(btrim(f ->> 'grade_id'), '') <> ''
     and coalesce(btrim(f ->> 'area_id'), '') <> ''
     and coalesce(btrim(f ->> 'guardian_name'), '') <> ''
     and coalesce(btrim(f ->> 'guardian_phone'), '') <> ''
$$;

-- Saves a new version of a registration's form (called by the functions below).
create function public.save_registration_version(p_id uuid, p_form jsonb, p_by text)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  next_version integer;
begin
  update public.registrations
     set version = version + 1, form = p_form
   where id = p_id
  returning version into next_version;
  insert into public.registration_versions (registration_id, version, form, saved_at, saved_by)
  values (p_id, next_version, p_form, public.app_now(), p_by);
  return next_version;
end;
$$;

-- How many submissions a student has used and been granted for a center and year.
create function public.submission_allowance(p_student uuid, p_center_id text, p_year_id text)
returns table (used integer, submission_limit integer, granted integer)
language sql
stable
security definer
set search_path = ''
as $$
  select
    (select count(*)::integer from public.registrations r
      where r.student_id = p_student and r.center_id = p_center_id and r.academic_year_id = p_year_id),
    coalesce((select rp.submission_limit from public.registration_policies rp
               where rp.center_id = p_center_id and rp.academic_year_id = p_year_id), 3),
    (select count(*)::integer from public.retry_requests q
      where q.student_id = p_student and q.center_id = p_center_id
        and q.academic_year_id = p_year_id and q.status = 'granted')
$$;

-- The live bookings (pending or confirmed) of a student at a center in a year.
create function public.live_bookings_at(p_student uuid, p_center_id text, p_year_id text)
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select b.id
    from public.bookings b
    join public.booking_periods p on p.id = b.period_id
    join public.offerings o on o.id = p.offering_id
    join public.branches br on br.id = o.branch_id
    join public.academic_years y on p.starts_on between y.starts_on and y.ends_on
   where b.student_id = p_student and br.center_id = p_center_id and y.id = p_year_id
     and b.status in ('pending', 'confirmed')
$$;

-- ---------------------------------------------------------------------------
-- 3. Availability over the server clock
-- ---------------------------------------------------------------------------

drop function public.period_availability(text, timestamptz);

create function public.period_availability(p_period_id text, at_time timestamptz default null)
returns table (code text, seats_left integer)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  t timestamptz := coalesce(at_time, public.app_now());
  p public.booking_periods;
  s public.group_booking_settings;
  first_start timestamptz;
  period_end timestamptz;
  taken integer;
  today date := public.cairo_today(t);
  staffed boolean;
begin
  select * into p from public.booking_periods where id = p_period_id;
  if not found then
    return query select 'not_found'::text, null::integer; return;
  end if;
  select * into s from public.group_booking_settings where offering_id = p.offering_id;
  select exists (
    select 1 from public.role_grants g
      join public.branches b on b.center_id = g.center_id
      join public.offerings o on o.branch_id = b.id
     where o.id = p.offering_id and g.status = 'active'
       and g.role in ('center_owner', 'center_staff')
  ) or p.is_demo into staffed;
  if s.offering_id is null or not s.bookings_enabled or not staffed then
    return query select 'not_enabled'::text, null::integer; return;
  end if;
  if not p.bookings_open then
    return query select 'closed_by_center'::text, null::integer; return;
  end if;
  select min(public.cairo_instant(x.session_date, x.start_time)),
         max(public.cairo_instant(x.session_date, x.end_time))
    into first_start, period_end
    from public.period_sessions x where x.period_id = p.id;
  if period_end is null or t >= period_end then
    return query select 'ended'::text, null::integer; return;
  end if;
  if today < p.opens_on then
    return query select 'not_open_yet'::text, null::integer; return;
  end if;
  if t >= coalesce(p.join_deadline, first_start) then
    return query select 'joining_closed'::text, null::integer; return;
  end if;
  if p.quota_confirmed_on is null or today - p.quota_confirmed_on > 14 then
    return query select 'availability_not_confirmed'::text, null::integer; return;
  end if;
  select count(*) into taken from public.bookings bk
   where bk.period_id = p.id and public.booking_holds_seat(bk, t);
  if p.quota - taken > 0 then
    return query select 'available'::text, (p.quota - taken)::integer;
  else
    return query select 'no_seats'::text, 0;
  end if;
end;
$$;

create function public.group_availability(p_offering_id text)
returns table (period_id text, code text, seats_left integer)
language sql
stable
security definer
set search_path = ''
as $$
  select p.id, a.code, a.seats_left
    from public.booking_periods p
   cross join lateral public.period_availability(p.id) a
   where p.offering_id = p_offering_id
     and exists (select 1 from public.offerings o where o.id = p.offering_id and o.status = 'published')
$$;

-- ---------------------------------------------------------------------------
-- 4. Student functions (registrations)
-- ---------------------------------------------------------------------------

drop function public.submit_registration(text, text, jsonb, boolean);

create function public.submit_registration(
  p_center_id text,
  p_form jsonb,
  p_consent_text_version text,
  p_idempotency_key text,
  p_previous_id uuid default null
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  at_time timestamptz := public.app_now();
  today date := public.cairo_today(at_time);
  pol public.registration_policies;
  existing public.registrations;
  allowance record;
  new_id uuid;
begin
  if me is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;
  if p_idempotency_key is null or char_length(p_idempotency_key) < 8 then
    raise exception 'an idempotency key is required' using errcode = '22023';
  end if;
  -- The same submission again (a retry after a lost answer): the same registration.
  select * into existing from public.registrations
   where student_id = me and idempotency_key = p_idempotency_key;
  if found then
    return jsonb_build_object('outcome', 'accepted', 'registration_id', existing.id, 'replayed', true);
  end if;
  pol := public.current_policy(p_center_id, today);
  if pol.center_id is null or not pol.enabled then
    return jsonb_build_object('outcome', 'refused', 'reason', 'center_not_enabled');
  end if;
  if today < pol.opens_on or today > pol.closes_on then
    return jsonb_build_object('outcome', 'refused', 'reason', 'window_closed');
  end if;
  if nullif(btrim(coalesce(p_consent_text_version, '')), '') is null then
    return jsonb_build_object('outcome', 'refused', 'reason', 'consent_missing');
  end if;
  if not public.form_is_complete(p_form) then
    return jsonb_build_object('outcome', 'refused', 'reason', 'invalid_form');
  end if;
  if exists (select 1 from public.registrations r
              where r.student_id = me and r.center_id = p_center_id
                and r.academic_year_id = pol.academic_year_id
                and r.status in ('pending', 'confirmed')) then
    return jsonb_build_object('outcome', 'refused', 'reason', 'already_active');
  end if;
  select * into allowance from public.submission_allowance(me, p_center_id, pol.academic_year_id);
  if allowance.used >= allowance.submission_limit + allowance.granted then
    return jsonb_build_object('outcome', 'refused', 'reason', 'submission_limit_reached');
  end if;
  begin
    insert into public.registrations
      (student_id, center_id, academic_year_id, form, consent_at, consent_text_version,
       fee_status, fee_piasters, is_demo, idempotency_key, previous_id, submitted_at)
    values
      (me, p_center_id, pol.academic_year_id, p_form, at_time, p_consent_text_version,
       case when pol.fee_piasters is null then 'not_applicable' else 'due' end,
       pol.fee_piasters, pol.is_demo, p_idempotency_key,
       (select r.id from public.registrations r where r.id = p_previous_id and r.student_id = me),
       at_time)
    returning id into new_id;
  exception when unique_violation then
    select * into existing from public.registrations
     where student_id = me and idempotency_key = p_idempotency_key;
    if found then
      return jsonb_build_object('outcome', 'accepted', 'registration_id', existing.id, 'replayed', true);
    end if;
    return jsonb_build_object('outcome', 'refused', 'reason', 'already_active');
  end;
  insert into public.registration_versions (registration_id, version, form, saved_at, saved_by)
  values (new_id, 1, p_form, at_time, 'student');
  return jsonb_build_object('outcome', 'accepted', 'registration_id', new_id, 'replayed', false);
end;
$$;

create or replace function public.cancel_registration(p_registration_id uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  r public.registrations;
begin
  if me is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;
  select * into r from public.registrations
   where id = p_registration_id and student_id = me for update;
  if not found then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_found');
  end if;
  if r.status not in ('pending', 'confirmed') then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_pending');
  end if;
  update public.registrations
     set status = 'canceled', ended_by = 'student', decided_at = public.app_now()
   where id = r.id;
  -- Without the registration, the bookings at that center end too.
  update public.bookings
     set status = 'canceled', ended_by = 'student', reason = 'Registration canceled',
         decided_at = public.app_now()
   where id in (select public.live_bookings_at(me, r.center_id, r.academic_year_id));
  return jsonb_build_object('outcome', 'accepted', 'registration_id', r.id);
end;
$$;

-- Editing a pending registration (and resubmitting after a return for correction).
create function public.edit_registration(p_registration_id uuid, p_form jsonb, p_resubmit boolean default false)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  r public.registrations;
begin
  if me is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;
  select * into r from public.registrations
   where id = p_registration_id and student_id = me for update;
  if not found then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_found');
  end if;
  if r.status <> 'pending' then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_pending');
  end if;
  if not public.form_is_complete(p_form) then
    return jsonb_build_object('outcome', 'refused', 'reason', 'invalid_form');
  end if;
  perform public.save_registration_version(r.id, p_form, 'student');
  if p_resubmit then
    update public.registrations set correction_message = null where id = r.id;
  end if;
  return jsonb_build_object('outcome', 'accepted', 'registration_id', r.id);
end;
$$;

-- Contact details of a confirmed registration (no new review).
create function public.update_registration_contact(p_registration_id uuid, p_contact jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  r public.registrations;
  allowed constant text[] := array['guardian_name', 'guardian_phone', 'student_phone', 'school', 'note'];
  merged jsonb;
  k text;
begin
  if me is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;
  select * into r from public.registrations
   where id = p_registration_id and student_id = me for update;
  if not found then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_found');
  end if;
  if r.status <> 'confirmed' then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_confirmed');
  end if;
  if jsonb_typeof(p_contact) <> 'object' then
    return jsonb_build_object('outcome', 'refused', 'reason', 'invalid_form');
  end if;
  merged := r.form;
  for k in select jsonb_object_keys(p_contact) loop
    if not (k = any (allowed)) then
      -- Only contact details change here; anything else is a correction request.
      return jsonb_build_object('outcome', 'refused', 'reason', 'invalid_form');
    end if;
    merged := jsonb_set(merged, array[k], p_contact -> k, true);
  end loop;
  if not public.form_is_complete(merged) then
    return jsonb_build_object('outcome', 'refused', 'reason', 'invalid_form');
  end if;
  perform public.save_registration_version(r.id, merged, 'student');
  return jsonb_build_object('outcome', 'accepted', 'registration_id', r.id);
end;
$$;

-- A correction to the details of a confirmed registration, for the center to apply.
create function public.request_registration_correction(p_registration_id uuid, p_proposed jsonb, p_note text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  r public.registrations;
  new_id uuid;
begin
  if me is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;
  select * into r from public.registrations
   where id = p_registration_id and student_id = me for update;
  if not found then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_found');
  end if;
  if r.status <> 'confirmed' then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_confirmed');
  end if;
  if not public.form_is_complete(p_proposed) then
    return jsonb_build_object('outcome', 'refused', 'reason', 'invalid_form');
  end if;
  if nullif(btrim(coalesce(p_note, '')), '') is null then
    return jsonb_build_object('outcome', 'refused', 'reason', 'reason_required');
  end if;
  if exists (select 1 from public.correction_requests c
              where c.registration_id = r.id and c.status = 'pending') then
    return jsonb_build_object('outcome', 'refused', 'reason', 'correction_pending');
  end if;
  insert into public.correction_requests (registration_id, proposed_form, note, created_at)
  values (r.id, p_proposed, btrim(p_note), public.app_now())
  returning id into new_id;
  return jsonb_build_object('outcome', 'requested', 'correction_id', new_id);
end;
$$;

-- Asking the center for one more submission after the limit was reached.
create function public.request_submission_retry(p_center_id text, p_message text default null)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  at_time timestamptz := public.app_now();
  today date := public.cairo_today(at_time);
  pol public.registration_policies;
  allowance record;
  existing public.retry_requests;
  new_id uuid;
begin
  if me is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;
  pol := public.current_policy(p_center_id, today);
  if pol.center_id is null or not pol.enabled then
    return jsonb_build_object('outcome', 'refused', 'reason', 'center_not_enabled');
  end if;
  if today < pol.opens_on or today > pol.closes_on then
    return jsonb_build_object('outcome', 'refused', 'reason', 'window_closed');
  end if;
  if exists (select 1 from public.registrations r
              where r.student_id = me and r.center_id = p_center_id
                and r.academic_year_id = pol.academic_year_id
                and r.status in ('pending', 'confirmed')) then
    return jsonb_build_object('outcome', 'refused', 'reason', 'already_active');
  end if;
  select * into allowance from public.submission_allowance(me, p_center_id, pol.academic_year_id);
  if allowance.used < allowance.submission_limit + allowance.granted then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_needed');
  end if;
  select * into existing from public.retry_requests
   where student_id = me and center_id = p_center_id
     and academic_year_id = pol.academic_year_id and status = 'pending';
  if found then
    return jsonb_build_object('outcome', 'requested', 'retry_id', existing.id, 'replayed', true);
  end if;
  insert into public.retry_requests (student_id, center_id, academic_year_id, message, created_at)
  values (me, p_center_id, pol.academic_year_id, nullif(btrim(coalesce(p_message, '')), ''), at_time)
  returning id into new_id;
  return jsonb_build_object('outcome', 'requested', 'retry_id', new_id, 'replayed', false);
end;
$$;

-- ---------------------------------------------------------------------------
-- 5. Student functions (bookings) over the server clock
-- ---------------------------------------------------------------------------

create or replace function public.request_booking(p_period_id text, p_idempotency_key text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  at_time timestamptz := public.app_now();
  existing public.bookings;
  p public.booking_periods;
  s public.group_booking_settings;
  center text;
  year_id text;
  reg_status text;
  hold integer := 48;
  avail record;
  first_start timestamptz;
  new_id uuid;
begin
  if me is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;
  if p_idempotency_key is null or char_length(p_idempotency_key) < 8 then
    raise exception 'an idempotency key is required' using errcode = '22023';
  end if;
  -- Serialize every request for this period: no two can take the last seat.
  select * into p from public.booking_periods where id = p_period_id for update;
  if not found then
    return jsonb_build_object('outcome', 'refused', 'reason', 'period_not_found');
  end if;
  -- The same request again, even sent at the same moment: the first answer.
  select * into existing from public.bookings
   where student_id = me and idempotency_key = p_idempotency_key;
  if found then
    return jsonb_build_object('outcome', 'requested', 'booking_id', existing.id, 'replayed', true);
  end if;
  select * into s from public.group_booking_settings where offering_id = p.offering_id;
  select b.center_id into center
    from public.offerings o join public.branches b on b.id = o.branch_id
   where o.id = p.offering_id;
  select y.id into year_id from public.academic_years y
   where p.starts_on between y.starts_on and y.ends_on;
  select * into avail from public.period_availability(p.id, at_time);
  if avail.code = 'not_enabled' then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_enabled');
  end if;
  if coalesce(s.requires_registration, true) and center is not null then
    select r.status into reg_status from public.registrations r
     where r.student_id = me and r.center_id = center and r.academic_year_id = year_id
     order by (r.status in ('pending', 'confirmed')) desc, r.submitted_at desc
     limit 1;
    if reg_status is null or reg_status = 'canceled' then
      return jsonb_build_object('outcome', 'refused', 'reason', 'registration_required');
    end if;
    if reg_status = 'rejected' then
      return jsonb_build_object('outcome', 'refused', 'reason', 'registration_not_approved');
    end if;
  end if;
  if exists (select 1 from public.bookings b
              where b.student_id = me and b.period_id = p.id
                and public.booking_holds_seat(b, at_time)) then
    return jsonb_build_object('outcome', 'refused', 'reason', 'already_booked');
  end if;
  if exists (select 1 from public.bookings b join public.booking_periods q on q.id = b.period_id
              where b.student_id = me and q.id <> p.id and q.offering_id = p.offering_id
                and q.starts_on <= p.ends_on and p.starts_on <= q.ends_on
                and public.booking_holds_seat(b, at_time)) then
    return jsonb_build_object('outcome', 'refused', 'reason', 'overlapping');
  end if;
  if avail.code <> 'available' then
    return jsonb_build_object('outcome', 'refused', 'reason', avail.code);
  end if;
  update public.bookings
     set status = 'canceled', ended_by = 'system', expired_hold = true, decided_at = at_time
   where student_id = me and period_id = p.id and status = 'pending' and hold_ends_at <= at_time;
  if center is not null then
    select coalesce(rp.hold_hours, 48) into hold from public.registration_policies rp
     where rp.center_id = center and rp.academic_year_id = year_id;
  end if;
  select min(public.cairo_instant(x.session_date, x.start_time)) into first_start
    from public.period_sessions x where x.period_id = p.id;
  begin
    insert into public.bookings (student_id, period_id, requested_at, hold_ends_at, idempotency_key, is_demo)
    values (me, p.id, at_time,
            least(at_time + make_interval(hours => coalesce(hold, 48)),
                  coalesce(p.join_deadline, first_start)),
            p_idempotency_key, p.is_demo)
    returning id into new_id;
  exception when unique_violation then
    select * into existing from public.bookings
     where student_id = me and idempotency_key = p_idempotency_key;
    if found then
      return jsonb_build_object('outcome', 'requested', 'booking_id', existing.id, 'replayed', true);
    end if;
    return jsonb_build_object('outcome', 'refused', 'reason', 'already_booked');
  end;
  return jsonb_build_object('outcome', 'requested', 'booking_id', new_id, 'replayed', false);
end;
$$;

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
    if at_time >= first_start then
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

-- ---------------------------------------------------------------------------
-- 6. Center functions
-- ---------------------------------------------------------------------------

drop function public.decide_registration(uuid, boolean, text);

-- The center decides on the version it saw; a newer version is a conflict.
create function public.decide_registration(
  p_registration_id uuid,
  p_confirm boolean,
  p_version integer,
  p_reason text default null
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  r public.registrations;
begin
  if me is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;
  select * into r from public.registrations where id = p_registration_id for update;
  if not found or not public.is_center_member(r.center_id) then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_found');
  end if;
  if r.status <> 'pending' then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_pending');
  end if;
  if p_version is distinct from r.version then
    return jsonb_build_object('outcome', 'refused', 'reason', 'version_conflict');
  end if;
  if p_confirm and r.correction_message is not null then
    return jsonb_build_object('outcome', 'refused', 'reason', 'correction_pending');
  end if;
  if not p_confirm and nullif(btrim(coalesce(p_reason, '')), '') is null then
    return jsonb_build_object('outcome', 'refused', 'reason', 'reason_required');
  end if;
  update public.registrations
     set status = case when p_confirm then 'confirmed' else 'rejected' end,
         decided_at = public.app_now(), decided_by = me, decided_version = r.version,
         reason = case when p_confirm then null else btrim(p_reason) end,
         ended_by = case when p_confirm then null else 'center' end
   where id = r.id;
  if not p_confirm then
    -- A booking request that waited on this registration is rejected with it.
    update public.bookings
       set status = 'rejected', ended_by = 'center', reason = btrim(p_reason),
           decided_at = public.app_now(), decided_by = me
     where status = 'pending'
       and id in (select public.live_bookings_at(r.student_id, r.center_id, r.academic_year_id));
  end if;
  return jsonb_build_object('outcome', 'decided', 'registration_id', r.id,
    'status', case when p_confirm then 'confirmed' else 'rejected' end);
end;
$$;

create function public.return_registration_for_correction(p_registration_id uuid, p_version integer, p_message text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  r public.registrations;
begin
  if me is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;
  select * into r from public.registrations where id = p_registration_id for update;
  if not found or not public.is_center_member(r.center_id) then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_found');
  end if;
  if r.status <> 'pending' then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_pending');
  end if;
  if p_version is distinct from r.version then
    return jsonb_build_object('outcome', 'refused', 'reason', 'version_conflict');
  end if;
  if nullif(btrim(coalesce(p_message, '')), '') is null then
    return jsonb_build_object('outcome', 'refused', 'reason', 'reason_required');
  end if;
  update public.registrations set correction_message = btrim(p_message) where id = r.id;
  return jsonb_build_object('outcome', 'decided', 'registration_id', r.id, 'status', 'pending');
end;
$$;

create function public.apply_registration_correction(p_registration_id uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  r public.registrations;
  c public.correction_requests;
begin
  if me is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;
  select * into r from public.registrations where id = p_registration_id for update;
  if not found or not public.is_center_member(r.center_id) then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_found');
  end if;
  if r.status <> 'confirmed' then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_confirmed');
  end if;
  select * into c from public.correction_requests
   where registration_id = r.id and status = 'pending' for update;
  if not found then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_found');
  end if;
  perform public.save_registration_version(r.id, c.proposed_form, 'center');
  update public.correction_requests set status = 'applied', decided_at = public.app_now() where id = c.id;
  return jsonb_build_object('outcome', 'decided', 'registration_id', r.id, 'status', 'confirmed');
end;
$$;

-- One more submission for a student who asked (the staff-assisted retry).
create function public.grant_submission_retry(p_retry_id uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  q public.retry_requests;
begin
  if me is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;
  select * into q from public.retry_requests where id = p_retry_id for update;
  if not found or not public.is_center_member(q.center_id) then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_found');
  end if;
  if q.status <> 'pending' then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_pending');
  end if;
  update public.retry_requests
     set status = 'granted', decided_at = public.app_now(), decided_by = me
   where id = q.id;
  return jsonb_build_object('outcome', 'decided', 'retry_id', q.id, 'status', 'granted');
end;
$$;

create or replace function public.decide_booking(p_booking_id uuid, p_confirm boolean, p_reason text default null)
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
  p public.booking_periods;
  s public.group_booking_settings;
  center text;
  year_id text;
  confirmed_others integer;
begin
  if me is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;
  select * into b from public.bookings where id = p_booking_id;
  if not found then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_found');
  end if;
  select * into p from public.booking_periods where id = b.period_id for update;
  select bc.center_id into center
    from public.offerings o join public.branches bc on bc.id = o.branch_id
   where o.id = p.offering_id;
  if center is null or not public.is_center_member(center) then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_found');
  end if;
  select * into b from public.bookings where id = p_booking_id for update;
  if b.status <> 'pending' then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_pending');
  end if;
  if at_time >= b.hold_ends_at then
    return jsonb_build_object('outcome', 'refused', 'reason', 'expired');
  end if;
  if not p_confirm then
    if nullif(btrim(coalesce(p_reason, '')), '') is null then
      return jsonb_build_object('outcome', 'refused', 'reason', 'reason_required');
    end if;
    update public.bookings
       set status = 'rejected', ended_by = 'center', reason = btrim(p_reason),
           decided_at = at_time, decided_by = me
     where id = b.id;
    return jsonb_build_object('outcome', 'decided', 'booking_id', b.id, 'status', 'rejected');
  end if;
  select * into s from public.group_booking_settings where offering_id = p.offering_id;
  if coalesce(s.requires_registration, true) then
    select y.id into year_id from public.academic_years y
     where p.starts_on between y.starts_on and y.ends_on;
    if not exists (select 1 from public.registrations r
                    where r.student_id = b.student_id and r.center_id = center
                      and r.academic_year_id = year_id and r.status = 'confirmed') then
      return jsonb_build_object('outcome', 'refused', 'reason', 'registration_not_confirmed');
    end if;
  end if;
  select count(*) into confirmed_others from public.bookings x
   where x.period_id = p.id and x.status = 'confirmed' and x.id <> b.id;
  if confirmed_others >= p.quota then
    return jsonb_build_object('outcome', 'refused', 'reason', 'no_seats');
  end if;
  update public.bookings
     set status = 'confirmed', decided_at = at_time, decided_by = me
   where id = b.id;
  return jsonb_build_object('outcome', 'decided', 'booking_id', b.id, 'status', 'confirmed');
end;
$$;

create function public.cancel_booking_by_center(p_booking_id uuid, p_reason text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  b public.bookings;
  center text;
begin
  if me is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;
  select * into b from public.bookings where id = p_booking_id for update;
  if not found then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_found');
  end if;
  select bc.center_id into center
    from public.booking_periods p
    join public.offerings o on o.id = p.offering_id
    join public.branches bc on bc.id = o.branch_id
   where p.id = b.period_id;
  if center is null or not public.is_center_member(center) then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_found');
  end if;
  if b.status not in ('pending', 'confirmed') then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_cancelable');
  end if;
  if nullif(btrim(coalesce(p_reason, '')), '') is null then
    return jsonb_build_object('outcome', 'refused', 'reason', 'reason_required');
  end if;
  update public.bookings
     set status = 'canceled', ended_by = 'center', reason = btrim(p_reason),
         decided_at = public.app_now(), decided_by = me
   where id = b.id;
  return jsonb_build_object('outcome', 'canceled', 'booking_id', b.id);
end;
$$;

-- Closes pending requests whose hold ran out (they already count for nothing at
-- read time; this makes the stored status say so). For a scheduled job.
create function public.expire_holds()
returns integer
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  n integer;
begin
  update public.bookings
     set status = 'canceled', ended_by = 'system', expired_hold = true, decided_at = public.app_now()
   where status = 'pending' and hold_ends_at <= public.app_now();
  get diagnostics n = row_count;
  return n;
end;
$$;

-- ---------------------------------------------------------------------------
-- 7. Who may call what
-- ---------------------------------------------------------------------------

revoke all on function public.current_policy(text, date) from public, anon, authenticated;
revoke all on function public.live_bookings_at(uuid, text, text) from public, anon, authenticated;
revoke all on function public.save_registration_version(uuid, jsonb, text) from public, anon, authenticated;
revoke all on function public.submission_allowance(uuid, text, text) from public, anon, authenticated;
revoke all on function public.form_is_complete(jsonb) from public;
grant execute on function public.form_is_complete(jsonb) to anon, authenticated;

revoke all on function public.period_availability(text, timestamptz) from public;
grant execute on function public.period_availability(text, timestamptz) to anon, authenticated;
revoke all on function public.group_availability(text) from public;
grant execute on function public.group_availability(text) to anon, authenticated;

revoke all on function public.submit_registration(text, jsonb, text, text, uuid) from public, anon;
revoke all on function public.edit_registration(uuid, jsonb, boolean) from public, anon;
revoke all on function public.update_registration_contact(uuid, jsonb) from public, anon;
revoke all on function public.request_registration_correction(uuid, jsonb, text) from public, anon;
revoke all on function public.request_submission_retry(text, text) from public, anon;
revoke all on function public.decide_registration(uuid, boolean, integer, text) from public, anon;
revoke all on function public.return_registration_for_correction(uuid, integer, text) from public, anon;
revoke all on function public.apply_registration_correction(uuid) from public, anon;
revoke all on function public.grant_submission_retry(uuid) from public, anon;
revoke all on function public.cancel_booking_by_center(uuid, text) from public, anon;
grant execute on function public.submit_registration(text, jsonb, text, text, uuid) to authenticated;
grant execute on function public.edit_registration(uuid, jsonb, boolean) to authenticated;
grant execute on function public.update_registration_contact(uuid, jsonb) to authenticated;
grant execute on function public.request_registration_correction(uuid, jsonb, text) to authenticated;
grant execute on function public.request_submission_retry(text, text) to authenticated;
grant execute on function public.decide_registration(uuid, boolean, integer, text) to authenticated;
grant execute on function public.return_registration_for_correction(uuid, integer, text) to authenticated;
grant execute on function public.apply_registration_correction(uuid) to authenticated;
grant execute on function public.grant_submission_retry(uuid) to authenticated;
grant execute on function public.cancel_booking_by_center(uuid, text) to authenticated;

-- Only a scheduled job (service role) closes expired holds.
revoke all on function public.expire_holds() from public, anon, authenticated;
grant execute on function public.expire_holds() to service_role;

commit;
