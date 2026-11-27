-- Thanawia: center management from the Center Dashboard (Phase 4A/4B).
--
-- WHAT THIS ADDS
-- Server functions through which an authorized center member manages its own
-- classes ("offerings"), their grades, weekly times, booking settings, booking
-- periods and seat quotas, its branches and its registration policy, plus an
-- audit log of every change. Clients still write no table directly (RLS and
-- grants unchanged): each function checks is_center_member() for the center
-- that owns the record, validates the input and answers with a JSON object
-- {"outcome": ...} or {"reason": ...}, like the booking functions.
--
-- RULES KEPT
-- * One booking engine: periods and quotas feed the existing request_booking /
--   decide_booking / period_availability; nothing here books or decides.
-- * A real (non-demo) group still cannot open bookings without a written
--   agreement reference (group_booking_settings constraint); new records of a
--   demo center are demo records.
-- * A quota never goes below the seats already used (confirmed + live holds),
--   checked under the same period row lock request_booking takes.
-- * Classes are archived (unlisted), never deleted; branches likewise.
-- * Publishing still requires an active teacher assignment (validate_offering).
-- * Center classes are in person at one of the center's branches (an online
--   offering has no center link in this model; teachers manage those later).

begin;

-- ---------------------------------------------------------------------------
-- Audit log (read by the center's owners; written only by these functions)
-- ---------------------------------------------------------------------------
create table public.audit_log (
  id bigint generated always as identity primary key,
  at timestamptz not null default now(),
  actor uuid references auth.users (id) on delete set null,
  center_id text references public.centers (id) on delete cascade,
  action text not null,
  entity text not null,
  entity_id text,
  details jsonb not null default '{}'::jsonb
);
create index audit_log_center_at on public.audit_log (center_id, at desc);
alter table public.audit_log enable row level security;
revoke all on public.audit_log from anon, authenticated;
grant select on public.audit_log to authenticated;

create function public.is_center_owner(p_center_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_admin() or exists (
    select 1 from public.role_grants g
     where g.account_id = auth.uid() and g.status = 'active'
       and g.role = 'center_owner' and g.center_id = p_center_id
  )
$$;

create policy "center owners read their audit log" on public.audit_log
  for select to authenticated using (public.is_center_owner(center_id));

create function public.audit(p_center_id text, p_action text, p_entity text, p_entity_id text, p_details jsonb)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.audit_log (actor, center_id, action, entity, entity_id, details)
  values (auth.uid(), p_center_id, p_action, p_entity, p_entity_id, coalesce(p_details, '{}'::jsonb))
$$;

-- The center that owns a class (through its branch), or null.
create function public.offering_center(p_offering_id text)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select b.center_id from public.offerings o join public.branches b on b.id = o.branch_id
   where o.id = p_offering_id
$$;

-- Seats a period has given away now: confirmed bookings and live holds.
create function public.period_seats_used(p_period_id text)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)::int from public.bookings b
   where b.period_id = p_period_id and public.booking_holds_seat(b, public.app_now())
$$;

-- ---------------------------------------------------------------------------
-- Classes (offerings) and their grades
-- ---------------------------------------------------------------------------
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
  demo boolean;
  existing public.offerings;
  v_id text;
  v_label text := nullif(btrim(coalesce(p_group_label, '')), '');
  today date := public.cairo_today(public.app_now());
begin
  if auth.uid() is null or not public.is_center_member(p_center_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  select c.is_demo into demo from public.centers c where c.id = p_center_id;
  if not exists (select 1 from public.branches b where b.id = p_branch_id and b.center_id = p_center_id) then
    return jsonb_build_object('reason', 'invalid_branch');
  end if;
  if not exists (select 1 from public.teacher_center_affiliations a
                  where a.teacher_id = p_teacher_id and a.center_id = p_center_id and a.status = 'active') then
    return jsonb_build_object('reason', 'teacher_not_assigned');
  end if;
  if not exists (select 1 from public.subjects s where s.id = p_subject_id) then
    return jsonb_build_object('reason', 'invalid_subject');
  end if;
  if p_grade_ids is null or cardinality(p_grade_ids) = 0
     or exists (select 1 from unnest(p_grade_ids) g where not exists (select 1 from public.grades x where x.id = g)) then
    return jsonb_build_object('reason', 'invalid_grades');
  end if;
  if (p_price_piasters is null) <> (p_price_unit is null)
     or (p_price_piasters is not null and (p_price_piasters < 0 or p_price_piasters > 100000000))
     or (p_price_unit is not null and p_price_unit not in ('per_session', 'per_month')) then
    return jsonb_build_object('reason', 'invalid_price');
  end if;
  if v_label is not null and char_length(v_label) > 60 then
    return jsonb_build_object('reason', 'invalid_label');
  end if;

  if p_offering_id is null then
    insert into public.offerings (teacher_id, branch_id, subject_id, group_label, price_piasters,
                                  price_unit, price_verified_on, verified_on,
                                  center_handles_inquiries, status, is_demo)
    values (p_teacher_id, p_branch_id, p_subject_id, v_label, p_price_piasters, p_price_unit,
            case when p_price_piasters is null then null else today end, today,
            coalesce(p_center_handles_inquiries, false), 'draft', coalesce(demo, false))
    returning offerings.id into v_id;
  else
    select * into existing from public.offerings o where o.id = p_offering_id for update;
    if not found or public.offering_center(p_offering_id) is distinct from p_center_id then
      return jsonb_build_object('reason', 'not_found');
    end if;
    v_id := p_offering_id;
    update public.offerings o set
      teacher_id = p_teacher_id, branch_id = p_branch_id, subject_id = p_subject_id,
      group_label = v_label, price_piasters = p_price_piasters, price_unit = p_price_unit,
      price_verified_on = case when p_price_piasters is null then null else today end,
      verified_on = today, center_handles_inquiries = coalesce(p_center_handles_inquiries, false),
      updated_at = now()
     where o.id = p_offering_id;
  end if;

  -- The grades follow the form: keep the chosen ones, drop the others.
  delete from public.offering_grades g where g.offering_id = v_id and not (g.grade_id = any (p_grade_ids));
  insert into public.offering_grades (offering_id, grade_id)
  select v_id, g from unnest(p_grade_ids) g on conflict do nothing;

  perform public.audit(p_center_id, case when p_offering_id is null then 'create' else 'update' end,
                       'offering', v_id, jsonb_build_object('teacher_id', p_teacher_id, 'branch_id', p_branch_id));
  return jsonb_build_object('outcome', 'saved', 'offering_id', v_id);
end;
$$;

-- Draft, published (listed for students) or unlisted (archived). Publishing
-- needs grades, weekly times and a price; validate_offering also requires the
-- teacher's active assignment.
create function public.center_set_offering_status(p_offering_id text, p_status text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  center text := public.offering_center(p_offering_id);
begin
  if auth.uid() is null or center is null or not public.is_center_member(center) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if p_status not in ('draft', 'published', 'unlisted') then
    return jsonb_build_object('reason', 'invalid_status');
  end if;
  if p_status = 'published' then
    if not exists (select 1 from public.offering_grades g where g.offering_id = p_offering_id) then
      return jsonb_build_object('reason', 'grades_missing');
    end if;
    if not exists (select 1 from public.schedule_slots s where s.offering_id = p_offering_id) then
      return jsonb_build_object('reason', 'times_missing');
    end if;
    if exists (select 1 from public.offerings o where o.id = p_offering_id and o.price_piasters is null) then
      return jsonb_build_object('reason', 'price_missing');
    end if;
  end if;
  begin
    update public.offerings o set status = p_status, updated_at = now() where o.id = p_offering_id;
  exception when others then
    return jsonb_build_object('reason', 'teacher_not_assigned');
  end;
  perform public.audit(center, 'set_status', 'offering', p_offering_id, jsonb_build_object('status', p_status));
  return jsonb_build_object('outcome', 'saved', 'status', p_status);
end;
$$;

-- ---------------------------------------------------------------------------
-- Weekly lecture times, with conflict detection
-- ---------------------------------------------------------------------------
-- p_slots: [{"day": "sunday", "start": "18:00", "end": "20:00"}, ...]. Times
-- are Africa/Cairo wall-clock times. Refused when two slots of the class
-- overlap, or when the teacher already teaches at that time in another listed
-- or draft class (any center: one teacher, one timetable). Existing booking
-- periods keep their explicit sessions; their changes go through
-- center_reschedule_session.
create function public.center_set_slots(p_offering_id text, p_slots jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  center text := public.offering_center(p_offering_id);
  teacher text;
  clash record;
begin
  if auth.uid() is null or center is null or not public.is_center_member(center) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if jsonb_typeof(p_slots) is distinct from 'array' or jsonb_array_length(p_slots) > 14 then
    return jsonb_build_object('reason', 'invalid_times');
  end if;
  begin
    create temporary table if not exists pg_temp.new_slots (rn int, day text, start_time time, end_time time) on commit drop;
    truncate pg_temp.new_slots;
    insert into pg_temp.new_slots
    select (row_number() over ())::int, s ->> 'day', (s ->> 'start')::time, (s ->> 'end')::time
      from jsonb_array_elements(p_slots) s;
  exception when others then
    return jsonb_build_object('reason', 'invalid_times');
  end;
  if exists (select 1 from pg_temp.new_slots
              where day not in ('saturday', 'sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday')
                 or start_time is null or end_time is null or end_time <= start_time) then
    return jsonb_build_object('reason', 'invalid_times');
  end if;
  if exists (select 1 from pg_temp.new_slots a join pg_temp.new_slots b
               on a.day = b.day and a.rn < b.rn
              and a.start_time < b.end_time and b.start_time < a.end_time) then
    return jsonb_build_object('reason', 'times_overlap');
  end if;
  select o.teacher_id into teacher from public.offerings o where o.id = p_offering_id;
  select o.id, coalesce(o.group_label, ''), s.day, s.start_time, s.end_time into clash
    from pg_temp.new_slots n
    join public.schedule_slots s on s.day = n.day and s.start_time < n.end_time and n.start_time < s.end_time
    join public.offerings o on o.id = s.offering_id
   where o.teacher_id = teacher and o.id <> p_offering_id and o.status in ('draft', 'published')
   limit 1;
  if found then
    return jsonb_build_object('reason', 'teacher_busy', 'offering_id', clash.id,
                              'day', clash.day, 'start', clash.start_time, 'end', clash.end_time);
  end if;
  delete from public.schedule_slots s where s.offering_id = p_offering_id;
  insert into public.schedule_slots (offering_id, day, start_time, end_time)
  select p_offering_id, n.day, n.start_time, n.end_time from pg_temp.new_slots n;
  perform public.audit(center, 'set_times', 'offering', p_offering_id, jsonb_build_object('slots', p_slots));
  return jsonb_build_object('outcome', 'saved');
end;
$$;

-- ---------------------------------------------------------------------------
-- Booking settings, periods and seat quotas
-- ---------------------------------------------------------------------------
create function public.center_set_booking_settings(p_offering_id text, p_enabled boolean, p_requires_registration boolean)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  center text := public.offering_center(p_offering_id);
  demo boolean;
begin
  if auth.uid() is null or center is null or not public.is_center_member(center) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  select o.is_demo into demo from public.offerings o where o.id = p_offering_id;
  begin
    insert into public.group_booking_settings (offering_id, bookings_enabled, requires_registration, is_demo)
    values (p_offering_id, coalesce(p_enabled, false), coalesce(p_requires_registration, true), demo)
    on conflict (offering_id) do update
      set bookings_enabled = excluded.bookings_enabled,
          requires_registration = excluded.requires_registration;
  exception when check_violation then
    -- A real group opens only with a written center agreement (RB-16, D1).
    return jsonb_build_object('reason', 'agreement_required');
  end;
  perform public.audit(center, 'booking_settings', 'offering', p_offering_id,
                       jsonb_build_object('enabled', p_enabled, 'requires_registration', p_requires_registration));
  return jsonb_build_object('outcome', 'saved');
end;
$$;

-- Creates or edits a booking period. A new period gets one session per weekly
-- time between its first and last day (explicit sessions, as the student
-- Schedule reads them). Saving confirms the quota today (the staff member is
-- vouching for it), and a quota below the seats already used is refused.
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
  center text := public.offering_center(p_offering_id);
  demo boolean;
  v_id text;
  used integer;
  today date := public.cairo_today(public.app_now());
  v_label text := btrim(coalesce(p_label, ''));
  sessions integer;
begin
  if auth.uid() is null or center is null or not public.is_center_member(center) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if p_kind not in ('month', 'course') or char_length(v_label) not between 1 and 80
     or p_starts_on is null or p_ends_on is null or p_opens_on is null
     or p_ends_on < p_starts_on or p_opens_on > p_starts_on
     or p_ends_on > p_starts_on + 366 or p_ends_on < today then
    return jsonb_build_object('reason', 'invalid_dates');
  end if;
  if p_price_piasters is null or p_price_piasters < 0 or p_price_piasters > 100000000 then
    return jsonb_build_object('reason', 'invalid_price');
  end if;
  if p_quota is null or p_quota < 0 or p_quota > 1000 then
    return jsonb_build_object('reason', 'invalid_quota');
  end if;
  select o.is_demo into demo from public.offerings o where o.id = p_offering_id;

  if p_period_id is null then
    if not exists (select 1 from public.schedule_slots s where s.offering_id = p_offering_id) then
      return jsonb_build_object('reason', 'times_missing');
    end if;
    insert into public.booking_periods (offering_id, kind, label, starts_on, ends_on, opens_on, price_piasters,
                                        quota, quota_confirmed_on, bookings_open, is_demo)
    values (p_offering_id, p_kind, v_label, p_starts_on, p_ends_on, p_opens_on, p_price_piasters,
            p_quota, today, coalesce(p_bookings_open, true), coalesce(demo, false))
    returning booking_periods.id into v_id;
    insert into public.period_sessions (period_id, session_date, start_time, end_time)
    select v_id, d::date, s.start_time, s.end_time
      from public.schedule_slots s
      join generate_series(p_starts_on, p_ends_on, interval '1 day') d
        on lower(to_char(d, 'FMDay')) = s.day
     where s.offering_id = p_offering_id
    on conflict do nothing;
    get diagnostics sessions = row_count;
    if sessions = 0 then
      raise exception 'no_sessions';
    end if;
  else
    -- The same row lock request_booking takes: no booking slips in between the
    -- count and the new quota.
    perform 1 from public.booking_periods p where p.id = p_period_id and p.offering_id = p_offering_id for update;
    if not found then
      return jsonb_build_object('reason', 'not_found');
    end if;
    used := public.period_seats_used(p_period_id);
    if p_quota < used then
      return jsonb_build_object('reason', 'quota_below_used', 'used', used);
    end if;
    v_id := p_period_id;
    update public.booking_periods p set
      kind = p_kind, label = v_label, opens_on = p_opens_on, price_piasters = p_price_piasters,
      quota = p_quota, quota_confirmed_on = today, bookings_open = coalesce(p_bookings_open, true)
     where p.id = p_period_id;
    -- The first and last day are not moved once sessions exist: sessions move
    -- one by one (center_reschedule_session) so students see each change.
    if exists (select 1 from public.booking_periods p where p.id = p_period_id
                  and (p.starts_on <> p_starts_on or p.ends_on <> p_ends_on)) then
      raise exception 'dates_fixed';
    end if;
  end if;
  perform public.audit(center, case when p_period_id is null then 'create' else 'update' end, 'period', v_id,
                       jsonb_build_object('quota', p_quota, 'label', v_label));
  return jsonb_build_object('outcome', 'saved', 'period_id', v_id);
exception
  when raise_exception then
    return jsonb_build_object('reason', case when sqlerrm = 'dates_fixed' then 'dates_fixed' else 'no_sessions' end);
end;
$$;

-- Moves or cancels one session of a period (a lecture change). Students with a
-- booking see the new date at once (their Schedule reads the sessions); the
-- change is kept in session_changes for their notifications.
create table public.session_changes (
  id bigint generated always as identity primary key,
  period_id text not null references public.booking_periods (id) on delete cascade,
  old_date date not null,
  old_start time not null,
  new_date date,
  new_start time,
  new_end time,
  reason text,
  changed_at timestamptz not null default now(),
  is_demo boolean not null default false
);
create index session_changes_period on public.session_changes (period_id, changed_at desc);
alter table public.session_changes enable row level security;
revoke all on public.session_changes from anon, authenticated;
grant select on public.session_changes to authenticated;
create policy "booked students and center members read session changes" on public.session_changes
  for select to authenticated using (
    exists (select 1 from public.bookings b where b.period_id = session_changes.period_id
             and b.student_id = auth.uid() and b.status in ('pending', 'confirmed'))
    or public.is_center_member(public.offering_center(
         (select p.offering_id from public.booking_periods p where p.id = session_changes.period_id)))
  );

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
  offering text;
  center text;
  demo boolean;
  today date := public.cairo_today(public.app_now());
  cancel boolean := p_new_date is null;
begin
  select p.offering_id, p.is_demo into offering, demo from public.booking_periods p where p.id = p_period_id;
  center := public.offering_center(offering);
  if auth.uid() is null or center is null or not public.is_center_member(center) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if char_length(btrim(coalesce(p_reason, ''))) = 0 then
    return jsonb_build_object('reason', 'reason_required');
  end if;
  if not exists (select 1 from public.period_sessions s where s.period_id = p_period_id
                  and s.session_date = p_old_date and s.start_time = p_old_start) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if p_old_date < today then
    return jsonb_build_object('reason', 'session_past');
  end if;
  if not cancel and (p_new_date < today or p_new_start is null or p_new_end is null or p_new_end <= p_new_start) then
    return jsonb_build_object('reason', 'invalid_times');
  end if;
  delete from public.period_sessions s
   where s.period_id = p_period_id and s.session_date = p_old_date and s.start_time = p_old_start;
  if not cancel then
    begin
      insert into public.period_sessions (period_id, session_date, start_time, end_time)
      values (p_period_id, p_new_date, p_new_start, p_new_end);
    exception when unique_violation then
      raise exception 'session_exists';
    end;
  end if;
  insert into public.session_changes (period_id, old_date, old_start, new_date, new_start, new_end, reason, is_demo)
  values (p_period_id, p_old_date, p_old_start, p_new_date, p_new_start, p_new_end, btrim(p_reason), coalesce(demo, false));
  perform public.audit(center, case when cancel then 'cancel_session' else 'move_session' end, 'period', p_period_id,
                       jsonb_build_object('old_date', p_old_date, 'new_date', p_new_date, 'reason', btrim(p_reason)));
  return jsonb_build_object('outcome', case when cancel then 'canceled' else 'moved' end);
exception
  when raise_exception then
    return jsonb_build_object('reason', 'session_exists');
end;
$$;

-- ---------------------------------------------------------------------------
-- Branches and the registration policy
-- ---------------------------------------------------------------------------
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
  demo boolean;
  v_id text;
  v_name text := btrim(coalesce(p_name, ''));
begin
  if auth.uid() is null or not public.is_center_member(p_center_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if char_length(v_name) not between 1 and 120
     or not exists (select 1 from public.areas a where a.id = p_area_id)
     or char_length(coalesce(p_address, '')) > 300 or char_length(coalesce(p_opening_information, '')) > 300
     or p_status not in ('draft', 'published', 'unlisted') then
    return jsonb_build_object('reason', 'invalid_branch');
  end if;
  select c.is_demo into demo from public.centers c where c.id = p_center_id;
  if p_branch_id is null then
    insert into public.branches (center_id, name, area_id, address, opening_information, sort_order,
                                 verified_on, status, is_demo)
    values (p_center_id, v_name, p_area_id, nullif(btrim(coalesce(p_address, '')), ''),
            nullif(btrim(coalesce(p_opening_information, '')), ''),
            (select coalesce(max(b.sort_order), 0) + 1 from public.branches b where b.center_id = p_center_id),
            public.cairo_today(public.app_now()), p_status, coalesce(demo, false))
    returning branches.id into v_id;
  else
    if not exists (select 1 from public.branches b where b.id = p_branch_id and b.center_id = p_center_id) then
      return jsonb_build_object('reason', 'not_found');
    end if;
    -- A branch with listed classes is not archived under them: archive the
    -- classes first, so students never see a class at a hidden branch.
    if p_status <> 'published' and exists (select 1 from public.offerings o
         where o.branch_id = p_branch_id and o.status = 'published') then
      return jsonb_build_object('reason', 'branch_has_classes');
    end if;
    v_id := p_branch_id;
    update public.branches b set name = v_name, area_id = p_area_id,
      address = nullif(btrim(coalesce(p_address, '')), ''),
      opening_information = nullif(btrim(coalesce(p_opening_information, '')), ''),
      status = p_status, verified_on = public.cairo_today(public.app_now()), updated_at = now()
     where b.id = p_branch_id;
  end if;
  perform public.audit(p_center_id, case when p_branch_id is null then 'create' else 'update' end,
                       'branch', v_id, jsonb_build_object('status', p_status));
  return jsonb_build_object('outcome', 'saved', 'branch_id', v_id);
end;
$$;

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
  demo boolean;
begin
  if auth.uid() is null or not public.is_center_owner(p_center_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if not exists (select 1 from public.academic_years y where y.id = p_academic_year_id)
     or p_opens_on is null or p_closes_on is null or p_closes_on < p_opens_on
     or (p_fee_piasters is not null and (p_fee_piasters < 0 or p_fee_piasters > 100000000))
     or p_submission_limit not between 1 and 10 or p_hold_hours not between 12 and 72
     or p_cancel_notice_hours not between 24 and 336 then
    return jsonb_build_object('reason', 'invalid_policy');
  end if;
  select c.is_demo into demo from public.centers c where c.id = p_center_id;
  insert into public.registration_policies (center_id, academic_year_id, enabled, opens_on, closes_on,
      fee_piasters, submission_limit, hold_hours, cancel_notice_hours, is_demo)
  values (p_center_id, p_academic_year_id, coalesce(p_enabled, false), p_opens_on, p_closes_on,
      p_fee_piasters, p_submission_limit, p_hold_hours, p_cancel_notice_hours, coalesce(demo, false))
  on conflict (center_id, academic_year_id) do update set
      enabled = excluded.enabled, opens_on = excluded.opens_on, closes_on = excluded.closes_on,
      fee_piasters = excluded.fee_piasters, submission_limit = excluded.submission_limit,
      hold_hours = excluded.hold_hours, cancel_notice_hours = excluded.cancel_notice_hours;
  perform public.audit(p_center_id, 'set_policy', 'registration_policy', p_academic_year_id,
                       jsonb_build_object('enabled', p_enabled));
  return jsonb_build_object('outcome', 'saved');
end;
$$;

-- ---------------------------------------------------------------------------
-- Grants: signed-in accounts may call the functions (each checks the center);
-- nobody else. The helpers stay internal.
-- ---------------------------------------------------------------------------
revoke all on function public.audit(text, text, text, text, jsonb) from public, anon, authenticated;
revoke all on function public.offering_center(text) from public, anon;
revoke all on function public.period_seats_used(text) from public, anon, authenticated;
revoke all on function public.is_center_owner(text) from public, anon;
grant execute on function public.offering_center(text) to authenticated;
grant execute on function public.is_center_owner(text) to authenticated;
revoke all on function public.center_save_offering(text, text, text, text, text, text, integer, text, text[], boolean) from public, anon;
revoke all on function public.center_set_offering_status(text, text) from public, anon;
revoke all on function public.center_set_slots(text, jsonb) from public, anon;
revoke all on function public.center_set_booking_settings(text, boolean, boolean) from public, anon;
revoke all on function public.center_save_period(text, text, text, text, date, date, date, integer, integer, boolean) from public, anon;
revoke all on function public.center_reschedule_session(text, date, time, date, time, time, text) from public, anon;
revoke all on function public.center_save_branch(text, text, text, text, text, text, text) from public, anon;
revoke all on function public.center_set_registration_policy(text, text, boolean, date, date, integer, integer, integer, integer) from public, anon;
grant execute on function public.center_save_offering(text, text, text, text, text, text, integer, text, text[], boolean) to authenticated;
grant execute on function public.center_set_offering_status(text, text) to authenticated;
grant execute on function public.center_set_slots(text, jsonb) to authenticated;
grant execute on function public.center_set_booking_settings(text, boolean, boolean) to authenticated;
grant execute on function public.center_save_period(text, text, text, text, date, date, date, integer, integer, boolean) to authenticated;
grant execute on function public.center_reschedule_session(text, date, time, date, time, time, text) to authenticated;
grant execute on function public.center_save_branch(text, text, text, text, text, text, text) to authenticated;
grant execute on function public.center_set_registration_policy(text, text, boolean, date, date, integer, integer, integer, integer) to authenticated;

commit;
