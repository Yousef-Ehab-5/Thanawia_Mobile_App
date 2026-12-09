-- Migration 55: flexible booking packages, accurate pricing and one seat count
-- per lecture.
--
-- Why. (1) A class priced EGP 150 per session was offered as a three-lecture
-- month at EGP 600: the Center Dashboard pre-filled "session price x 4" and
-- nothing on the server related a period's price to its lectures. (2) Seats
-- belonged to a booking period, so a single-lecture option and a monthly package
-- covering the same lecture would each have had their own seats.
--
-- What changes (nothing existing is rewritten or deleted):
--  * A booking period is now a PACKAGE of a type: lecture (single session),
--    month, term or year ('course' stays for older records), with an explicit
--    pricing model: 'calculated' (the server multiplies the session price by the
--    lectures actually included, whatever their number) or 'fixed' (the
--    organizer's own total, never inferred).
--  * Seats are counted per LECTURE, shared by every package of the class that
--    includes it. One class-level capacity (class_capacity; for a teacher's own
--    class, class_details.capacity) is the ceiling for each lecture; a package
--    is available only if every lecture it includes has a free seat. The class
--    row is locked before the package row everywhere (no deadlock), so a
--    package request is atomic: all its lectures or none.
--  * A booking records the terms it was agreed on (bookings.agreed_*), so a
--    later change of price or lectures never reaches it.
--  * booking_quote() is the server's price and lecture quote; request_booking()
--    can be given the figures the student reviewed and refuses with
--    terms_changed when they no longer hold.
--  * A moved or cancelled lecture changes every package that includes it.
--
-- Not changed: annual center registration (its own authorization), real-booking
-- authorization, payment (none), tickets, attendance and cash receipts: a ticket
-- is still one lecture of a confirmed booking.

-- ---------------------------------------------------------------------------
-- 1. Package fields
-- ---------------------------------------------------------------------------

do $$
declare c record;
begin
  for c in
    select conname from pg_constraint
     where conrelid = 'public.booking_periods'::regclass and contype = 'c'
       and pg_get_constraintdef(oid) like '%kind%' and pg_get_constraintdef(oid) like '%month%'
  loop
    execute format('alter table public.booking_periods drop constraint %I', c.conname);
  end loop;
end $$;

alter table public.booking_periods
  add constraint booking_periods_kind_check check (kind in ('lecture', 'month', 'term', 'year', 'course')),
  add column pricing_model text not null default 'fixed' check (pricing_model in ('calculated', 'fixed')),
  add column session_price_piasters integer
    check (session_price_piasters is null or session_price_piasters between 0 and 100000000),
  add column academic_year_id text references public.academic_years (id) on delete restrict,
  add constraint booking_periods_calculated_has_session_price
    check (pricing_model <> 'calculated' or session_price_piasters is not null),
  add constraint booking_periods_term_year_has_year
    check (kind not in ('term', 'year') or academic_year_id is not null);

create index period_sessions_lecture on public.period_sessions (session_date, start_time);

-- One capacity per class: the seats a lecture of this class can give to Thanawia,
-- the same for every package that includes the lecture. Older records start from
-- the largest quota they already had, so no class can suddenly hold more people.
create table public.class_capacity (
  offering_id text primary key references public.offerings (id) on delete cascade,
  seats integer not null check (seats between 0 and 1000),
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null
);
alter table public.class_capacity enable row level security;
revoke all on public.class_capacity from public, anon, authenticated;

insert into public.class_capacity (offering_id, seats)
select p.offering_id, max(p.quota) from public.booking_periods p group by p.offering_id;

-- What a booking was agreed on.
alter table public.bookings
  add column agreed_price_piasters integer,
  add column agreed_session_count integer,
  add column agreed_kind text,
  add column agreed_pricing_model text,
  add column agreed_session_price_piasters integer;

update public.bookings b
   set agreed_price_piasters = p.price_piasters,
       agreed_kind = p.kind,
       agreed_pricing_model = p.pricing_model,
       agreed_session_price_piasters = p.session_price_piasters,
       agreed_session_count = (select count(*) from public.period_sessions s where s.period_id = p.id)
  from public.booking_periods p
 where p.id = b.period_id;

alter table public.bookings
  alter column agreed_price_piasters set not null,
  alter column agreed_session_count set not null,
  alter column agreed_kind set not null,
  alter column agreed_pricing_model set not null;

-- ---------------------------------------------------------------------------
-- 2. Seats per lecture
-- ---------------------------------------------------------------------------

create function public.lecture_capacity(p_offering_id text)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    case when d.hosting is not null and d.hosting <> 'center' then d.capacity end,
    c.seats, 0)
    from (select 1) x
    left join public.class_details d on d.offering_id = p_offering_id
    left join public.class_capacity c on c.offering_id = p_offering_id
$$;

-- The people holding a seat at one lecture of a class, through any package.
create function public.lecture_seats_taken(
  p_offering_id text, p_date date, p_start time, p_at timestamptz,
  p_exclude uuid default null, p_confirmed_only boolean default false)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)::int
    from public.bookings b
    join public.booking_periods q on q.id = b.period_id
    join public.period_sessions s on s.period_id = q.id
   where q.offering_id = p_offering_id and s.session_date = p_date and s.start_time = p_start
     and b.id is distinct from p_exclude
     and case when p_confirmed_only then b.status = 'confirmed'
              else public.booking_holds_seat(b, p_at) end
$$;

-- The fullest lecture of a class: capacity can never go below it.
create function public.class_lecture_load(p_offering_id text, p_at timestamptz)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(max(t.n), 0)::int from (
    select count(*) as n
      from public.bookings b
      join public.booking_periods q on q.id = b.period_id
      join public.period_sessions s on s.period_id = q.id
     where q.offering_id = p_offering_id and public.booking_holds_seat(b, p_at)
     group by s.session_date, s.start_time) t
$$;

-- Seats a new booking of this package could still take: the tightest of its
-- lectures against the class capacity, and the package's own ceiling.
create function public.period_seats_free(
  p_period_id text, p_at timestamptz,
  p_exclude uuid default null, p_confirmed_only boolean default false)
returns integer
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p public.booking_periods;
  cap integer;
  lecture_free integer;
  own integer;
begin
  select * into p from public.booking_periods where id = p_period_id;
  if not found then return 0; end if;
  cap := public.lecture_capacity(p.offering_id);
  select min(cap - public.lecture_seats_taken(p.offering_id, s.session_date, s.start_time, p_at,
                                              p_exclude, p_confirmed_only))
    into lecture_free
    from public.period_sessions s where s.period_id = p.id;
  if lecture_free is null then return 0; end if;
  select count(*)::int into own from public.bookings b
   where b.period_id = p.id and b.id is distinct from p_exclude
     and case when p_confirmed_only then b.status = 'confirmed'
              else public.booking_holds_seat(b, p_at) end;
  return greatest(least(lecture_free, p.quota - own), 0);
end;
$$;

create or replace function public.period_availability(p_period_id text, at_time timestamptz default null)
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
  free integer;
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
  ) or exists (
    select 1 from public.offerings o
      join public.class_details d on d.offering_id = o.id and d.hosting <> 'center'
      join public.role_grants g on g.teacher_id = o.teacher_id and g.role = 'teacher' and g.status = 'active'
     where o.id = p.offering_id
  ) or p.is_demo into staffed;
  if s.offering_id is null or not s.bookings_enabled or not staffed
     or cardinality(public.class_booking_block_reasons(p.offering_id)) > 0 then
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
  free := public.period_seats_free(p.id, t);
  if free > 0 then
    return query select 'available'::text, free;
  else
    return query select 'no_seats'::text, 0;
  end if;
end;
$$;

create or replace function public.period_own_problems(p_period_id text)
returns text[]
language sql
stable
security definer
set search_path = ''
as $$
  with t as (select public.app_now() as at, public.cairo_today(public.app_now()) as today),
  s as (
    select min(public.cairo_instant(x.session_date, x.start_time)) as first_start,
           max(public.cairo_instant(x.session_date, x.end_time)) as period_end
      from public.period_sessions x where x.period_id = p_period_id
  )
  select case
    when s.period_end is null or t.at >= s.period_end then array['ended']
    else array_remove(array[
      case when not p.bookings_open then 'closed_by_center' end,
      case when t.today < p.opens_on then 'not_open_yet' end,
      case when t.at >= coalesce(p.join_deadline, s.first_start) then 'joining_closed' end,
      case when p.quota_confirmed_on is null or t.today - p.quota_confirmed_on > 14
           then 'availability_not_confirmed' end,
      case when public.period_seats_free(p.id, t.at) <= 0 then 'no_seats' end], null)
  end
    from public.booking_periods p, t, s
   where p.id = p_period_id
$$;

-- ---------------------------------------------------------------------------
-- 3. Triggers: calculated prices, capacity of older records, agreed terms
-- ---------------------------------------------------------------------------

-- A calculated package's price is always the session price times the lectures it
-- actually includes. The server decides; nothing a client sends can differ.
create function public.set_calculated_price()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_total bigint;
begin
  if new.pricing_model = 'calculated' then
    v_total := new.session_price_piasters::bigint
               * (select count(*) from public.period_sessions s where s.period_id = new.id);
    if v_total > 100000000 then
      raise exception using message = 'price_too_large', errcode = 'P0001';
    end if;
    new.price_piasters := v_total::integer;
  end if;
  return new;
end;
$$;
create trigger booking_periods_set_calculated_price
  before insert or update on public.booking_periods
  for each row execute function public.set_calculated_price();

create function public.recalculate_prices_after_lecture_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.booking_periods p
     set price_piasters = p.price_piasters      -- the row trigger recomputes it
   where p.pricing_model = 'calculated'
     and p.id in (select distinct t.period_id from changed t);
  return null;
end;
$$;
create function public.recalculate_prices_after_lecture_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.booking_periods p
     set price_piasters = p.price_piasters
   where p.pricing_model = 'calculated'
     and p.id in (select distinct t.period_id from changed t);
  return null;
end;
$$;
create trigger period_sessions_recalculate_after_insert
  after insert on public.period_sessions
  referencing new table as changed
  for each statement execute function public.recalculate_prices_after_lecture_insert();
create trigger period_sessions_recalculate_after_delete
  after delete on public.period_sessions
  referencing old table as changed
  for each statement execute function public.recalculate_prices_after_lecture_change();

-- A quota given by the older save-period functions still counts as the class
-- capacity (it never lowers it), so no package can be left without seats.
create function public.sync_class_capacity()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.class_capacity (offering_id, seats) values (new.offering_id, new.quota)
  on conflict (offering_id) do update
    set seats = greatest(public.class_capacity.seats, excluded.seats), updated_at = now();
  return null;
end;
$$;
create trigger booking_periods_sync_capacity
  after insert or update of quota on public.booking_periods
  for each row execute function public.sync_class_capacity();

-- A teacher's own class: the capacity can never go below the seats already held
-- at any one lecture, whatever package they came through. Package ceilings
-- follow the class.
create function public.follow_class_capacity()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.capacity is not null and new.capacity is distinct from old.capacity then
    if new.capacity < public.class_lecture_load(new.offering_id, public.app_now()) then
      raise exception using message = 'capacity_below_used', errcode = 'P0001';
    end if;
    update public.booking_periods p set quota = new.capacity
     where p.offering_id = new.offering_id and (p.quota = old.capacity or p.quota > new.capacity);
  end if;
  return null;
end;
$$;
create trigger class_details_follow_capacity
  after update of capacity on public.class_details
  for each row execute function public.follow_class_capacity();

create function public.agree_booking_terms()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.booking_periods;
begin
  select * into p from public.booking_periods where id = new.period_id;
  new.agreed_price_piasters := coalesce(new.agreed_price_piasters, p.price_piasters);
  new.agreed_session_count := coalesce(new.agreed_session_count,
    (select count(*) from public.period_sessions s where s.period_id = p.id));
  new.agreed_kind := coalesce(new.agreed_kind, p.kind);
  new.agreed_pricing_model := coalesce(new.agreed_pricing_model, p.pricing_model);
  new.agreed_session_price_piasters := coalesce(new.agreed_session_price_piasters, p.session_price_piasters);
  return new;
end;
$$;
create trigger bookings_agree_terms before insert on public.bookings
  for each row execute function public.agree_booking_terms();

create function public.keep_agreed_terms()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.agreed_price_piasters is distinct from old.agreed_price_piasters
     or new.agreed_session_count is distinct from old.agreed_session_count
     or new.agreed_kind is distinct from old.agreed_kind
     or new.agreed_pricing_model is distinct from old.agreed_pricing_model
     or new.agreed_session_price_piasters is distinct from old.agreed_session_price_piasters then
    raise exception 'the agreed terms of a booking never change' using errcode = '23514';
  end if;
  return new;
end;
$$;
create trigger bookings_keep_agreed_terms before update on public.bookings
  for each row execute function public.keep_agreed_terms();

-- ---------------------------------------------------------------------------
-- 4. Facts about a package, and the server's quote
-- ---------------------------------------------------------------------------

create function public.package_facts(p_period_id text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'kind', p.kind, 'pricing_model', p.pricing_model,
    'session_price_piasters', p.session_price_piasters,
    'session_count', n.c,
    'price_piasters', p.price_piasters,
    'list_price_piasters', case when p.session_price_piasters is null then null
                                else p.session_price_piasters::bigint * n.c end,
    'discount_piasters', case when p.session_price_piasters is null then 0
                              else greatest(p.session_price_piasters::bigint * n.c - p.price_piasters, 0) end,
    'academic_year_id', p.academic_year_id,
    'first_date', n.first_date, 'last_date', n.last_date)
    from public.booking_periods p
    cross join lateral (select count(*)::int as c, min(s.session_date) as first_date, max(s.session_date) as last_date
                          from public.period_sessions s where s.period_id = p.id) n
   where p.id = p_period_id
$$;

create function public.booking_quote(p_period_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p public.booking_periods;
  avail record;
  v_center text;
  v_year text;
  v_hold integer := 48;
  v_notice integer := 24;
  v_first timestamptz;
  v_facts jsonb;
begin
  if auth.uid() is null then
    return jsonb_build_object('reason', 'not_signed_in');
  end if;
  select * into p from public.booking_periods where id = p_period_id;
  if not found then
    return jsonb_build_object('reason', 'period_not_found');
  end if;
  select * into avail from public.period_availability(p.id);
  v_center := public.offering_center(p.offering_id);
  select y.id into v_year from public.academic_years y where p.starts_on between y.starts_on and y.ends_on;
  if v_center is not null then
    select coalesce(rp.hold_hours, 48), coalesce(rp.cancel_notice_hours, 24) into v_hold, v_notice
      from public.registration_policies rp
     where rp.center_id = v_center and rp.academic_year_id = v_year;
    v_hold := coalesce(v_hold, 48);
    v_notice := coalesce(v_notice, 24);
  end if;
  select min(public.cairo_instant(x.session_date, x.start_time)) into v_first
    from public.period_sessions x where x.period_id = p.id;
  v_facts := public.package_facts(p.id);
  return jsonb_build_object('outcome', 'quote', 'period_id', p.id, 'offering_id', p.offering_id,
    'label', p.label, 'availability', avail.code, 'seats_left', avail.seats_left,
    'hold_hours', v_hold, 'cancel_notice_hours', v_notice,
    'first_session_at', v_first,
    'join_deadline', coalesce(p.join_deadline, v_first),
    'cancel_deadline', v_first - make_interval(hours => v_notice),
    'total_piasters', p.price_piasters,
    'sessions', coalesce((
      select jsonb_agg(jsonb_build_object('date', s.session_date, 'start', to_char(s.start_time, 'HH24:MI'),
               'end', to_char(s.end_time, 'HH24:MI')) order by s.session_date, s.start_time)
        from public.period_sessions s where s.period_id = p.id), '[]'::jsonb)) || v_facts;
end;
$$;

-- ---------------------------------------------------------------------------
-- 5. Requesting a booking: one lock per class, lecture-level checks, a quote
-- ---------------------------------------------------------------------------

drop function public.request_booking(text, text);

create function public.request_booking(
  p_period_id text, p_idempotency_key text,
  p_expected_price integer default null, p_expected_sessions integer default null)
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
  v_offering text;
  v_count integer;
begin
  if me is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;
  if p_idempotency_key is null or char_length(p_idempotency_key) < 8 then
    raise exception 'an idempotency key is required' using errcode = '22023';
  end if;
  select pp.offering_id into v_offering from public.booking_periods pp where pp.id = p_period_id;
  if v_offering is null then
    return jsonb_build_object('outcome', 'refused', 'reason', 'period_not_found');
  end if;
  -- Every package of a class shares the seats of its lectures: serialize every
  -- request for the class (then the package), so no two can take the last seat
  -- of a lecture, and a package is taken whole or not at all.
  perform 1 from public.offerings o where o.id = v_offering for no key update;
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
  -- Never two entitlements to the same lecture, through any package; and, as
  -- before, never two packages of one class whose dates overlap.
  if exists (select 1
               from public.bookings b
               join public.booking_periods q on q.id = b.period_id
               join public.period_sessions mine on mine.period_id = q.id
               join public.period_sessions want on want.period_id = p.id
                and want.session_date = mine.session_date and want.start_time = mine.start_time
              where b.student_id = me and q.id <> p.id and q.offering_id = p.offering_id
                and public.booking_holds_seat(b, at_time))
     or exists (select 1 from public.bookings b join public.booking_periods q on q.id = b.period_id
              where b.student_id = me and q.id <> p.id and q.offering_id = p.offering_id
                and q.starts_on <= p.ends_on and p.starts_on <= q.ends_on
                and public.booking_holds_seat(b, at_time)) then
    return jsonb_build_object('outcome', 'refused', 'reason', 'overlapping');
  end if;
  if avail.code <> 'available' then
    return jsonb_build_object('outcome', 'refused', 'reason', avail.code);
  end if;
  -- The price and lectures the student reviewed must still be the real ones.
  select count(*)::int into v_count from public.period_sessions x where x.period_id = p.id;
  if (p_expected_price is not null and p_expected_price <> p.price_piasters)
     or (p_expected_sessions is not null and p_expected_sessions <> v_count) then
    return jsonb_build_object('outcome', 'refused', 'reason', 'terms_changed',
                              'price_piasters', p.price_piasters, 'session_count', v_count);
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

-- Confirming: the class first, then the package, and the seats re-checked at
-- every lecture the package includes.
create or replace function public.decide_booking_checked(p_booking_id uuid, p_confirm boolean, p_reason text default null)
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
begin
  if me is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;
  select * into b from public.bookings where id = p_booking_id;
  if not found then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_found');
  end if;
  select * into p from public.booking_periods where id = b.period_id;
  select bc.center_id into center
    from public.offerings o join public.branches bc on bc.id = o.branch_id
   where o.id = p.offering_id;
  if center is null or not public.is_center_member(center) then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_found');
  end if;
  perform 1 from public.offerings o where o.id = p.offering_id for no key update;
  select * into p from public.booking_periods where id = b.period_id for update;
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
  if public.period_seats_free(p.id, at_time, b.id, true) <= 0 then
    return jsonb_build_object('outcome', 'refused', 'reason', 'no_seats');
  end if;
  update public.bookings
     set status = 'confirmed', decided_at = at_time, decided_by = me
   where id = b.id;
  return jsonb_build_object('outcome', 'decided', 'booking_id', b.id, 'status', 'confirmed');
end;
$$;

create or replace function public.teacher_decide_booking(p_booking_id uuid, p_confirm boolean, p_reason text default null)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  at_time timestamptz := public.app_now();
  b public.bookings;
  p public.booking_periods;
begin
  select * into b from public.bookings x where x.id = p_booking_id;
  select * into p from public.booking_periods x where x.id = b.period_id;
  if b.id is null or public.owns_independent_class(p.offering_id) is null then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_found');
  end if;
  perform 1 from public.offerings o where o.id = p.offering_id for no key update;
  select * into p from public.booking_periods x where x.id = b.period_id for update;
  select * into b from public.bookings x where x.id = p_booking_id for update;
  if b.status <> 'pending' then return jsonb_build_object('outcome', 'refused', 'reason', 'not_pending'); end if;
  if at_time >= b.hold_ends_at then return jsonb_build_object('outcome', 'refused', 'reason', 'expired'); end if;
  if not p_confirm then
    if nullif(btrim(coalesce(p_reason, '')), '') is null then
      return jsonb_build_object('outcome', 'refused', 'reason', 'reason_required');
    end if;
    update public.bookings x set status = 'rejected', ended_by = 'center', reason = btrim(p_reason),
           decided_at = at_time, decided_by = auth.uid() where x.id = b.id;
    return jsonb_build_object('outcome', 'decided', 'booking_id', b.id, 'status', 'rejected');
  end if;
  if public.period_seats_free(p.id, at_time, b.id, true) <= 0 then
    return jsonb_build_object('outcome', 'refused', 'reason', 'no_seats');
  end if;
  begin
    update public.bookings x set status = 'confirmed', decided_at = at_time, decided_by = auth.uid()
     where x.id = b.id;
  exception when check_violation then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_authorized');
  end;
  return jsonb_build_object('outcome', 'decided', 'booking_id', b.id, 'status', 'confirmed');
end;
$$;

-- ---------------------------------------------------------------------------
-- 6. Organizers: checking, previewing and saving packages
-- ---------------------------------------------------------------------------

-- The lectures a weekly timetable gives between two dates.
create function public.package_lectures(p_offering_id text, p_from date, p_to date)
returns table (lecture_date date, start_time time, end_time time)
language sql
stable
security definer
set search_path = ''
as $$
  select d::date, s.start_time, s.end_time
    from public.schedule_slots s
    join generate_series(p_from, p_to, interval '1 day') d on lower(to_char(d, 'FMDay')) = s.day
   where s.offering_id = p_offering_id
$$;

-- One rule set for the preview and the save. NULL = acceptable.
create function public.package_check(
  p_offering_id text, p_kind text, p_starts_on date, p_ends_on date, p_opens_on date, p_closes_on date,
  p_pricing_model text, p_session_price integer, p_price integer, p_year_id text)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  today date := public.cairo_today(public.app_now());
  y public.academic_years;
  v_count integer;
  v_first date;
begin
  if p_kind is null or p_kind not in ('lecture', 'month', 'term', 'year') then return 'invalid_kind'; end if;
  if p_starts_on is null or p_ends_on is null or p_opens_on is null
     or p_ends_on < p_starts_on or p_opens_on > p_starts_on
     or p_ends_on > p_starts_on + 366 or p_ends_on < today then
    return 'invalid_dates';
  end if;
  if p_kind = 'month' and p_ends_on - p_starts_on > 31 then return 'month_too_long'; end if;
  if p_kind in ('term', 'year') then
    if p_year_id is null then return 'academic_year_required'; end if;
    select * into y from public.academic_years a where a.id = p_year_id;
    if not found then return 'academic_year_not_found'; end if;
    if p_starts_on < y.starts_on or p_ends_on > y.ends_on then return 'outside_academic_year'; end if;
  end if;
  if p_pricing_model is null or p_pricing_model not in ('calculated', 'fixed') then return 'invalid_pricing'; end if;
  if p_pricing_model = 'calculated'
     and (p_session_price is null or p_session_price not between 0 and 100000000) then
    return 'invalid_price';
  end if;
  if p_pricing_model = 'fixed' and (p_price is null or p_price not between 0 and 100000000) then
    return 'invalid_price';
  end if;
  if p_session_price is not null and p_session_price not between 0 and 100000000 then return 'invalid_price'; end if;
  if not exists (select 1 from public.schedule_slots s where s.offering_id = p_offering_id) then
    return 'times_missing';
  end if;
  select count(*), min(l.lecture_date) into v_count, v_first
    from public.package_lectures(p_offering_id, p_starts_on, p_ends_on) l;
  if v_count = 0 then return 'no_sessions'; end if;
  if p_closes_on is not null and (p_closes_on < p_opens_on or p_closes_on > v_first) then
    return 'invalid_dates';
  end if;
  if p_pricing_model = 'calculated' and p_session_price::bigint * v_count > 100000000 then
    return 'invalid_price';
  end if;
  return null;
end;
$$;

create function public.package_preview(
  p_offering_id text, p_kind text, p_starts_on date, p_ends_on date, p_opens_on date, p_closes_on date,
  p_pricing_model text, p_session_price_piasters integer, p_price_piasters integer,
  p_academic_year_id text default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_center text := public.offering_center(p_offering_id);
  v_reason text;
  v_count integer;
  v_rate integer;
  v_unit text;
  v_total bigint;
  v_list bigint;
begin
  if auth.uid() is null
     or not (public.is_center_member(v_center) or public.owns_independent_class(p_offering_id) is not null) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  v_reason := public.package_check(p_offering_id, p_kind, p_starts_on, p_ends_on, p_opens_on, p_closes_on,
                                   p_pricing_model, p_session_price_piasters, p_price_piasters, p_academic_year_id);
  if v_reason is not null then
    return jsonb_build_object('reason', v_reason);
  end if;
  select count(*)::int into v_count from public.package_lectures(p_offering_id, p_starts_on, p_ends_on);
  select o.price_piasters, o.price_unit into v_rate, v_unit from public.offerings o where o.id = p_offering_id;
  v_list := case when p_session_price_piasters is null then null else p_session_price_piasters::bigint * v_count end;
  v_total := case when p_pricing_model = 'calculated' then v_list else p_price_piasters end;
  return jsonb_build_object('outcome', 'preview',
    'kind', p_kind, 'pricing_model', p_pricing_model,
    'packages', case when p_kind = 'lecture' then v_count else 1 end,
    'session_count', v_count,
    'session_price_piasters', p_session_price_piasters,
    'total_piasters', v_total,
    'list_price_piasters', v_list,
    'discount_piasters', case when v_list is null then 0 else greatest(v_list - v_total, 0) end,
    'class_rate_piasters', case when v_unit = 'per_session' then v_rate end,
    'class_rate_total_piasters', case when v_unit = 'per_session' then v_rate::bigint * v_count end,
    'lectures', coalesce((
      select jsonb_agg(jsonb_build_object('date', l.lecture_date, 'start', to_char(l.start_time, 'HH24:MI'),
               'end', to_char(l.end_time, 'HH24:MI')) order by l.lecture_date, l.start_time)
        from public.package_lectures(p_offering_id, p_starts_on, p_ends_on) l), '[]'::jsonb));
end;
$$;

create function public.save_package_core(
  p_center text, p_offering_id text, p_period_id text, p_kind text, p_label text,
  p_starts_on date, p_ends_on date, p_opens_on date, p_closes_on date,
  p_pricing_model text, p_session_price integer, p_price integer,
  p_capacity integer, p_bookings_open boolean, p_year_id text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  today date := public.cairo_today(public.app_now());
  v_reason text;
  v_label text := btrim(coalesce(p_label, ''));
  v_demo boolean;
  v_load integer;
  v_old integer;
  v_ids text[] := '{}';
  v_id text;
  v_deadline timestamptz;
  v_first timestamptz;
  v_made integer := 0;
  v_skipped integer := 0;
  e public.booking_periods;
  r record;
  v_year text := p_year_id;
begin
  if char_length(v_label) > 60 or (p_kind <> 'lecture' and char_length(v_label) not between 1 and 80) then
    return jsonb_build_object('reason', 'invalid_label');
  end if;
  v_reason := public.package_check(p_offering_id, p_kind, p_starts_on, p_ends_on, p_opens_on, p_closes_on,
                                   p_pricing_model, p_session_price, p_price, p_year_id);
  if v_reason is not null then return jsonb_build_object('reason', v_reason); end if;
  if p_capacity is null or p_capacity not between 1 and 1000 then
    return jsonb_build_object('reason', 'invalid_quota');
  end if;
  if p_kind in ('lecture', 'month') then v_year := null; end if;

  -- The seats are the class's: never below those already held at any lecture.
  v_load := public.class_lecture_load(p_offering_id, public.app_now());
  if p_capacity < v_load then
    return jsonb_build_object('reason', 'capacity_below_used', 'used', v_load);
  end if;
  v_old := public.lecture_capacity(p_offering_id);
  insert into public.class_capacity (offering_id, seats, updated_by) values (p_offering_id, p_capacity, auth.uid())
  on conflict (offering_id) do update set seats = excluded.seats, updated_at = now(), updated_by = auth.uid();
  if p_capacity is distinct from v_old then
    update public.booking_periods q set quota = p_capacity
     where q.offering_id = p_offering_id and (q.quota = v_old or q.quota > p_capacity);
  end if;
  -- Saving is the organizer confirming the class's seats today.
  update public.booking_periods q set quota_confirmed_on = today where q.offering_id = p_offering_id;
  select o.is_demo into v_demo from public.offerings o where o.id = p_offering_id;

  if p_period_id is null then
    if p_kind = 'lecture' then
      -- One bookable option per lecture; booking closes when the lecture starts.
      for r in select * from public.package_lectures(p_offering_id, p_starts_on, p_ends_on) l
                order by l.lecture_date, l.start_time loop
        if exists (select 1 from public.booking_periods q
                    join public.period_sessions s on s.period_id = q.id
                   where q.offering_id = p_offering_id and q.kind = 'lecture'
                     and s.session_date = r.lecture_date and s.start_time = r.start_time) then
          v_skipped := v_skipped + 1;
          continue;
        end if;
        insert into public.booking_periods (offering_id, kind, label, starts_on, ends_on, opens_on, price_piasters,
                                            quota, quota_confirmed_on, bookings_open, is_demo,
                                            pricing_model, session_price_piasters)
        values (p_offering_id, 'lecture',
                left(coalesce(nullif(v_label, ''), 'Single session') || ' ' || to_char(r.lecture_date, 'DD Mon YYYY')
                     || ' ' || to_char(r.start_time, 'HH24:MI'), 80),
                r.lecture_date, r.lecture_date, least(p_opens_on, r.lecture_date),
                coalesce(p_price, 0), p_capacity, today, coalesce(p_bookings_open, true), coalesce(v_demo, false),
                p_pricing_model, p_session_price)
        returning booking_periods.id into v_id;
        insert into public.period_sessions (period_id, session_date, start_time, end_time)
        values (v_id, r.lecture_date, r.start_time, r.end_time);
        v_ids := v_ids || v_id;
        v_made := v_made + 1;
      end loop;
    else
      select min(public.cairo_instant(l.lecture_date, l.start_time)) into v_first
        from public.package_lectures(p_offering_id, p_starts_on, p_ends_on) l;
      v_deadline := case when p_closes_on is null then null
                         else least(public.cairo_instant(p_closes_on, time '23:59'), v_first) end;
      insert into public.booking_periods (offering_id, kind, label, starts_on, ends_on, opens_on, price_piasters,
                                          quota, quota_confirmed_on, join_deadline, bookings_open, is_demo,
                                          pricing_model, session_price_piasters, academic_year_id)
      values (p_offering_id, p_kind, v_label, p_starts_on, p_ends_on, p_opens_on, coalesce(p_price, 0),
              p_capacity, today, v_deadline, coalesce(p_bookings_open, true), coalesce(v_demo, false),
              p_pricing_model, p_session_price, v_year)
      returning booking_periods.id into v_id;
      insert into public.period_sessions (period_id, session_date, start_time, end_time)
      select v_id, l.lecture_date, l.start_time, l.end_time
        from public.package_lectures(p_offering_id, p_starts_on, p_ends_on) l;
      v_ids := v_ids || v_id;
      v_made := 1;
    end if;
    if v_made = 0 then return jsonb_build_object('reason', 'already_offered'); end if;
  else
    select * into e from public.booking_periods q where q.id = p_period_id and q.offering_id = p_offering_id for update;
    if e.id is null then return jsonb_build_object('reason', 'not_found'); end if;
    if e.kind = 'lecture' and (p_kind <> 'lecture' or p_starts_on is distinct from e.starts_on
                               or p_ends_on is distinct from e.ends_on) then
      return jsonb_build_object('reason', 'invalid_kind');
    end if;
    if e.kind <> 'lecture' and p_kind = 'lecture' then return jsonb_build_object('reason', 'invalid_kind'); end if;
    if (e.kind is distinct from p_kind or e.starts_on is distinct from p_starts_on
        or e.ends_on is distinct from p_ends_on or e.academic_year_id is distinct from v_year)
       and public.period_dates_committed(e.id) then
      return jsonb_build_object('reason', 'dates_committed');
    end if;
    if public.period_price_committed(e.id)
       and (e.pricing_model is distinct from p_pricing_model
            or (p_pricing_model = 'calculated' and e.session_price_piasters is distinct from p_session_price)
            or (p_pricing_model = 'fixed' and e.price_piasters is distinct from p_price)) then
      return jsonb_build_object('reason', 'price_committed');
    end if;
    select min(public.cairo_instant(l.lecture_date, l.start_time)) into v_first
      from public.package_lectures(p_offering_id, p_starts_on, p_ends_on) l;
    v_deadline := case when p_closes_on is null or p_kind = 'lecture' then null
                       else least(public.cairo_instant(p_closes_on, time '23:59'), v_first) end;
    update public.booking_periods q set
        kind = p_kind,
        label = case when p_kind = 'lecture' and v_label = '' then q.label else v_label end,
        starts_on = p_starts_on, ends_on = p_ends_on, opens_on = p_opens_on,
        join_deadline = v_deadline, bookings_open = coalesce(p_bookings_open, true),
        pricing_model = p_pricing_model, session_price_piasters = p_session_price,
        price_piasters = case when p_pricing_model = 'fixed' then p_price else q.price_piasters end,
        academic_year_id = v_year
      where q.id = e.id;
    if e.starts_on is distinct from p_starts_on or e.ends_on is distinct from p_ends_on then
      delete from public.period_sessions s where s.period_id = e.id;
      insert into public.period_sessions (period_id, session_date, start_time, end_time)
      select e.id, l.lecture_date, l.start_time, l.end_time
        from public.package_lectures(p_offering_id, p_starts_on, p_ends_on) l;
    end if;
    v_ids := array[e.id];
    v_made := 0;
  end if;

  perform public.audit(p_center, case when p_period_id is null then 'create' else 'update' end, 'package', v_ids[1],
                       jsonb_build_object('kind', p_kind, 'pricing', p_pricing_model, 'capacity', p_capacity,
                                          'session_price', p_session_price, 'price', p_price,
                                          'packages', coalesce(cardinality(v_ids), 0)));
  return jsonb_build_object('outcome', 'saved', 'period_id', v_ids[1], 'period_ids', to_jsonb(v_ids),
                            'created', v_made, 'skipped', v_skipped);
exception when raise_exception then
  if sqlerrm = 'price_too_large' then return jsonb_build_object('reason', 'invalid_price'); end if;
  raise;
end;
$$;

create function public.center_save_package(
  p_offering_id text, p_period_id text, p_kind text, p_label text,
  p_starts_on date, p_ends_on date, p_opens_on date, p_closes_on date,
  p_pricing_model text, p_session_price_piasters integer, p_price_piasters integer,
  p_seat_capacity integer, p_bookings_open boolean default true, p_academic_year_id text default null)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_center text := public.offering_center(p_offering_id);
begin
  if auth.uid() is null or v_center is null or not public.is_center_member(v_center) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if public.center_listing_frozen(v_center) then
    return jsonb_build_object('reason', 'center_suspended');
  end if;
  -- The lock request_booking takes.
  perform 1 from public.offerings o where o.id = p_offering_id for no key update;
  return public.save_package_core(v_center, p_offering_id, p_period_id, p_kind, p_label, p_starts_on, p_ends_on,
    p_opens_on, p_closes_on, p_pricing_model, p_session_price_piasters, p_price_piasters, p_seat_capacity,
    p_bookings_open, p_academic_year_id);
end;
$$;

create function public.teacher_save_package(
  p_offering_id text, p_period_id text, p_kind text, p_label text,
  p_starts_on date, p_ends_on date, p_opens_on date, p_closes_on date,
  p_pricing_model text, p_session_price_piasters integer, p_price_piasters integer,
  p_bookings_open boolean default true, p_academic_year_id text default null)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_capacity integer;
begin
  if auth.uid() is null or public.owns_independent_class(p_offering_id) is null then
    return jsonb_build_object('reason', 'not_found');
  end if;
  perform public.lock_class_for_edit(p_offering_id);
  if public.class_ever_booked(p_offering_id) then
    if not exists (select 1 from public.class_details d
                    where d.offering_id = p_offering_id and d.review_status = 'approved') then
      return jsonb_build_object('reason', 'not_approved');
    end if;
    if exists (select 1 from public.booking_periods p
                where p.id = p_period_id and p.offering_id = p_offering_id
                  and p.label is distinct from btrim(coalesce(p_label, ''))
                  and p.kind <> 'lecture') then
      return jsonb_build_object('reason', 'content_committed');
    end if;
  end if;
  select d.capacity into v_capacity from public.class_details d where d.offering_id = p_offering_id;
  if v_capacity is null then return jsonb_build_object('reason', 'invalid_quota'); end if;
  return public.save_package_core(null, p_offering_id, p_period_id, p_kind, p_label, p_starts_on, p_ends_on,
    p_opens_on, p_closes_on, p_pricing_model, p_session_price_piasters, p_price_piasters, v_capacity,
    p_bookings_open, p_academic_year_id);
end;
$$;

-- Everything an organizer needs to manage a class's packages.
create function public.class_packages(p_offering_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_center text := public.offering_center(p_offering_id);
  v_independent boolean := public.owns_independent_class(p_offering_id) is not null;
  v_rate integer;
  v_unit text;
begin
  if auth.uid() is null or not (public.is_center_member(v_center) or v_independent) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  select o.price_piasters, o.price_unit into v_rate, v_unit from public.offerings o where o.id = p_offering_id;
  return jsonb_build_object('outcome', 'packages',
    'capacity', public.lecture_capacity(p_offering_id),
    'capacity_floor', public.class_lecture_load(p_offering_id, public.app_now()),
    'capacity_fixed_by_class', v_independent,
    'class_rate_piasters', case when v_unit = 'per_session' then v_rate end,
    'weekly_times', (select count(*) from public.schedule_slots w where w.offering_id = p_offering_id),
    'academic_years', coalesce((
      select jsonb_agg(jsonb_build_object('id', y.id, 'label', y.label, 'starts_on', y.starts_on, 'ends_on', y.ends_on)
               order by y.starts_on) from public.academic_years y), '[]'::jsonb),
    'packages', coalesce((
      select jsonb_agg(public.package_facts(p.id) || jsonb_build_object(
               'id', p.id, 'label', p.label, 'starts_on', p.starts_on, 'ends_on', p.ends_on,
               'opens_on', p.opens_on,
               'closes_on', case when p.join_deadline is null then null
                                 else (p.join_deadline at time zone 'Africa/Cairo')::date end,
               'quota', p.quota, 'used', public.period_seats_used(p.id),
               'seats_free', public.period_seats_free(p.id, public.app_now()),
               'bookings_open', p.bookings_open,
               'availability', (select a.code from public.period_availability(p.id) a),
               'problems', to_jsonb(public.period_own_problems(p.id)),
               'price_locked', public.period_price_committed(p.id),
               'dates_locked', public.period_dates_committed(p.id),
               'class_rate_total_piasters', case when v_unit = 'per_session' then
                  v_rate::bigint * (select count(*) from public.period_sessions s where s.period_id = p.id) end,
               'sessions', coalesce((
                  select jsonb_agg(jsonb_build_object('date', s.session_date, 'start', to_char(s.start_time, 'HH24:MI'),
                           'end', to_char(s.end_time, 'HH24:MI')) order by s.session_date, s.start_time)
                    from public.period_sessions s where s.period_id = p.id), '[]'::jsonb))
             order by p.starts_on, p.kind, p.id)
        from public.booking_periods p where p.offering_id = p_offering_id), '[]'::jsonb));
end;
$$;

-- ---------------------------------------------------------------------------
-- 7. A moved or cancelled lecture changes every package that includes it
-- ---------------------------------------------------------------------------

create or replace function public.center_reschedule_session(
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
  v_offering text;
  v_center text;
  v_ids text[];
  v_id text;
  r jsonb;
begin
  select p.offering_id into v_offering from public.booking_periods p where p.id = p_period_id;
  v_center := public.offering_center(v_offering);
  -- Students still need to hear of a moved lecture; the wording is Thanawia's.
  if public.center_listing_frozen(v_center) and btrim(coalesce(p_reason, '')) <> '' then
    p_reason := 'Changed while the center is under review';
  end if;
  if auth.uid() is null or v_center is null or not public.is_center_member(v_center) then
    return public.center_reschedule_session_unguarded(p_period_id, p_old_date, p_old_start, p_new_date,
      p_new_start, p_new_end, p_reason);
  end if;
  -- The class lock request_booking takes, then every package with this lecture.
  perform 1 from public.offerings o where o.id = v_offering for no key update;
  select array_agg(s.period_id order by s.period_id) into v_ids
    from public.period_sessions s join public.booking_periods q on q.id = s.period_id
   where q.offering_id = v_offering and s.session_date = p_old_date and s.start_time = p_old_start;
  if v_ids is null or not (p_period_id = any (v_ids)) then
    return public.center_reschedule_session_unguarded(p_period_id, p_old_date, p_old_start, p_new_date,
      p_new_start, p_new_end, p_reason);
  end if;
  if p_new_date is not null and exists (
       select 1 from public.period_sessions s join public.booking_periods q on q.id = s.period_id
        where q.offering_id = v_offering and s.session_date = p_new_date and s.start_time = p_new_start) then
    return jsonb_build_object('reason', 'session_exists');
  end if;
  -- A package whose only lecture this is cannot lose it: its bookings must be
  -- handled first (a package needs a lecture).
  if p_new_date is null and btrim(coalesce(p_reason, '')) <> '' and exists (
       select 1 from unnest(v_ids) u(id)
        where (select count(*) from public.period_sessions s where s.period_id = u.id) = 1) then
    return jsonb_build_object('reason', 'last_lecture');
  end if;
  begin
    foreach v_id in array v_ids loop
      r := public.center_reschedule_session_unguarded(v_id, p_old_date, p_old_start, p_new_date,
             p_new_start, p_new_end, p_reason);
      if r ? 'reason' then
        raise exception using message = 'refused:' || (r ->> 'reason'), errcode = 'P0001';
      end if;
    end loop;
  exception when raise_exception then
    if sqlerrm like 'refused:%' then
      return jsonb_build_object('reason', substr(sqlerrm, 9));
    end if;
    raise;
  end;
  return coalesce(r, jsonb_build_object('reason', 'not_found'))
         || jsonb_build_object('packages_changed', cardinality(v_ids));
end;
$$;

-- ---------------------------------------------------------------------------
-- 8. Tickets: never for a class that is delivered online
-- ---------------------------------------------------------------------------

create or replace function public.attendance_block_reason(p_center text, p_booking uuid, p_date date, p_start time)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  b public.bookings;
begin
  select * into b from public.bookings x where x.id = p_booking;
  if b.id is null then return 'not_found'; end if;
  if public.offering_center((select p.offering_id from public.booking_periods p where p.id = b.period_id))
       is distinct from p_center then
    return 'wrong_center';
  end if;
  if b.status <> 'confirmed' then return 'not_confirmed'; end if;
  if not exists (select 1 from public.period_sessions s
                  where s.period_id = b.period_id and s.session_date = p_date and s.start_time = p_start) then
    return 'session_not_found';
  end if;
  if exists (select 1 from public.booking_periods q
               join public.class_details d on d.offering_id = q.offering_id
              where q.id = b.period_id and d.delivery_mode = 'online') then
    return 'online_class';
  end if;
  if public.is_suspended(b.student_id) then return 'not_valid'; end if;
  return null;
end;
$$;

create or replace function public.my_tickets(p_from date, p_to date)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  if me is null or not public.is_active_account() then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if p_from is null or p_to is null or p_to < p_from or p_to - p_from > 60 then
    return jsonb_build_object('reason', 'invalid_range');
  end if;
  return jsonb_build_object('outcome', 'tickets', 'rows', coalesce((
    select jsonb_agg(jsonb_build_object(
        'booking_id', b.id, 'period_id', b.period_id,
        'date', s.session_date, 'start', to_char(s.start_time, 'HH24:MI'), 'end', to_char(s.end_time, 'HH24:MI'),
        'class_title', public.class_title(o), 'center_name', c.name,
        'attendance_status', a.status)
      order by s.session_date, s.start_time)
      from public.bookings b
      join public.booking_periods p on p.id = b.period_id
      join public.offerings o on o.id = p.offering_id
      join public.centers c on c.id = public.offering_center(o.id)
      join public.period_sessions s on s.period_id = p.id and s.session_date between p_from and p_to
      left join public.class_details d on d.offering_id = o.id
      left join public.attendance_records a on a.booking_id = b.id and a.session_date = s.session_date
                                             and a.start_time = s.start_time
     where b.student_id = me and b.status = 'confirmed'
       and coalesce(d.delivery_mode, 'in_person') <> 'online'), '[]'::jsonb));
end;
$$;

-- ---------------------------------------------------------------------------
-- 9. The class booking view (Admin Dashboard) shows each package's facts
-- ---------------------------------------------------------------------------

create or replace function public.class_booking_json(p_offering_id text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select j.v || jsonb_build_object(
    'weekly_times', (select count(*) from public.schedule_slots w where w.offering_id = o.id),
    -- Someone who can accept or decline a request.
    'decider_account', exists (
        select 1 from public.role_grants g join public.branches b on b.center_id = g.center_id
         where b.id = o.branch_id and g.status = 'active' and g.role in ('center_owner', 'center_staff'))
      or exists (
        select 1 from public.class_details d
          join public.role_grants g on g.teacher_id = o.teacher_id and g.role = 'teacher' and g.status = 'active'
         where d.offering_id = o.id and d.hosting <> 'center'),
    'requires_registration', public.offering_center(o.id) is not null and coalesce(
        (select s.requires_registration from public.group_booking_settings s where s.offering_id = o.id), true),
    'registration_open', coalesce(public.registration_open_for(public.offering_center(o.id)), false),
    'periods', coalesce((
        select jsonb_agg(e.item || public.package_facts(e.item ->> 'id') || jsonb_build_object('problems',
                 to_jsonb(public.period_own_problems(e.item ->> 'id'))) order by e.n)
          from jsonb_array_elements(j.v -> 'periods') with ordinality as e(item, n)), '[]'::jsonb))
    from public.offerings o,
         lateral (select public.class_booking_json_basic(o.id) as v) j
   where o.id = p_offering_id
$$;

-- ---------------------------------------------------------------------------
-- 10. Privileges
-- ---------------------------------------------------------------------------

revoke all on function public.lecture_capacity(text) from public, anon, authenticated;
revoke all on function public.lecture_seats_taken(text, date, time, timestamptz, uuid, boolean) from public, anon, authenticated;
revoke all on function public.class_lecture_load(text, timestamptz) from public, anon, authenticated;
revoke all on function public.period_seats_free(text, timestamptz, uuid, boolean) from public, anon, authenticated;
revoke all on function public.set_calculated_price() from public, anon, authenticated;
revoke all on function public.recalculate_prices_after_lecture_change() from public, anon, authenticated;
revoke all on function public.recalculate_prices_after_lecture_insert() from public, anon, authenticated;
revoke all on function public.sync_class_capacity() from public, anon, authenticated;
revoke all on function public.follow_class_capacity() from public, anon, authenticated;
revoke all on function public.agree_booking_terms() from public, anon, authenticated;
revoke all on function public.keep_agreed_terms() from public, anon, authenticated;
revoke all on function public.package_facts(text) from public, anon, authenticated;
revoke all on function public.package_lectures(text, date, date) from public, anon, authenticated;
revoke all on function public.package_check(text, text, date, date, date, date, text, integer, integer, text)
  from public, anon, authenticated;
revoke all on function public.save_package_core(text, text, text, text, text, date, date, date, date, text,
  integer, integer, integer, boolean, text) from public, anon, authenticated;

revoke all on function public.request_booking(text, text, integer, integer) from public, anon;
grant execute on function public.request_booking(text, text, integer, integer) to authenticated;
revoke all on function public.booking_quote(text) from public, anon;
grant execute on function public.booking_quote(text) to authenticated;
revoke all on function public.package_preview(text, text, date, date, date, date, text, integer, integer, text)
  from public, anon;
grant execute on function public.package_preview(text, text, date, date, date, date, text, integer, integer, text)
  to authenticated;
revoke all on function public.center_save_package(text, text, text, text, date, date, date, date, text, integer,
  integer, integer, boolean, text) from public, anon;
grant execute on function public.center_save_package(text, text, text, text, date, date, date, date, text, integer,
  integer, integer, boolean, text) to authenticated;
revoke all on function public.teacher_save_package(text, text, text, text, date, date, date, date, text, integer,
  integer, boolean, text) from public, anon;
grant execute on function public.teacher_save_package(text, text, text, text, date, date, date, date, text, integer,
  integer, boolean, text) to authenticated;
revoke all on function public.class_packages(text) from public, anon;
grant execute on function public.class_packages(text) to authenticated;

-- The functions replaced above (period_availability, period_own_problems, decide_booking_checked,
-- teacher_decide_booking, center_reschedule_session, my_tickets, attendance_block_reason, class_booking_json)
-- keep the privileges they already had.
