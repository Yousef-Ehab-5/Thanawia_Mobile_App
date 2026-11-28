-- Thanawia: the Teacher Dashboard (Phase 5).
--
-- WHAT THIS ADDS
-- Teachers act only through these SECURITY DEFINER functions, each checking an
-- ACTIVE `teacher` grant for the teacher record (public.is_teacher_account).
-- They read the tables the student app and the Center Dashboard already use;
-- nothing here is a second schedule, booking or affiliation system.
-- * teacher_classes: the teacher's groups at every center with their weekly
--   times, grades, booking periods, quota and seats (confirmed bookings, live
--   holds and seats left through the same period_availability as students).
-- * teacher_schedule: the lectures in a date range, from period_sessions, with
--   the moves and cancellations recorded in session_changes (Africa/Cairo).
-- * teacher_roster: the students with a CONFIRMED booking in the teacher's own
--   groups, for periods that have not ended: display name (first and last
--   name), grade, group, period and confirmation date. No contact details,
--   birth dates, guardians or registrations. A canceled, rejected, pending or
--   expired booking is not in it.
-- * teacher_affiliations: the centers that asked for or have the teacher, with
--   dates; decisions still go through decide_teacher_assignment (migration 10).
-- * teacher_save_profile: the teacher's public biography (`about`) and photo
--   (a file of the teacher's own folder in teacher-photos). The name, subject,
--   status and verification stay with Thanawia.
-- * teacher_overview / teacher_report: figures computed from the same rows.
--   "Students" are UNIQUE accounts with a confirmed booking; "enrollments" are
--   confirmed bookings (one per student and booking period).
-- * teacher_events: an in-app feed written by triggers (affiliation requests
--   and decisions, confirmed and canceled enrollments, moved and canceled
--   lectures, class changes). It holds no student data, each teacher reads only
--   their own rows, and it is in the Realtime publication so the dashboard
--   hears a signal and reads again through the functions. No push or email.

begin;

-- ---------------------------------------------------------------------------
-- The event feed
-- ---------------------------------------------------------------------------
create table public.teacher_events (
  id bigint generated always as identity primary key,
  teacher_id text not null references public.teachers (id) on delete cascade,
  kind text not null check (kind in (
    'affiliation_requested', 'affiliation_accepted', 'affiliation_declined',
    'affiliation_withdrawn', 'affiliation_ended',
    'enrollment_confirmed', 'enrollment_canceled',
    'lecture_moved', 'lecture_canceled',
    'class_assigned', 'class_removed', 'class_status', 'class_times')),
  center_id text references public.centers (id) on delete cascade,
  offering_id text references public.offerings (id) on delete cascade,
  period_id text references public.booking_periods (id) on delete cascade,
  details jsonb not null default '{}'::jsonb,
  at timestamptz not null default now()
);
create index teacher_events_teacher_at on public.teacher_events (teacher_id, at desc);
alter table public.teacher_events enable row level security;
revoke all on public.teacher_events from anon, authenticated;
grant select on public.teacher_events to authenticated;
create policy "teachers read their own events" on public.teacher_events
  for select to authenticated using (public.is_teacher_account(teacher_id));

-- Triggers (SECURITY DEFINER: they write the feed whoever made the change).
create function public.teacher_event_from_affiliation()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_kind text;
  v_by_teacher boolean;
begin
  if new.status = 'pending' and (tg_op = 'INSERT' or old.status <> 'pending') then
    v_kind := 'affiliation_requested';
  elsif tg_op = 'UPDATE' and old.status = 'pending' and new.status = 'active' then
    v_kind := 'affiliation_accepted';
  elsif tg_op = 'UPDATE' and old.status = 'pending' and new.status = 'ended' then
    v_by_teacher := exists (select 1 from public.role_grants g
                             where g.account_id = new.decided_by and g.role = 'teacher'
                               and g.teacher_id = new.teacher_id);
    v_kind := case when v_by_teacher then 'affiliation_declined' else 'affiliation_withdrawn' end;
  elsif tg_op = 'UPDATE' and old.status = 'active' and new.status = 'ended' then
    v_kind := 'affiliation_ended';
  end if;
  if v_kind is not null then
    insert into public.teacher_events (teacher_id, kind, center_id)
    values (new.teacher_id, v_kind, new.center_id);
  end if;
  return null;
end;
$$;
create trigger teacher_events_affiliation
  after insert or update of status on public.teacher_center_affiliations
  for each row execute function public.teacher_event_from_affiliation();

create function public.teacher_event_from_booking()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_kind text;
  v_teacher text;
  v_offering text;
  v_center text;
begin
  if old.status = 'pending' and new.status = 'confirmed' then
    v_kind := 'enrollment_confirmed';
  elsif old.status = 'confirmed' and new.status = 'canceled' then
    v_kind := 'enrollment_canceled';
  else
    return null;
  end if;
  select o.teacher_id, o.id, b.center_id into v_teacher, v_offering, v_center
    from public.booking_periods p
    join public.offerings o on o.id = p.offering_id
    left join public.branches b on b.id = o.branch_id
   where p.id = new.period_id;
  -- Who ended it (student or center), never who the student is.
  insert into public.teacher_events (teacher_id, kind, center_id, offering_id, period_id, details)
  values (v_teacher, v_kind, v_center, v_offering, new.period_id,
          case when v_kind = 'enrollment_canceled'
               then jsonb_build_object('by', coalesce(new.ended_by, 'center')) else '{}'::jsonb end);
  return null;
end;
$$;
create trigger teacher_events_booking
  after update of status on public.bookings
  for each row when (old.status is distinct from new.status)
  execute function public.teacher_event_from_booking();

create function public.teacher_event_from_session_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.teacher_events (teacher_id, kind, center_id, offering_id, period_id, details)
  select o.teacher_id,
         case when new.new_date is null then 'lecture_canceled' else 'lecture_moved' end,
         b.center_id, o.id, new.period_id,
         jsonb_build_object('old_date', new.old_date, 'old_start', to_char(new.old_start, 'HH24:MI'),
                            'new_date', new.new_date, 'new_start', to_char(new.new_start, 'HH24:MI'),
                            'new_end', to_char(new.new_end, 'HH24:MI'), 'reason', new.reason)
    from public.booking_periods p
    join public.offerings o on o.id = p.offering_id
    left join public.branches b on b.id = o.branch_id
   where p.id = new.period_id;
  return null;
end;
$$;
create trigger teacher_events_session_change
  after insert on public.session_changes
  for each row execute function public.teacher_event_from_session_change();

create function public.teacher_event_from_offering()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_center text;
  v_old_center text;
begin
  select b.center_id into v_center from public.branches b where b.id = new.branch_id;
  if tg_op = 'INSERT' then
    insert into public.teacher_events (teacher_id, kind, center_id, offering_id, details)
    values (new.teacher_id, 'class_assigned', v_center, new.id, jsonb_build_object('status', new.status));
  elsif new.teacher_id is distinct from old.teacher_id then
    select b.center_id into v_old_center from public.branches b where b.id = old.branch_id;
    insert into public.teacher_events (teacher_id, kind, center_id, offering_id)
    values (old.teacher_id, 'class_removed', v_old_center, new.id);
    insert into public.teacher_events (teacher_id, kind, center_id, offering_id, details)
    values (new.teacher_id, 'class_assigned', v_center, new.id, jsonb_build_object('status', new.status));
  elsif new.status is distinct from old.status then
    insert into public.teacher_events (teacher_id, kind, center_id, offering_id, details)
    values (new.teacher_id, 'class_status', v_center, new.id,
            jsonb_build_object('from', old.status, 'to', new.status));
  end if;
  return null;
end;
$$;
create trigger teacher_events_offering
  after insert or update of teacher_id, status on public.offerings
  for each row execute function public.teacher_event_from_offering();

-- Weekly times are replaced as a set (center_set_slots): one event per class
-- and statement, not one per time.
create function public.teacher_event_from_slots()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.teacher_events (teacher_id, kind, center_id, offering_id)
  select o.teacher_id, 'class_times', b.center_id, o.id
    from (select distinct offering_id from added) a
    join public.offerings o on o.id = a.offering_id
    left join public.branches b on b.id = o.branch_id;
  return null;
end;
$$;
create trigger teacher_events_slots
  after insert on public.schedule_slots
  referencing new table as added
  for each statement execute function public.teacher_event_from_slots();

revoke all on function public.teacher_event_from_affiliation() from public, anon, authenticated;
revoke all on function public.teacher_event_from_booking() from public, anon, authenticated;
revoke all on function public.teacher_event_from_session_change() from public, anon, authenticated;
revoke all on function public.teacher_event_from_offering() from public, anon, authenticated;
revoke all on function public.teacher_event_from_slots() from public, anon, authenticated;

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    if not exists (select 1 from pg_publication_tables
                    where pubname = 'supabase_realtime' and schemaname = 'public'
                      and tablename = 'teacher_events') then
      alter publication supabase_realtime add table public.teacher_events;
    end if;
  else
    raise notice 'no supabase_realtime publication here; nothing to do';
  end if;
end;
$$;

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------
-- "Subject · Group" (the teacher's own name is implied).
create function public.teacher_class_title(o public.offerings)
returns text
language sql
stable
set search_path = ''
as $$
  select s.name || coalesce(' · ' || o.group_label, '')
    from public.subjects s where s.id = o.subject_id
$$;
revoke all on function public.teacher_class_title(public.offerings) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Classes
-- ---------------------------------------------------------------------------
create function public.teacher_classes(p_teacher_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  now_at timestamptz := public.app_now();
  today date := public.cairo_today(public.app_now());
  v jsonb;
begin
  if auth.uid() is null or not public.is_teacher_account(p_teacher_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  select coalesce(jsonb_agg(x.c order by x.center_name, x.title), '[]'::jsonb) into v
    from (
      select c.name as center_name, public.teacher_class_title(o) as title,
             jsonb_build_object(
               'offering_id', o.id,
               'title', public.teacher_class_title(o),
               'subject', s.name,
               'group_label', o.group_label,
               'status', o.status,
               'mode', case when o.branch_id is null then 'online' else 'in_person' end,
               'center_id', b.center_id,
               'center_name', c.name,
               'branch_id', o.branch_id,
               'branch_name', b.name,
               'area', a.name,
               'is_demo', o.is_demo,
               'price_piasters', o.price_piasters,
               'price_unit', o.price_unit,
               'bookings_enabled', coalesce(gs.bookings_enabled, false),
               'grades', coalesce((
                 select jsonb_agg(g.name order by g.level)
                   from public.offering_grades og join public.grades g on g.id = og.grade_id
                  where og.offering_id = o.id), '[]'::jsonb),
               'times', coalesce((
                 select jsonb_agg(jsonb_build_object('day', sl.day,
                          'start', to_char(sl.start_time, 'HH24:MI'), 'end', to_char(sl.end_time, 'HH24:MI'))
                          order by array_position(array['saturday', 'sunday', 'monday', 'tuesday',
                                                        'wednesday', 'thursday', 'friday'], sl.day), sl.start_time)
                   from public.schedule_slots sl where sl.offering_id = o.id), '[]'::jsonb),
               'periods', coalesce((
                 select jsonb_agg(jsonb_build_object(
                          'period_id', p.id, 'label', p.label, 'kind', p.kind,
                          'starts_on', p.starts_on, 'ends_on', p.ends_on, 'quota', p.quota,
                          'bookings_open', p.bookings_open,
                          'lectures', (select count(*) from public.period_sessions ps where ps.period_id = p.id),
                          'confirmed', (select count(*) from public.bookings bk
                                         where bk.period_id = p.id and bk.status = 'confirmed'),
                          'held', (select count(*) from public.bookings bk
                                    where bk.period_id = p.id and bk.status = 'pending' and now_at < bk.hold_ends_at),
                          'availability', av.code, 'seats_left', av.seats_left)
                          order by p.starts_on)
                   from public.booking_periods p
                   left join lateral public.period_availability(p.id) av on true
                  where p.offering_id = o.id and p.ends_on >= today - 31), '[]'::jsonb)
             ) as c
        from public.offerings o
        join public.subjects s on s.id = o.subject_id
        left join public.branches b on b.id = o.branch_id
        left join public.centers c on c.id = b.center_id
        left join public.areas a on a.id = b.area_id
        left join public.group_booking_settings gs on gs.offering_id = o.id
       where o.teacher_id = p_teacher_id
    ) x;
  return jsonb_build_object('outcome', 'classes', 'classes', v);
end;
$$;

-- ---------------------------------------------------------------------------
-- Schedule
-- ---------------------------------------------------------------------------
create function public.teacher_schedule(p_teacher_id text, p_from date, p_to date)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v jsonb;
begin
  if auth.uid() is null or not public.is_teacher_account(p_teacher_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if p_from is null or p_to is null or p_to < p_from or p_to - p_from > 62 then
    return jsonb_build_object('reason', 'invalid_range');
  end if;
  with mine as (
    select o.id as offering_id, public.teacher_class_title(o) as title, o.status as class_status,
           o.branch_id, b.name as branch_name, b.center_id, c.name as center_name, a.name as area,
           p.id as period_id, p.label as period_label
      from public.offerings o
      join public.booking_periods p on p.offering_id = o.id
      left join public.branches b on b.id = o.branch_id
      left join public.centers c on c.id = b.center_id
      left join public.areas a on a.id = b.area_id
     where o.teacher_id = p_teacher_id
  ),
  lectures as (
    select s.session_date as day, to_char(s.start_time, 'HH24:MI') as starts,
           to_char(s.end_time, 'HH24:MI') as ends, m.*,
           ch.old_date, to_char(ch.old_start, 'HH24:MI') as old_start, ch.reason,
           case when ch.id is null then 'scheduled' else 'moved' end as state
      from public.period_sessions s
      join mine m on m.period_id = s.period_id
      left join lateral (
        select x.* from public.session_changes x
         where x.period_id = s.period_id and x.new_date = s.session_date and x.new_start = s.start_time
         order by x.changed_at desc limit 1) ch on true
     where s.session_date between p_from and p_to
    union all
    select ch.old_date, to_char(ch.old_start, 'HH24:MI'), null, m.*,
           ch.old_date, to_char(ch.old_start, 'HH24:MI'), ch.reason, 'canceled'
      from public.session_changes ch
      join mine m on m.period_id = ch.period_id
     where ch.new_date is null and ch.old_date between p_from and p_to
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'date', l.day, 'start', l.starts, 'end', l.ends, 'state', l.state,
           'old_date', l.old_date, 'old_start', l.old_start, 'reason', l.reason,
           'offering_id', l.offering_id, 'title', l.title, 'class_status', l.class_status,
           'mode', case when l.branch_id is null then 'online' else 'in_person' end,
           'center_id', l.center_id, 'center_name', l.center_name, 'branch_name', l.branch_name,
           'area', l.area, 'period_id', l.period_id, 'period_label', l.period_label)
           order by l.day, l.starts), '[]'::jsonb)
    into v from lectures l;
  return jsonb_build_object('outcome', 'schedule', 'from', p_from, 'to', p_to, 'lectures', v);
end;
$$;

-- ---------------------------------------------------------------------------
-- Rosters: confirmed students of the teacher's own groups only
-- ---------------------------------------------------------------------------
create function public.teacher_roster(p_teacher_id text, p_offering_id text default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  today date := public.cairo_today(public.app_now());
  v jsonb;
begin
  if auth.uid() is null or not public.is_teacher_account(p_teacher_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if p_offering_id is not null and not exists (
       select 1 from public.offerings o where o.id = p_offering_id and o.teacher_id = p_teacher_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
           'student_name', sp.first_name || ' ' || sp.last_name,
           'grade', g.name,
           'offering_id', o.id,
           'class_title', public.teacher_class_title(o),
           'center_name', c.name,
           'period_id', p.id,
           'period_label', p.label,
           'status', bk.status,
           'confirmed_at', bk.decided_at)
           order by c.name, public.teacher_class_title(o), p.starts_on, sp.first_name, sp.last_name), '[]'::jsonb)
    into v
    from public.bookings bk
    join public.booking_periods p on p.id = bk.period_id
    join public.offerings o on o.id = p.offering_id
    left join public.branches b on b.id = o.branch_id
    left join public.centers c on c.id = b.center_id
    join public.student_profiles sp on sp.id = bk.student_id
    join public.grades g on g.id = sp.grade_id
   where o.teacher_id = p_teacher_id
     and (p_offering_id is null or o.id = p_offering_id)
     and bk.status = 'confirmed'
     and p.ends_on >= today;
  return jsonb_build_object('outcome', 'roster', 'students', v);
end;
$$;

-- ---------------------------------------------------------------------------
-- Centers
-- ---------------------------------------------------------------------------
create function public.teacher_affiliations(p_teacher_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v jsonb;
begin
  if auth.uid() is null or not public.is_teacher_account(p_teacher_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
           'center_id', af.center_id,
           'center_name', c.name,
           'center_listed', c.status = 'published',
           'is_demo', c.is_demo,
           'about', c.description,
           'areas', coalesce((select jsonb_agg(distinct ar.name)
                                from public.branches br join public.areas ar on ar.id = br.area_id
                               where br.center_id = c.id and br.status = 'published'), '[]'::jsonb),
           'status', af.status,
           'requested_at', af.created_at,
           'decided_at', af.decided_at,
           'decided_by_me', af.decided_by = auth.uid(),
           'classes', (select count(*) from public.offerings o join public.branches br on br.id = o.branch_id
                        where o.teacher_id = p_teacher_id and br.center_id = c.id),
           'listed_classes', (select count(*) from public.offerings o join public.branches br on br.id = o.branch_id
                               where o.teacher_id = p_teacher_id and br.center_id = c.id
                                 and o.status = 'published'))
           order by case af.status when 'pending' then 0 when 'active' then 1 else 2 end, c.name), '[]'::jsonb)
    into v
    from public.teacher_center_affiliations af
    join public.centers c on c.id = af.center_id
   where af.teacher_id = p_teacher_id;
  return jsonb_build_object('outcome', 'centers', 'centers', v);
end;
$$;

-- ---------------------------------------------------------------------------
-- Profile
-- ---------------------------------------------------------------------------
create function public.teacher_save_profile(p_teacher_id text, p_about text, p_photo_path text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_about text := nullif(btrim(coalesce(p_about, '')), '');
  v_photo text := nullif(btrim(coalesce(p_photo_path, '')), '');
begin
  if auth.uid() is null or not public.is_teacher_account(p_teacher_id)
     or not exists (select 1 from public.teachers t where t.id = p_teacher_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if v_about is not null and char_length(v_about) > 1200 then
    return jsonb_build_object('reason', 'invalid_description');
  end if;
  if v_photo is not null and (
       split_part(v_photo, '/', 1) <> p_teacher_id
       or v_photo like '%..%'
       or not exists (select 1 from storage.objects o
                       where o.bucket_id = 'teacher-photos' and o.name = v_photo)) then
    return jsonb_build_object('reason', 'invalid_photo');
  end if;
  update public.teachers t
     set about = v_about, photo_path = v_photo, updated_at = now()
   where t.id = p_teacher_id;
  perform public.audit(null, 'update', 'teacher_profile', p_teacher_id,
                       jsonb_build_object('photo', v_photo is not null));
  return jsonb_build_object('outcome', 'saved');
end;
$$;

-- ---------------------------------------------------------------------------
-- Overview, analytics and notifications
-- ---------------------------------------------------------------------------
-- The teacher's booking periods (all centers, or one), for the figures below.
create function public.teacher_periods(p_teacher_id text, p_center_id text)
returns table (offering_id text, title text, class_status text, center_id text, center_name text,
               period_id text, period_label text, starts_on date, ends_on date, quota integer)
language sql
stable
set search_path = ''
as $$
  select o.id, public.teacher_class_title(o), o.status, b.center_id, c.name,
         p.id, p.label, p.starts_on, p.ends_on, p.quota
    from public.offerings o
    join public.booking_periods p on p.offering_id = o.id
    left join public.branches b on b.id = o.branch_id
    left join public.centers c on c.id = b.center_id
   where o.teacher_id = p_teacher_id
     and (p_center_id is null or b.center_id = p_center_id)
$$;
revoke all on function public.teacher_periods(text, text) from public, anon, authenticated;

-- Definitions: an ENROLLMENT is a confirmed booking (one student, one booking
-- period); STUDENTS are unique accounts. "Active" means a confirmed booking of
-- a period that has not ended. New enrollments in a range are bookings still
-- confirmed whose confirmation day (Cairo) falls in it; enrollments canceled
-- after confirming are counted from the event feed (from 28 Nov 2026 on).
create function public.teacher_report(p_teacher_id text, p_from date, p_to date, p_center_id text default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  now_at timestamptz := public.app_now();
  today date := public.cairo_today(public.app_now());
  v_new jsonb;
  v_canceled integer;
  v_active jsonb;
  v_centers jsonb;
  v_classes jsonb;
  v_periods jsonb;
  v_trend jsonb;
  v_upcoming integer;
begin
  if auth.uid() is null or not public.is_teacher_account(p_teacher_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if p_from is null or p_to is null or p_to < p_from or p_to - p_from > 366 then
    return jsonb_build_object('reason', 'invalid_range');
  end if;

  select jsonb_build_object('enrollments', count(*), 'unique_students', count(distinct bk.student_id))
    into v_new
    from public.bookings bk join public.teacher_periods(p_teacher_id, p_center_id) m on m.period_id = bk.period_id
   where bk.status = 'confirmed'
     and (bk.decided_at at time zone 'Africa/Cairo')::date between p_from and p_to;

  select count(*) into v_canceled
    from public.teacher_events e
   where e.teacher_id = p_teacher_id and e.kind = 'enrollment_canceled'
     and (p_center_id is null or e.center_id = p_center_id)
     and (e.at at time zone 'Africa/Cairo')::date between p_from and p_to;

  select jsonb_build_object('enrollments', count(*), 'unique_students', count(distinct bk.student_id))
    into v_active
    from public.bookings bk join public.teacher_periods(p_teacher_id, p_center_id) m on m.period_id = bk.period_id
   where bk.status = 'confirmed' and m.ends_on >= today;

  select coalesce(jsonb_agg(jsonb_build_object('center_id', x.center_id, 'center_name', x.center_name,
                                               'enrollments', x.n, 'unique_students', x.u)
                            order by x.n desc, x.center_name), '[]'::jsonb)
    into v_centers
    from (select m.center_id, m.center_name, count(*) as n, count(distinct bk.student_id) as u
            from public.bookings bk join public.teacher_periods(p_teacher_id, p_center_id) m on m.period_id = bk.period_id
           where bk.status = 'confirmed' and m.ends_on >= today
           group by m.center_id, m.center_name) x;

  select coalesce(jsonb_agg(jsonb_build_object('offering_id', x.offering_id, 'title', x.title,
                                               'center_name', x.center_name, 'enrollments', x.n)
                            order by x.n desc, x.title), '[]'::jsonb)
    into v_classes
    from (select m.offering_id, m.title, m.center_name, count(*) as n
            from public.bookings bk join public.teacher_periods(p_teacher_id, p_center_id) m on m.period_id = bk.period_id
           where bk.status = 'confirmed' and m.ends_on >= today
           group by m.offering_id, m.title, m.center_name) x;

  -- Occupancy of current and upcoming periods.
  select coalesce(jsonb_agg(jsonb_build_object(
           'period_id', m.period_id, 'label', m.period_label, 'title', m.title,
           'center_name', m.center_name, 'starts_on', m.starts_on, 'ends_on', m.ends_on, 'quota', m.quota,
           'confirmed', (select count(*) from public.bookings bk
                          where bk.period_id = m.period_id and bk.status = 'confirmed'),
           'held', (select count(*) from public.bookings bk
                     where bk.period_id = m.period_id and bk.status = 'pending' and now_at < bk.hold_ends_at))
           order by m.starts_on, m.title), '[]'::jsonb)
    into v_periods
    from public.teacher_periods(p_teacher_id, p_center_id) m where m.ends_on >= today;

  -- New enrollments per week (weeks start on Saturday, as in the schedule).
  select coalesce(jsonb_agg(jsonb_build_object('week_start', w.week_start, 'enrollments', w.n)
                            order by w.week_start), '[]'::jsonb)
    into v_trend
    from (
      select ws.week_start,
             (select count(*) from public.bookings bk
                join public.teacher_periods(p_teacher_id, p_center_id) m on m.period_id = bk.period_id
               where bk.status = 'confirmed'
                 and (bk.decided_at at time zone 'Africa/Cairo')::date
                     between greatest(ws.week_start, p_from) and least(ws.week_start + 6, p_to)) as n
        from (select generate_series(p_from - ((extract(isodow from p_from)::int + 1) % 7), p_to,
                                     interval '7 days')::date as week_start) ws
    ) w;

  select count(*) into v_upcoming
    from public.period_sessions s join public.teacher_periods(p_teacher_id, p_center_id) m on m.period_id = s.period_id
   where s.session_date between today and today + 6;

  return jsonb_build_object(
    'outcome', 'report', 'from', p_from, 'to', p_to, 'center_id', p_center_id,
    'new_in_range', v_new,
    'canceled_after_confirming', v_canceled,
    'active', v_active,
    'by_center', v_centers,
    'by_class', v_classes,
    'periods', v_periods,
    'trend', v_trend,
    'lectures_next_7_days', v_upcoming);
end;
$$;

create function public.teacher_notifications(p_teacher_id text, p_limit integer default 50)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v jsonb;
begin
  if auth.uid() is null or not public.is_teacher_account(p_teacher_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', e.id, 'kind', e.kind, 'at', e.at, 'details', e.details,
           'center_name', c.name, 'offering_id', e.offering_id,
           'class_title', (select public.teacher_class_title(o) from public.offerings o where o.id = e.offering_id),
           'period_label', (select p.label from public.booking_periods p where p.id = e.period_id))
           order by e.at desc, e.id desc), '[]'::jsonb)
    into v
    from (select * from public.teacher_events e
           where e.teacher_id = p_teacher_id
           order by e.at desc, e.id desc
           limit least(greatest(coalesce(p_limit, 50), 1), 200)) e
    left join public.centers c on c.id = e.center_id;
  return jsonb_build_object('outcome', 'notifications', 'events', v);
end;
$$;

create function public.teacher_overview(p_teacher_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  today date := public.cairo_today(public.app_now());
  v_report jsonb;
begin
  if auth.uid() is null or not public.is_teacher_account(p_teacher_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  v_report := public.teacher_report(p_teacher_id, today - 55, today, null);
  return jsonb_build_object(
    'outcome', 'overview',
    'active', v_report -> 'active',
    'periods', v_report -> 'periods',
    'trend', v_report -> 'trend',
    'lectures_next_7_days', v_report -> 'lectures_next_7_days',
    'centers_active', (select count(*) from public.teacher_center_affiliations a
                        where a.teacher_id = p_teacher_id and a.status = 'active'),
    'invitations_pending', (select count(*) from public.teacher_center_affiliations a
                             where a.teacher_id = p_teacher_id and a.status = 'pending'),
    'groups_listed', (select count(*) from public.offerings o
                       where o.teacher_id = p_teacher_id and o.status = 'published'),
    'next_lectures', (public.teacher_schedule(p_teacher_id, today, today + 13) -> 'lectures'),
    'recent', (public.teacher_notifications(p_teacher_id, 5) -> 'events'));
end;
$$;

revoke all on function public.teacher_classes(text) from public, anon;
revoke all on function public.teacher_schedule(text, date, date) from public, anon;
revoke all on function public.teacher_roster(text, text) from public, anon;
revoke all on function public.teacher_affiliations(text) from public, anon;
revoke all on function public.teacher_save_profile(text, text, text) from public, anon;
revoke all on function public.teacher_report(text, date, date, text) from public, anon;
revoke all on function public.teacher_notifications(text, integer) from public, anon;
revoke all on function public.teacher_overview(text) from public, anon;
grant execute on function public.teacher_classes(text) to authenticated;
grant execute on function public.teacher_schedule(text, date, date) to authenticated;
grant execute on function public.teacher_roster(text, text) to authenticated;
grant execute on function public.teacher_affiliations(text) to authenticated;
grant execute on function public.teacher_save_profile(text, text, text) to authenticated;
grant execute on function public.teacher_report(text, date, date, text) to authenticated;
grant execute on function public.teacher_notifications(text, integer) to authenticated;
grant execute on function public.teacher_overview(text) to authenticated;

commit;
