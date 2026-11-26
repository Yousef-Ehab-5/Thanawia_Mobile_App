-- Thanawia: annual center registration and booking a place in a teacher's group
-- (Phase B, step B7: the server side). CLAUDE.md hard rules 7 and 10.
--
-- WHAT THIS CREATES
--   academic_years, registration_policies (per center and year), group_booking_settings
--   (per offering: bookings closed by default), booking_periods (+ period_sessions),
--   registrations, bookings, and the functions that are the ONLY way to change them.
--
-- THE RULES THE DATABASE ENFORCES (nobody can bypass them from an app)
--   * One active (pending or confirmed) registration per student, center and
--     academic year (unique index), and a submission limit per year.
--   * A seat belongs to ONE booking period. Seats are never stored: a period's
--     seats left = its Thanawia quota minus confirmed bookings minus pending
--     bookings whose hold has not expired. An EXPIRED hold counts for nothing, at
--     read time, everywhere.
--   * No overbooking: a booking request locks its period row (SELECT ... FOR
--     UPDATE), so two requests for the last seat are served one after the other;
--     the second sees no seat. The idempotency key makes a retried request return
--     the first answer instead of a second booking. Unique indexes are the last line.
--   * A booking is confirmed only by the CENTER (a person with a center role for
--     that center), only while its hold is valid, only with a confirmed registration
--     when the group requires one, and only if confirmed seats are still below the
--     quota (re-checked under the same lock).
--   * Confirmation and payment are separate fields. No payment is processed:
--     payment_status is only ever 'not_applicable' here (a payments phase is not
--     approved).
--   * Clients never write a status column: tables are read-only from the API; the
--     functions below check who calls them.
--   * No real booking without a written center agreement (RB-16): a non-demo group
--     can be opened for bookings only with an agreement reference, and only a
--     Thanawia administrator sets that (dashboard), never the app.
--
-- Undo (development only, destructive): supabase/rollbacks/20261126000006_rollback.sql

begin;

-- ---------------------------------------------------------------------------
-- 1. Years, policies, settings, periods
-- ---------------------------------------------------------------------------

create table public.academic_years (
  id text primary key,
  label text not null,
  starts_on date not null,
  ends_on date not null,
  constraint academic_years_range check (ends_on > starts_on)
);
-- A period belongs to the academic year that contains its start, so years must
-- never overlap.
create function public.validate_academic_year()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if exists (select 1 from public.academic_years y
              where y.id <> new.id and y.starts_on <= new.ends_on and new.starts_on <= y.ends_on) then
    raise exception 'academic years must not overlap' using errcode = '23514';
  end if;
  return new;
end;
$$;
create trigger academic_years_validate before insert or update on public.academic_years
  for each row execute function public.validate_academic_year();

insert into public.academic_years (id, label, starts_on, ends_on) values
  ('2026-2027', '2026–2027', '2026-09-01', '2027-08-31'),
  ('2027-2028', '2027–2028', '2027-09-01', '2028-08-31');

create table public.registration_policies (
  center_id text not null references public.centers (id) on delete cascade,
  academic_year_id text not null references public.academic_years (id),
  enabled boolean not null default false,
  opens_on date not null,
  closes_on date not null,
  fee_piasters integer check (fee_piasters is null or fee_piasters >= 0),
  submission_limit integer not null default 3 check (submission_limit >= 1),
  hold_hours integer not null default 48 check (hold_hours between 12 and 72),
  cancel_notice_hours integer not null default 24 check (cancel_notice_hours >= 24),
  is_demo boolean not null default false,
  primary key (center_id, academic_year_id),
  constraint registration_policies_window check (closes_on >= opens_on)
);

create table public.group_booking_settings (
  offering_id text primary key references public.offerings (id) on delete cascade,
  bookings_enabled boolean not null default false,
  requires_registration boolean not null default true,
  -- The written agreement with the center (RB-16). Required before a non-demo
  -- group can take bookings.
  agreement_reference text,
  is_demo boolean not null default false
);

create table public.booking_periods (
  id text primary key default gen_random_uuid()::text,
  offering_id text not null references public.offerings (id) on delete cascade,
  kind text not null check (kind in ('month', 'course', 'lecture')),
  label text not null check (char_length(btrim(label)) between 1 and 80),
  starts_on date not null,
  ends_on date not null,
  opens_on date not null,
  price_piasters integer not null check (price_piasters >= 0),
  -- The seats the center gives Thanawia for this period (never the center's total).
  quota integer not null check (quota >= 0),
  quota_confirmed_on date,
  join_deadline timestamptz,
  bookings_open boolean not null default true,
  is_demo boolean not null default false,
  constraint booking_periods_range check (ends_on >= starts_on)
);

create table public.period_sessions (
  period_id text not null references public.booking_periods (id) on delete cascade,
  session_date date not null,
  start_time time not null,
  end_time time not null,
  primary key (period_id, session_date, start_time),
  constraint period_sessions_ends_after_start check (end_time > start_time)
);

-- ---------------------------------------------------------------------------
-- 2. Registrations and bookings
-- ---------------------------------------------------------------------------

create table public.registrations (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references auth.users (id) on delete cascade,
  center_id text not null references public.centers (id) on delete cascade,
  academic_year_id text not null references public.academic_years (id),
  status text not null default 'pending'
    check (status in ('pending', 'confirmed', 'rejected', 'canceled')),
  -- The fee is separate from the decision (hard rule 10).
  fee_status text not null default 'not_applicable'
    check (fee_status in ('not_applicable', 'due', 'received')),
  fee_piasters integer check (fee_piasters is null or fee_piasters >= 0),
  version integer not null default 1 check (version >= 1),
  form jsonb not null,
  consent_at timestamptz not null,
  submitted_at timestamptz not null default now(),
  decided_at timestamptz,
  decided_by uuid references auth.users (id) on delete set null,
  reason text,
  ended_by text check (ended_by in ('student', 'center', 'system')),
  is_demo boolean not null default false,
  constraint registrations_form_is_object check (jsonb_typeof(form) = 'object')
);
create unique index registrations_one_active on public.registrations
  (student_id, center_id, academic_year_id) where status in ('pending', 'confirmed');
create index registrations_center_idx on public.registrations (center_id);

create table public.bookings (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references auth.users (id) on delete cascade,
  period_id text not null references public.booking_periods (id) on delete cascade,
  status text not null default 'pending'
    check (status in ('pending', 'confirmed', 'rejected', 'canceled')),
  -- Separate from the confirmation; nothing is ever charged here.
  payment_status text not null default 'not_applicable'
    check (payment_status in ('not_applicable', 'due', 'received')),
  requested_at timestamptz not null default now(),
  hold_ends_at timestamptz not null,
  idempotency_key text not null check (char_length(idempotency_key) between 8 and 100),
  decided_at timestamptz,
  decided_by uuid references auth.users (id) on delete set null,
  reason text,
  ended_by text check (ended_by in ('student', 'center', 'system')),
  -- Set when a pending request is closed because its hold ran out.
  expired_hold boolean not null default false,
  is_demo boolean not null default false,
  constraint bookings_idempotent unique (student_id, idempotency_key)
);
-- The last line against double booking: one live booking per student and period.
create unique index bookings_one_active on public.bookings (student_id, period_id)
  where status in ('pending', 'confirmed');
create index bookings_period_idx on public.bookings (period_id);

-- ---------------------------------------------------------------------------
-- 3. Integrity: no real bookings without a written agreement
-- ---------------------------------------------------------------------------

create function public.validate_group_booking_settings()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  demo boolean;
begin
  select o.is_demo into demo from public.offerings o where o.id = new.offering_id;
  if new.bookings_enabled and not coalesce(demo, false)
     and nullif(btrim(coalesce(new.agreement_reference, '')), '') is null then
    raise exception 'a real group can take bookings only with a written center agreement'
      using errcode = '23514';
  end if;
  return new;
end;
$$;

create trigger group_booking_settings_validate
  before insert or update on public.group_booking_settings
  for each row execute function public.validate_group_booking_settings();

-- ---------------------------------------------------------------------------
-- 4. Derived values (never stored)
-- ---------------------------------------------------------------------------

-- A Cairo wall-clock time on a date, as an instant.
create function public.cairo_instant(d date, t time)
returns timestamptz
language sql
immutable
set search_path = ''
as $$ select (d + t) at time zone 'Africa/Cairo' $$;

create function public.cairo_today(at_time timestamptz)
returns date
language sql
stable
set search_path = ''
as $$ select (at_time at time zone 'Africa/Cairo')::date $$;

-- Whether a booking holds a seat at a moment: confirmed, or pending with a live hold.
create function public.booking_holds_seat(b public.bookings, at_time timestamptz)
returns boolean
language sql
stable
set search_path = ''
as $$
  select b.status = 'confirmed' or (b.status = 'pending' and at_time < b.hold_ends_at)
$$;

-- Seat availability of a period, computed. SECURITY DEFINER so it can count other
-- students' bookings; it returns only the code and the number of seats left.
create function public.period_availability(p_period_id text, at_time timestamptz default now())
returns table (code text, seats_left integer)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p public.booking_periods;
  s public.group_booking_settings;
  first_start timestamptz;
  period_end timestamptz;
  deadline timestamptz;
  taken integer;
  today date := public.cairo_today(at_time);
  staffed boolean;
begin
  select * into p from public.booking_periods where id = p_period_id;
  if not found then
    return query select 'not_found'::text, null::integer; return;
  end if;
  select * into s from public.group_booking_settings where offering_id = p.offering_id;
  -- A group is bookable when enabled and someone can confirm (a demo group is
  -- confirmed by the simulation; a real one needs a center member).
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
  if period_end is null or at_time >= period_end then
    return query select 'ended'::text, null::integer; return;
  end if;
  if today < p.opens_on then
    return query select 'not_open_yet'::text, null::integer; return;
  end if;
  deadline := coalesce(p.join_deadline, first_start);
  if at_time >= deadline then
    return query select 'joining_closed'::text, null::integer; return;
  end if;
  if p.quota_confirmed_on is null or today - p.quota_confirmed_on > 14 then
    return query select 'availability_not_confirmed'::text, null::integer; return;
  end if;
  select count(*) into taken from public.bookings bk
   where bk.period_id = p.id and public.booking_holds_seat(bk, at_time);
  if p.quota - taken > 0 then
    return query select 'available'::text, (p.quota - taken)::integer;
  else
    return query select 'no_seats'::text, 0;
  end if;
end;
$$;

-- ---------------------------------------------------------------------------
-- 5. Student functions
-- ---------------------------------------------------------------------------

create function public.submit_registration(
  p_center_id text,
  p_academic_year_id text,
  p_form jsonb,
  p_consent boolean
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  pol public.registration_policies;
  today date := public.cairo_today(now());
  used integer;
  new_id uuid;
begin
  if me is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;
  select * into pol from public.registration_policies
   where center_id = p_center_id and academic_year_id = p_academic_year_id;
  if not found or not pol.enabled then
    return jsonb_build_object('outcome', 'refused', 'reason', 'center_not_enabled');
  end if;
  if today < pol.opens_on or today > pol.closes_on then
    return jsonb_build_object('outcome', 'refused', 'reason', 'window_closed');
  end if;
  if not coalesce(p_consent, false) then
    return jsonb_build_object('outcome', 'refused', 'reason', 'consent_missing');
  end if;
  if p_form is null or jsonb_typeof(p_form) <> 'object' then
    return jsonb_build_object('outcome', 'refused', 'reason', 'invalid_form');
  end if;
  if exists (select 1 from public.registrations r
              where r.student_id = me and r.center_id = p_center_id
                and r.academic_year_id = p_academic_year_id
                and r.status in ('pending', 'confirmed')) then
    return jsonb_build_object('outcome', 'refused', 'reason', 'already_active');
  end if;
  select count(*) into used from public.registrations r
   where r.student_id = me and r.center_id = p_center_id
     and r.academic_year_id = p_academic_year_id;
  if used >= pol.submission_limit then
    return jsonb_build_object('outcome', 'refused', 'reason', 'submission_limit_reached');
  end if;
  begin
    insert into public.registrations
      (student_id, center_id, academic_year_id, form, consent_at, fee_status, fee_piasters, is_demo)
    values
      (me, p_center_id, p_academic_year_id, p_form, now(),
       case when pol.fee_piasters is null then 'not_applicable' else 'due' end,
       pol.fee_piasters, pol.is_demo)
    returning id into new_id;
  exception when unique_violation then
    -- Two submissions at the same moment: the second finds the first.
    return jsonb_build_object('outcome', 'refused', 'reason', 'already_active');
  end;
  return jsonb_build_object('outcome', 'accepted', 'registration_id', new_id);
end;
$$;

create function public.cancel_registration(p_registration_id uuid)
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
     set status = 'canceled', ended_by = 'student', decided_at = now()
   where id = r.id;
  return jsonb_build_object('outcome', 'accepted', 'registration_id', r.id);
end;
$$;

create function public.request_booking(p_period_id text, p_idempotency_key text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  at_time timestamptz := now();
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

  -- The same request again (a retry after a lost answer, even one sent at the same
  -- moment): the first answer. Checked under the lock, so a simultaneous copy waits
  -- for the first one and then finds it.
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

  -- Registration gate (a pending registration may request; confirmation needs it confirmed).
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

  -- Already holding a seat in this period, or in an overlapping period of the group.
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

  -- A pending request of this student whose hold ran out is closed now, so the new
  -- one can take its place (it already held no seat).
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
    insert into public.bookings (student_id, period_id, hold_ends_at, idempotency_key, is_demo)
    values (me, p.id,
            least(at_time + make_interval(hours => coalesce(hold, 48)),
                  coalesce(p.join_deadline, first_start)),
            p_idempotency_key, p.is_demo)
    returning id into new_id;
  exception when unique_violation then
    -- The key was used for another period at the same moment: answer with that one.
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

create function public.cancel_booking(p_booking_id uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  at_time timestamptz := now();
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
  -- Awaiting (pending with a live hold): always cancelable.
  if b.status = 'pending' and at_time < b.hold_ends_at then
    update public.bookings set status = 'canceled', ended_by = 'student', decided_at = at_time
     where id = b.id;
    return jsonb_build_object('outcome', 'canceled', 'booking_id', b.id);
  end if;
  if b.status = 'confirmed' and at_time < period_end then
    select bc.center_id, y.id into center, year_id
      from public.booking_periods q
      join public.offerings o on o.id = q.offering_id
      join public.branches bc on bc.id = o.branch_id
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
-- 6. Center functions (the minimal staff workflow, R6; used by the portal later)
-- ---------------------------------------------------------------------------

create function public.decide_registration(p_registration_id uuid, p_confirm boolean, p_reason text default null)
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
    -- The same answer whether it does not exist or is another center's.
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_found');
  end if;
  if r.status <> 'pending' then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_pending');
  end if;
  if not p_confirm and nullif(btrim(coalesce(p_reason, '')), '') is null then
    return jsonb_build_object('outcome', 'refused', 'reason', 'reason_required');
  end if;
  update public.registrations
     set status = case when p_confirm then 'confirmed' else 'rejected' end,
         decided_at = now(), decided_by = me,
         reason = case when p_confirm then null else btrim(p_reason) end,
         ended_by = case when p_confirm then null else 'center' end
   where id = r.id;
  return jsonb_build_object('outcome', 'decided', 'registration_id', r.id,
    'status', case when p_confirm then 'confirmed' else 'rejected' end);
end;
$$;

create function public.decide_booking(p_booking_id uuid, p_confirm boolean, p_reason text default null)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  at_time timestamptz := now();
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
  -- Same lock as request_booking: decisions and requests on a period never interleave.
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
  -- Re-check the seat under the lock (the quota may have been lowered since).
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

-- ---------------------------------------------------------------------------
-- 7. Privileges and row level security
-- ---------------------------------------------------------------------------

alter table public.academic_years enable row level security;
alter table public.registration_policies enable row level security;
alter table public.group_booking_settings enable row level security;
alter table public.booking_periods enable row level security;
alter table public.period_sessions enable row level security;
alter table public.registrations enable row level security;
alter table public.bookings enable row level security;

revoke all on public.academic_years, public.registration_policies,
  public.group_booking_settings, public.booking_periods, public.period_sessions,
  public.registrations, public.bookings from anon, authenticated;

grant select on public.academic_years, public.registration_policies,
  public.group_booking_settings, public.booking_periods, public.period_sessions
  to anon, authenticated;
grant select on public.registrations, public.bookings to authenticated;

create policy "academic years are public" on public.academic_years
  for select to anon, authenticated using (true);
create policy "policies of published centers are public" on public.registration_policies
  for select to anon, authenticated
  using (exists (select 1 from public.centers c where c.id = center_id));
create policy "settings of listed groups are public" on public.group_booking_settings
  for select to anon, authenticated
  using (exists (select 1 from public.offerings o where o.id = offering_id));
create policy "periods of listed groups are public" on public.booking_periods
  for select to anon, authenticated
  using (exists (select 1 from public.offerings o where o.id = offering_id));
create policy "sessions follow their period" on public.period_sessions
  for select to anon, authenticated
  using (exists (select 1 from public.booking_periods p where p.id = period_id));

create policy "students read their registrations" on public.registrations
  for select to authenticated using (student_id = (select auth.uid()));
create policy "center members read their center's registrations" on public.registrations
  for select to authenticated using (public.is_center_member(center_id));

create policy "students read their bookings" on public.bookings
  for select to authenticated using (student_id = (select auth.uid()));
create policy "center members read their center's bookings" on public.bookings
  for select to authenticated
  using (public.is_center_member((
    select bc.center_id from public.booking_periods p
      join public.offerings o on o.id = p.offering_id
      join public.branches bc on bc.id = o.branch_id
     where p.id = period_id)));

-- Functions: signed-in people only (they check WHO inside); helpers stay private.
revoke all on function public.submit_registration(text, text, jsonb, boolean) from public, anon;
revoke all on function public.cancel_registration(uuid) from public, anon;
revoke all on function public.request_booking(text, text) from public, anon;
revoke all on function public.cancel_booking(uuid) from public, anon;
revoke all on function public.decide_registration(uuid, boolean, text) from public, anon;
revoke all on function public.decide_booking(uuid, boolean, text) from public, anon;
grant execute on function public.submit_registration(text, text, jsonb, boolean) to authenticated;
grant execute on function public.cancel_registration(uuid) to authenticated;
grant execute on function public.request_booking(text, text) to authenticated;
grant execute on function public.cancel_booking(uuid) to authenticated;
grant execute on function public.decide_registration(uuid, boolean, text) to authenticated;
grant execute on function public.decide_booking(uuid, boolean, text) to authenticated;

-- Seats left can be shown to anyone (a number, never who booked).
revoke all on function public.period_availability(text, timestamptz) from public;
grant execute on function public.period_availability(text, timestamptz) to anon, authenticated;
revoke all on function public.validate_group_booking_settings() from public, anon, authenticated;
revoke all on function public.validate_academic_year() from public, anon, authenticated;

commit;
