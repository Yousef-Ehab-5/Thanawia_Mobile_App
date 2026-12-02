-- Thanawia: dynamic QR tickets, lecture check-in and attendance (2 Dec 2026).
--
-- WHAT THIS ADDS (reusing bookings, booking periods and period_sessions)
-- * A ticket is one confirmed booking at one lecture occurrence (a row of
--   period_sessions). The student's app asks my_ticket() for it and receives a
--   QR payload and a short code that CHANGE every 30 seconds: a screenshot is
--   useless after about 2.5 minutes. Both are an HMAC (SHA-256, a server-side
--   secret in ticket_keys that no client can read) over the booking, the
--   lecture and the time window. Nothing personal is inside the QR.
-- * center_scan_ticket() (QR) and center_verify_ticket_code() (the typed short
--   code, scoped to one lecture and limited in attempts) record attendance.
--   Only members of the lecture's center can use them. Every attempt, accepted
--   or refused, is kept in ticket_scans for monitoring.
-- * attendance_records: one row per booking and lecture (a unique constraint
--   makes a second scan a harmless "already checked in"), with status
--   present / late / absent / excused and HOW it was recorded (qr, code,
--   manual). attendance_events is the append-only history of every change,
--   with who changed it and why. Corrections need a reason.
-- * center_set_attendance() and teacher_set_attendance(): manual recording and
--   correction by center staff or owners, and by the teacher of the group.
--   Administrators only monitor (migration 33): they cannot record.
-- * Live updates: student_events gets attendance_changed (and
--   payment_changed for migration 32); teacher_events gets
--   attendance_recorded; attendance_records is in the Realtime publication
--   (center members see rows through RLS).
-- * Reads: my_ticket, my_tickets (student); center_sessions,
--   center_attendance_roster (center).
-- * Written-agreement status fix: admin_center_agreements and
--   center_booking_eligibility now say "scheduled" for an agreement whose
--   effective date has not come yet (it was shown as "In effect" while real
--   bookings were still refused as "no agreement in effect today").
--
-- DECISIONS (an engineer's defaults; each can be changed in this file)
-- * QR and code window: 30 s; accepted up to 4 windows old (about 2.5 min).
-- * Check-in opens 60 minutes before the lecture starts and closes when it
--   ends; later than 15 minutes after the start it is recorded as "late".
-- * The short code: 8 characters (40 bits), accepted up to 5 minutes old; 30
--   failed attempts in 10 minutes block the member for that period.
-- * Attendance and payment are separate: nothing here reads or changes
--   payment, and migration 32's payments never touch attendance.
--
-- Non-destructive. Undo (development only): drop the triggers, functions and
-- tables created here; restore the two agreement functions of migration 29.

begin;

-- ---------------------------------------------------------------------------
-- 1. The secret (never in a file, never readable by a client)
-- ---------------------------------------------------------------------------
create table public.ticket_keys (
  id boolean primary key default true check (id),
  secret bytea not null default extensions.gen_random_bytes(32),
  created_at timestamptz not null default now()
);
alter table public.ticket_keys enable row level security;
revoke all on public.ticket_keys from public, anon, authenticated;
insert into public.ticket_keys (id) values (true);

-- ---------------------------------------------------------------------------
-- 2. Attendance, its history and the scan log
-- ---------------------------------------------------------------------------
create table public.attendance_records (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.bookings (id) on delete cascade,
  period_id text not null references public.booking_periods (id) on delete cascade,
  session_date date not null,
  start_time time not null,
  status text not null check (status in ('present', 'late', 'absent', 'excused')),
  method text not null check (method in ('qr', 'code', 'manual')),
  recorded_by uuid references auth.users (id) on delete set null,
  recorded_role text not null check (recorded_role in ('center_owner', 'center_staff', 'teacher')),
  recorded_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  is_demo boolean not null default false,
  constraint attendance_one_per_lecture unique (booking_id, session_date, start_time)
);
create index attendance_lecture on public.attendance_records (period_id, session_date, start_time);

create table public.attendance_events (
  id bigint generated always as identity primary key,
  record_id uuid not null references public.attendance_records (id) on delete cascade,
  booking_id uuid not null references public.bookings (id) on delete cascade,
  period_id text not null,
  session_date date not null,
  start_time time not null,
  from_status text,
  to_status text not null,
  method text not null,
  actor_id uuid references auth.users (id) on delete set null,
  actor_role text not null,
  reason text,
  at timestamptz not null default now()
);
create index attendance_events_booking on public.attendance_events (booking_id, at);

-- Append-only; the cascade of a deleted booking or account is the only delete.
create function public.attendance_events_append_only()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'DELETE' and pg_trigger_depth() > 1 then
    return old;
  end if;
  raise exception 'the attendance history is append-only' using errcode = '42501';
end;
$$;
revoke all on function public.attendance_events_append_only() from public, anon, authenticated;
create trigger attendance_events_append_only
  before update or delete on public.attendance_events
  for each row execute function public.attendance_events_append_only();

create table public.ticket_scans (
  id bigint generated always as identity primary key,
  center_id text not null references public.centers (id) on delete cascade,
  actor_id uuid references auth.users (id) on delete set null,
  method text not null check (method in ('qr', 'code')),
  result text not null,
  booking_id uuid references public.bookings (id) on delete set null,
  period_id text,
  session_date date,
  start_time time,
  at timestamptz not null default now()
);
create index ticket_scans_center on public.ticket_scans (center_id, at desc);
create index ticket_scans_actor on public.ticket_scans (actor_id, at desc);

-- Row Level Security: a student reads their own attendance, center members read
-- their center's. Nobody writes a table: only the functions below.
alter table public.attendance_records enable row level security;
alter table public.attendance_events enable row level security;
alter table public.ticket_scans enable row level security;
revoke all on public.attendance_records, public.attendance_events, public.ticket_scans
  from public, anon, authenticated;
grant select on public.attendance_records to authenticated;
create policy "students read their own attendance" on public.attendance_records
  for select to authenticated
  using ((select public.is_active_account()) and exists (
    select 1 from public.bookings b where b.id = attendance_records.booking_id
       and b.student_id = (select auth.uid())));
create policy "center members read their center's attendance" on public.attendance_records
  for select to authenticated
  using (public.is_center_member(public.offering_center(
    (select p.offering_id from public.booking_periods p where p.id = attendance_records.period_id))));

-- ---------------------------------------------------------------------------
-- 3. Signals for the live apps
-- ---------------------------------------------------------------------------
alter table public.student_events drop constraint student_events_kind_check;
alter table public.student_events add constraint student_events_kind_check check (kind in (
  'registration_changed', 'booking_changed', 'lecture_changed', 'period_changed',
  'attendance_changed', 'payment_changed'));
alter table public.teacher_events drop constraint teacher_events_kind_check;
alter table public.teacher_events add constraint teacher_events_kind_check check (kind in (
  'affiliation_requested', 'affiliation_accepted', 'affiliation_declined',
  'affiliation_withdrawn', 'affiliation_ended',
  'enrollment_confirmed', 'enrollment_canceled',
  'lecture_moved', 'lecture_canceled',
  'class_assigned', 'class_removed', 'class_status', 'class_times',
  'attendance_recorded'));

create function public.signals_from_attendance()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_student uuid;
  v_offering text;
  v_teacher text;
  v_center text;
begin
  select b.student_id into v_student from public.bookings b where b.id = new.booking_id;
  insert into public.student_events (student_id, kind, ref_id)
  values (v_student, 'attendance_changed', new.booking_id::text);
  select p.offering_id into v_offering from public.booking_periods p where p.id = new.period_id;
  select o.teacher_id into v_teacher from public.offerings o where o.id = v_offering;
  v_center := public.offering_center(v_offering);
  insert into public.teacher_events (teacher_id, kind, center_id, offering_id, period_id, details)
  values (v_teacher, 'attendance_recorded', v_center, v_offering, new.period_id,
          jsonb_build_object('session_date', new.session_date, 'start', to_char(new.start_time, 'HH24:MI')));
  return null;
end;
$$;
revoke all on function public.signals_from_attendance() from public, anon, authenticated;
create trigger attendance_signals
  after insert or update of status on public.attendance_records
  for each row execute function public.signals_from_attendance();

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    if not exists (select 1 from pg_publication_tables
                    where pubname = 'supabase_realtime' and schemaname = 'public'
                      and tablename = 'attendance_records') then
      alter publication supabase_realtime add table public.attendance_records;
    end if;
  else
    raise notice 'no supabase_realtime publication here; nothing to do';
  end if;
end;
$$;

-- ---------------------------------------------------------------------------
-- 4. Tokens
-- ---------------------------------------------------------------------------
-- The signature of a ticket for one time window (SHA-256 HMAC, server secret).
create function public.ticket_mac(p_kind text, p_booking uuid, p_date date, p_start time, p_window bigint)
returns bytea
language sql
stable
security definer
set search_path = ''
as $$
  select extensions.hmac(
    convert_to(p_kind || '|' || p_booking::text || '|' || p_date::text || '|'
               || to_char(p_start, 'HH24MI') || '|' || p_window::text, 'UTF8'),
    (select k.secret from public.ticket_keys k), 'sha256')
$$;
revoke all on function public.ticket_mac(text, uuid, date, time, bigint) from public, anon, authenticated;

-- 16 bytes of the signature, as 22 URL-safe characters.
create function public.ticket_mac_text(p_booking uuid, p_date date, p_start time, p_window bigint)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select translate(encode(substring(public.ticket_mac('TQ1', p_booking, p_date, p_start, p_window) from 1 for 16), 'base64'),
                   '+/=', '-_')
$$;
revoke all on function public.ticket_mac_text(uuid, date, time, bigint) from public, anon, authenticated;

-- The typed code: 40 bits of the signature in a 32-symbol alphabet (no I, O,
-- 0 or 1), written XXXX-XXXX. Windows are 60 seconds.
create function public.ticket_code(p_booking uuid, p_date date, p_start time, p_window bigint)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  alpha constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  m bytea := public.ticket_mac('TM1', p_booking, p_date, p_start, p_window);
  v bigint := 0;
  out text := '';
  i integer;
begin
  for i in 0..4 loop
    v := (v << 8) | get_byte(m, i);
  end loop;
  for i in reverse 7..0 loop
    out := out || substr(alpha, ((v >> (5 * i)) & 31)::integer + 1, 1);
  end loop;
  return substr(out, 1, 4) || '-' || substr(out, 5, 4);
end;
$$;
revoke all on function public.ticket_code(uuid, date, time, bigint) from public, anon, authenticated;

-- The QR text of a ticket for the current time.
create function public.ticket_token(p_booking uuid, p_date date, p_start time)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select 'TQ1.' || replace(p_booking::text, '-', '') || '.' || to_char(p_date, 'YYYYMMDD')
         || '.' || to_char(p_start, 'HH24MI') || '.'
         || (floor(extract(epoch from public.app_now()) / 30))::bigint::text || '.'
         || public.ticket_mac_text(p_booking, p_date, p_start,
                                   (floor(extract(epoch from public.app_now()) / 30))::bigint)
$$;
revoke all on function public.ticket_token(uuid, date, time) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 5. What a lecture ticket shows (used by tickets and by scans)
-- ---------------------------------------------------------------------------
-- Payment is its own subject: migration 32 replaces this with real amounts.
create function public.booking_payment_summary(p_booking uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('status', b.payment_status, 'price_piasters', p.price_piasters, 'paid_piasters', 0,
                            'due_piasters', p.price_piasters)
    from public.bookings b join public.booking_periods p on p.id = b.period_id
   where b.id = p_booking
$$;
revoke all on function public.booking_payment_summary(uuid) from public, anon, authenticated;

create function public.ticket_detail(p_booking uuid, p_date date, p_start time)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'booking_id', b.id,
    'period_id', b.period_id,
    'student_name', sp.first_name || ' ' || sp.last_name,
    'grade', g.name,
    'class_title', public.class_title(o),
    'center_id', c.id,
    'center_name', c.name,
    'branch_name', br.name,
    'address', br.address,
    'session', jsonb_build_object('date', s.session_date, 'start', to_char(s.start_time, 'HH24:MI'),
                                  'end', to_char(s.end_time, 'HH24:MI')),
    'attendance', (select jsonb_build_object('status', a.status, 'method', a.method, 'at', a.recorded_at)
                     from public.attendance_records a
                    where a.booking_id = b.id and a.session_date = s.session_date and a.start_time = s.start_time),
    'payment', public.booking_payment_summary(b.id))
    from public.bookings b
    join public.booking_periods p on p.id = b.period_id
    join public.offerings o on o.id = p.offering_id
    join public.centers c on c.id = public.offering_center(o.id)
    left join public.branches br on br.id = o.branch_id
    join public.period_sessions s on s.period_id = p.id and s.session_date = p_date and s.start_time = p_start
    left join public.student_profiles sp on sp.id = b.student_id
    left join public.grades g on g.id = sp.grade_id
   where b.id = p_booking
$$;
revoke all on function public.ticket_detail(uuid, date, time) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 6. Recording attendance (one place, used by scans, codes and manual changes)
-- ---------------------------------------------------------------------------
-- If another scan of the same ticket wins a race (the unique record exists
-- when this insert runs), the existing record is reported unchanged.
create function public.attendance_apply(
  p_actor uuid,
  p_role text,
  p_booking uuid,
  p_date date,
  p_start time,
  p_status text,
  p_method text,
  p_reason text
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  b public.bookings;
  existing public.attendance_records;
  rec public.attendance_records;
  v_demo boolean;
begin
  select * into b from public.bookings x where x.id = p_booking;
  select p.is_demo into v_demo from public.booking_periods p where p.id = b.period_id;
  select * into existing from public.attendance_records a
   where a.booking_id = p_booking and a.session_date = p_date and a.start_time = p_start for update;
  if existing.id is null then
    insert into public.attendance_records (booking_id, period_id, session_date, start_time, status, method,
                                           recorded_by, recorded_role, recorded_at, updated_at, is_demo)
    values (p_booking, b.period_id, p_date, p_start, p_status, p_method, p_actor, p_role,
            public.app_now(), public.app_now(), coalesce(v_demo, false))
    on conflict (booking_id, session_date, start_time) do nothing
    returning * into rec;
    if rec.id is null then
      select * into existing from public.attendance_records a
       where a.booking_id = p_booking and a.session_date = p_date and a.start_time = p_start;
      return jsonb_build_object('changed', false, 'status', existing.status, 'method', existing.method,
                                'at', existing.recorded_at);
    end if;
    insert into public.attendance_events (record_id, booking_id, period_id, session_date, start_time,
                                          from_status, to_status, method, actor_id, actor_role, reason, at)
    values (rec.id, p_booking, b.period_id, p_date, p_start, null, p_status, p_method, p_actor, p_role,
            nullif(btrim(coalesce(p_reason, '')), ''), public.app_now());
    return jsonb_build_object('changed', true, 'created', true, 'status', rec.status, 'method', rec.method,
                              'at', rec.recorded_at);
  end if;
  if existing.status = p_status then
    return jsonb_build_object('changed', false, 'status', existing.status, 'method', existing.method,
                              'at', existing.recorded_at);
  end if;
  update public.attendance_records a
     set status = p_status, method = p_method, recorded_by = p_actor, recorded_role = p_role,
         updated_at = public.app_now()
   where a.id = existing.id;
  insert into public.attendance_events (record_id, booking_id, period_id, session_date, start_time,
                                        from_status, to_status, method, actor_id, actor_role, reason, at)
  values (existing.id, p_booking, b.period_id, p_date, p_start, existing.status, p_status, p_method,
          p_actor, p_role, nullif(btrim(coalesce(p_reason, '')), ''), public.app_now());
  return jsonb_build_object('changed', true, 'created', false, 'from', existing.status, 'status', p_status,
                            'method', p_method, 'at', public.app_now());
end;
$$;
revoke all on function public.attendance_apply(uuid, text, uuid, date, time, text, text, text) from public, anon, authenticated;

-- The checks every check-in and manual record share: a confirmed booking of
-- this center, an existing lecture, a student who may attend. Returns the
-- refusal reason, or null.
create function public.attendance_block_reason(p_center text, p_booking uuid, p_date date, p_start time)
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
  if public.is_suspended(b.student_id) then return 'not_valid'; end if;
  return null;
end;
$$;
revoke all on function public.attendance_block_reason(text, uuid, date, time) from public, anon, authenticated;

-- The role of the signed-in account at a center, or null.
create function public.center_role_of(p_account uuid, p_center text)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select g.role from public.role_grants g
   where g.account_id = p_account and g.status = 'active' and g.center_id = p_center
     and g.role in ('center_owner', 'center_staff')
   order by (g.role = 'center_owner') desc limit 1
$$;
revoke all on function public.center_role_of(uuid, text) from public, anon, authenticated;

-- Writes the scan log (attempts are kept whatever the result).
create function public.ticket_log(p_center text, p_actor uuid, p_method text, p_result text,
                                  p_booking uuid, p_period text, p_date date, p_start time)
returns void
language sql
volatile
security definer
set search_path = ''
as $$
  insert into public.ticket_scans (center_id, actor_id, method, result, booking_id, period_id, session_date, start_time, at)
  values (p_center, p_actor, p_method, p_result, p_booking, p_period, p_date, p_start, public.app_now())
$$;
revoke all on function public.ticket_log(text, uuid, text, text, uuid, text, date, time) from public, anon, authenticated;

create function public.ticket_attempts_blocked(p_actor uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select count(*) >= 30 from public.ticket_scans s
   where s.actor_id = p_actor and s.at > public.app_now() - interval '10 minutes'
     and s.result in ('invalid', 'expired', 'code_wrong')
$$;
revoke all on function public.ticket_attempts_blocked(uuid) from public, anon, authenticated;

-- The check-in itself: window, record, log, answer. When a simultaneous scan of
-- the same ticket was recorded first, this one is a duplicate.
create function public.ticket_check_in(p_center text, p_booking uuid, p_date date, p_start time,
                                       p_method text, p_actor uuid, p_role text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_now timestamptz := public.app_now();
  v_reason text := public.attendance_block_reason(p_center, p_booking, p_date, p_start);
  v_period text;
  s public.period_sessions;
  v_start timestamptz;
  v_end timestamptz;
  v_status text;
  existing public.attendance_records;
  r jsonb;
  v_log_method text := case when p_method = 'qr' then 'qr' else 'code' end;
begin
  select b.period_id into v_period from public.bookings b where b.id = p_booking;
  if v_reason is not null then
    perform public.ticket_log(p_center, p_actor, v_log_method, v_reason, p_booking, v_period, p_date, p_start);
    return jsonb_build_object('outcome', 'refused', 'reason', v_reason);
  end if;
  select * into s from public.period_sessions x
   where x.period_id = v_period and x.session_date = p_date and x.start_time = p_start;
  v_start := public.cairo_instant(s.session_date, s.start_time);
  v_end := public.cairo_instant(s.session_date, s.end_time);
  if v_now < v_start - interval '60 minutes' then
    perform public.ticket_log(p_center, p_actor, v_log_method, 'too_early', p_booking, v_period, p_date, p_start);
    return jsonb_build_object('outcome', 'refused', 'reason', 'too_early',
                              'opens_at', v_start - interval '60 minutes',
                              'detail', public.ticket_detail(p_booking, p_date, p_start));
  end if;
  if v_now >= v_end then
    perform public.ticket_log(p_center, p_actor, v_log_method, 'session_ended', p_booking, v_period, p_date, p_start);
    return jsonb_build_object('outcome', 'refused', 'reason', 'session_ended',
                              'detail', public.ticket_detail(p_booking, p_date, p_start));
  end if;
  select * into existing from public.attendance_records a
   where a.booking_id = p_booking and a.session_date = p_date and a.start_time = p_start;
  if existing.id is not null and existing.status in ('present', 'late') then
    perform public.ticket_log(p_center, p_actor, v_log_method, 'already_checked_in', p_booking, v_period, p_date, p_start);
    return jsonb_build_object('outcome', 'already_checked_in',
                              'checked_in_at', existing.recorded_at, 'method', existing.method,
                              'detail', public.ticket_detail(p_booking, p_date, p_start));
  end if;
  v_status := case when v_now > v_start + interval '15 minutes' then 'late' else 'present' end;
  r := public.attendance_apply(p_actor, p_role, p_booking, p_date, p_start, v_status, p_method,
                               case when existing.id is null then null else 'Ticket scanned after being marked absent' end);
  if not coalesce((r ->> 'changed')::boolean, false) then
    perform public.ticket_log(p_center, p_actor, v_log_method, 'already_checked_in', p_booking, v_period, p_date, p_start);
    return jsonb_build_object('outcome', 'already_checked_in', 'checked_in_at', r -> 'at', 'method', r -> 'method',
                              'detail', public.ticket_detail(p_booking, p_date, p_start));
  end if;
  perform public.ticket_log(p_center, p_actor, v_log_method, 'checked_in', p_booking, v_period, p_date, p_start);
  return jsonb_build_object('outcome', 'checked_in', 'status', v_status,
                            'detail', public.ticket_detail(p_booking, p_date, p_start));
end;
$$;
revoke all on function public.ticket_check_in(text, uuid, date, time, text, uuid, text) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 7. The student's ticket
-- ---------------------------------------------------------------------------
create function public.my_ticket(p_booking_id uuid, p_date date, p_start time)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  b public.bookings;
  s public.period_sessions;
  v_now timestamptz := public.app_now();
  v_start timestamptz;
  v_end timestamptz;
  v_state text;
  v_detail jsonb;
  v_att jsonb;
begin
  if me is null or not public.is_active_account() then
    return jsonb_build_object('reason', 'not_found');
  end if;
  select * into b from public.bookings x where x.id = p_booking_id and x.student_id = me;
  if b.id is null then return jsonb_build_object('reason', 'not_found'); end if;
  if b.status <> 'confirmed' then return jsonb_build_object('reason', 'not_confirmed'); end if;
  select * into s from public.period_sessions x
   where x.period_id = b.period_id and x.session_date = p_date and x.start_time = p_start;
  if s.period_id is null then return jsonb_build_object('reason', 'session_not_found'); end if;
  v_start := public.cairo_instant(s.session_date, s.start_time);
  v_end := public.cairo_instant(s.session_date, s.end_time);
  v_detail := public.ticket_detail(b.id, p_date, p_start);
  v_att := v_detail -> 'attendance';
  v_state := case
    when v_att is not null and v_att ->> 'status' in ('present', 'late') then 'checked_in'
    when v_now < v_start - interval '60 minutes' then 'not_open'
    when v_now >= v_end then 'ended'
    else 'open' end;
  return jsonb_build_object('outcome', 'ticket', 'state', v_state, 'detail', v_detail,
    'opens_at', v_start - interval '60 minutes', 'starts_at', v_start, 'ends_at', v_end,
    'token', case when v_state = 'open' then public.ticket_token(b.id, p_date, p_start) end,
    'code', case when v_state = 'open' then public.ticket_code(b.id, p_date, p_start,
              (floor(extract(epoch from v_now) / 60))::bigint) end,
    'refresh_seconds', 20, 'valid_seconds', 150);
end;
$$;

-- The student's lectures that have a ticket (confirmed bookings), nearest first.
create function public.my_tickets(p_from date, p_to date)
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
      left join public.attendance_records a on a.booking_id = b.id and a.session_date = s.session_date
                                             and a.start_time = s.start_time
     where b.student_id = me and b.status = 'confirmed'), '[]'::jsonb));
end;
$$;

-- ---------------------------------------------------------------------------
-- 8. Scanning and typing a code (center members only)
-- ---------------------------------------------------------------------------
-- Anything that is not exactly six well-formed parts is refused (a NULL
-- comparison must never let a malformed token through); then the signature
-- must be ours, for the window the QR claims.
create function public.center_scan_ticket(p_center_id text, p_token text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  v_parts text[];
  v_hex text;
  v_booking uuid;
  v_date date;
  v_start time;
  v_window bigint;
  v_now_window bigint := (floor(extract(epoch from public.app_now()) / 30))::bigint;
  v_role text;
begin
  if me is null or not public.is_center_member(p_center_id) or public.is_suspended(me) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  v_role := public.center_role_of(me, p_center_id);
  if v_role is null then return jsonb_build_object('reason', 'not_found'); end if;
  if public.ticket_attempts_blocked(me) then
    return jsonb_build_object('outcome', 'refused', 'reason', 'too_many_attempts');
  end if;
  v_parts := string_to_array(btrim(coalesce(p_token, '')), '.');
  begin
    if not coalesce(array_length(v_parts, 1) = 6 and v_parts[1] = 'TQ1' and v_parts[2] ~ '^[0-9a-f]{32}$'
                    and v_parts[3] ~ '^[0-9]{8}$' and v_parts[4] ~ '^[0-9]{4}$' and v_parts[5] ~ '^[0-9]{1,12}$', false) then
      raise exception 'format';
    end if;
    v_hex := v_parts[2];
    v_booking := (substr(v_hex, 1, 8) || '-' || substr(v_hex, 9, 4) || '-' || substr(v_hex, 13, 4) || '-'
                  || substr(v_hex, 17, 4) || '-' || substr(v_hex, 21, 12))::uuid;
    v_date := to_date(v_parts[3], 'YYYYMMDD');
    v_start := (substr(v_parts[4], 1, 2) || ':' || substr(v_parts[4], 3, 2))::time;
    v_window := v_parts[5]::bigint;
  exception when others then
    perform public.ticket_log(p_center_id, me, 'qr', 'invalid', null, null, null, null);
    return jsonb_build_object('outcome', 'refused', 'reason', 'invalid');
  end;
  if public.ticket_mac_text(v_booking, v_date, v_start, v_window) is distinct from v_parts[6] then
    perform public.ticket_log(p_center_id, me, 'qr', 'invalid', null, null, null, null);
    return jsonb_build_object('outcome', 'refused', 'reason', 'invalid');
  end if;
  if v_window > v_now_window + 1 or v_window < v_now_window - 4 then
    perform public.ticket_log(p_center_id, me, 'qr', 'expired', v_booking, null, v_date, v_start);
    return jsonb_build_object('outcome', 'refused', 'reason', 'expired');
  end if;
  return public.ticket_check_in(p_center_id, v_booking, v_date, v_start, 'qr', me, v_role);
end;
$$;

create function public.center_verify_ticket_code(p_center_id text, p_period_id text, p_date date, p_start time, p_code text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  v_role text;
  v_code text := upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g'));
  v_now_window bigint := (floor(extract(epoch from public.app_now()) / 60))::bigint;
  v_booking uuid;
  w bigint;
begin
  if me is null or not public.is_center_member(p_center_id) or public.is_suspended(me) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  v_role := public.center_role_of(me, p_center_id);
  if v_role is null then return jsonb_build_object('reason', 'not_found'); end if;
  if public.offering_center((select p.offering_id from public.booking_periods p where p.id = p_period_id))
       is distinct from p_center_id
     or not exists (select 1 from public.period_sessions s
                     where s.period_id = p_period_id and s.session_date = p_date and s.start_time = p_start) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if public.ticket_attempts_blocked(me) then
    return jsonb_build_object('outcome', 'refused', 'reason', 'too_many_attempts');
  end if;
  if v_code !~ '^[A-Z2-9]{8}$' then
    perform public.ticket_log(p_center_id, me, 'code', 'code_wrong', null, p_period_id, p_date, p_start);
    return jsonb_build_object('outcome', 'refused', 'reason', 'code_wrong');
  end if;
  for v_booking in
    select b.id from public.bookings b where b.period_id = p_period_id and b.status = 'confirmed'
  loop
    for w in reverse v_now_window..(v_now_window - 5) loop
      if replace(public.ticket_code(v_booking, p_date, p_start, w), '-', '') = v_code then
        return public.ticket_check_in(p_center_id, v_booking, p_date, p_start, 'code', me, v_role);
      end if;
    end loop;
  end loop;
  perform public.ticket_log(p_center_id, me, 'code', 'code_wrong', null, p_period_id, p_date, p_start);
  return jsonb_build_object('outcome', 'refused', 'reason', 'code_wrong');
end;
$$;

-- ---------------------------------------------------------------------------
-- 9. Manual recording and correction (center staff, owners, the group's teacher)
-- ---------------------------------------------------------------------------
create function public.center_set_attendance(p_center_id text, p_booking_id uuid, p_date date, p_start time,
                                             p_status text, p_reason text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  v_role text;
  v_block text;
  r jsonb;
begin
  if me is null or not public.is_center_member(p_center_id) or public.is_suspended(me) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  v_role := public.center_role_of(me, p_center_id);
  if v_role is null then return jsonb_build_object('reason', 'not_found'); end if;
  if p_status not in ('present', 'late', 'absent', 'excused') then
    return jsonb_build_object('reason', 'invalid_status');
  end if;
  if char_length(btrim(coalesce(p_reason, ''))) < 3 then
    return jsonb_build_object('reason', 'reason_required');
  end if;
  v_block := public.attendance_block_reason(p_center_id, p_booking_id, p_date, p_start);
  if v_block is not null then return jsonb_build_object('reason', v_block); end if;
  if public.cairo_instant(p_date, p_start) - interval '60 minutes' > public.app_now() then
    return jsonb_build_object('reason', 'too_early');
  end if;
  r := public.attendance_apply(me, v_role, p_booking_id, p_date, p_start, p_status, 'manual', p_reason);
  perform public.audit(p_center_id, 'attendance_' || p_status, 'booking', p_booking_id::text,
                       jsonb_build_object('date', p_date, 'reason', btrim(p_reason)));
  return jsonb_build_object('outcome', case when (r ->> 'changed')::boolean then 'saved' else 'unchanged' end,
                            'attendance', r);
end;
$$;

create function public.teacher_set_attendance(p_teacher_id text, p_booking_id uuid, p_date date, p_start time,
                                              p_status text, p_reason text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  v_center text;
  v_block text;
  r jsonb;
begin
  if me is null or not public.is_teacher_account(p_teacher_id) or public.is_suspended(me) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  select public.offering_center(p.offering_id) into v_center
    from public.bookings b join public.booking_periods p on p.id = b.period_id
    join public.offerings o on o.id = p.offering_id
   where b.id = p_booking_id and o.teacher_id = p_teacher_id;
  if v_center is null then return jsonb_build_object('reason', 'not_found'); end if;
  if p_status not in ('present', 'late', 'absent', 'excused') then
    return jsonb_build_object('reason', 'invalid_status');
  end if;
  if char_length(btrim(coalesce(p_reason, ''))) < 3 then
    return jsonb_build_object('reason', 'reason_required');
  end if;
  v_block := public.attendance_block_reason(v_center, p_booking_id, p_date, p_start);
  if v_block is not null then return jsonb_build_object('reason', v_block); end if;
  if public.cairo_instant(p_date, p_start) - interval '60 minutes' > public.app_now() then
    return jsonb_build_object('reason', 'too_early');
  end if;
  r := public.attendance_apply(me, 'teacher', p_booking_id, p_date, p_start, p_status, 'manual', p_reason);
  return jsonb_build_object('outcome', case when (r ->> 'changed')::boolean then 'saved' else 'unchanged' end,
                            'attendance', r);
end;
$$;

-- ---------------------------------------------------------------------------
-- 10. Center reads: the lectures, and who is expected
-- ---------------------------------------------------------------------------
create function public.center_sessions(p_center_id text, p_from date, p_to date)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not public.is_center_member(p_center_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if p_from is null or p_to is null or p_to < p_from or p_to - p_from > 31 then
    return jsonb_build_object('reason', 'invalid_range');
  end if;
  return jsonb_build_object('outcome', 'sessions', 'rows', coalesce((
    select jsonb_agg(row order by (row ->> 'date'), (row ->> 'start'))
      from (
        select jsonb_build_object(
          'period_id', p.id, 'offering_id', o.id, 'class_title', public.class_title(o),
          'teacher', t.name, 'branch', br.name,
          'date', s.session_date, 'start', to_char(s.start_time, 'HH24:MI'), 'end', to_char(s.end_time, 'HH24:MI'),
          'expected', (select count(*) from public.bookings b where b.period_id = p.id and b.status = 'confirmed'),
          'present', (select count(*) from public.attendance_records a where a.period_id = p.id
                        and a.session_date = s.session_date and a.start_time = s.start_time and a.status = 'present'),
          'late', (select count(*) from public.attendance_records a where a.period_id = p.id
                     and a.session_date = s.session_date and a.start_time = s.start_time and a.status = 'late'),
          'absent', (select count(*) from public.attendance_records a where a.period_id = p.id
                       and a.session_date = s.session_date and a.start_time = s.start_time and a.status = 'absent'),
          'excused', (select count(*) from public.attendance_records a where a.period_id = p.id
                        and a.session_date = s.session_date and a.start_time = s.start_time and a.status = 'excused')) as row
          from public.period_sessions s
          join public.booking_periods p on p.id = s.period_id
          join public.offerings o on o.id = p.offering_id
          join public.teachers t on t.id = o.teacher_id
          left join public.branches br on br.id = o.branch_id
         where public.offering_center(o.id) = p_center_id
           and s.session_date between p_from and p_to
         limit 300) x), '[]'::jsonb));
end;
$$;

create function public.center_attendance_roster(p_center_id text, p_period_id text, p_date date, p_start time)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not public.is_center_member(p_center_id)
     or public.offering_center((select p.offering_id from public.booking_periods p where p.id = p_period_id))
          is distinct from p_center_id
     or not exists (select 1 from public.period_sessions s
                     where s.period_id = p_period_id and s.session_date = p_date and s.start_time = p_start) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  return jsonb_build_object('outcome', 'roster', 'rows', coalesce((
    select jsonb_agg(jsonb_build_object(
        'booking_id', b.id,
        'student_name', sp.first_name || ' ' || sp.last_name,
        'grade', g.name,
        'attendance', (select jsonb_build_object('status', a.status, 'method', a.method, 'at', a.recorded_at,
                                                 'role', a.recorded_role)
                         from public.attendance_records a
                        where a.booking_id = b.id and a.session_date = p_date and a.start_time = p_start),
        'payment', public.booking_payment_summary(b.id))
      order by sp.first_name, sp.last_name)
      from public.bookings b
      left join public.student_profiles sp on sp.id = b.student_id
      left join public.grades g on g.id = sp.grade_id
     where b.period_id = p_period_id and b.status = 'confirmed'), '[]'::jsonb));
end;
$$;

-- ---------------------------------------------------------------------------
-- 11. The agreement status fix
-- ---------------------------------------------------------------------------
-- 'scheduled': recorded and active, but its effective date has not come.
create or replace function public.admin_center_agreements(p_center_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  v_today date := public.cairo_today(public.app_now());
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if not exists (select 1 from public.centers c where c.id = p_center_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  return jsonb_build_object('outcome', 'agreements',
    'demo', (select c.is_demo from public.centers c where c.id = p_center_id),
    'reasons', to_jsonb(public.booking_block_reasons(p_center_id)),
    'real_bookings_open', coalesce((select f.real_bookings_enabled from public.platform_flags f), false),
    'details', (select jsonb_build_object('name_ar', c.name_ar, 'business_email', c.business_email,
                                          'website', c.website, 'logo_path', c.logo_path)
                  from public.centers c where c.id = p_center_id),
    'branches', coalesce((select jsonb_agg(jsonb_build_object(
        'id', b.id, 'name', b.name, 'address', b.address, 'latitude', b.latitude,
        'longitude', b.longitude, 'address_verified_on', b.address_verified_on) order by b.sort_order, b.name)
      from public.branches b where b.center_id = p_center_id), '[]'::jsonb),
    'rows', coalesce((select jsonb_agg(jsonb_build_object(
        'id', a.id, 'reference', a.reference, 'signed_on', a.signed_on,
        'effective_from', a.effective_from, 'effective_until', a.effective_until,
        'status', case when a.status = 'revoked' then 'revoked'
                       when a.effective_until is not null and a.effective_until < v_today then 'expired'
                       when a.effective_from > v_today then 'scheduled'
                       else 'active' end,
        'recorded_by', (select u.email from auth.users u where u.id = a.recorded_by),
        'recorded_at', a.recorded_at,
        'revoked_by', (select u.email from auth.users u where u.id = a.revoked_by),
        'revoked_at', a.revoked_at, 'revoke_reason', a.revoke_reason) order by a.recorded_at desc)
      from public.center_agreements a where a.center_id = p_center_id), '[]'::jsonb));
end;
$$;

create or replace function public.center_booking_eligibility(p_center_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_reasons text[];
  v_demo boolean;
  v_today date := public.cairo_today(public.app_now());
  a public.center_agreements;
begin
  if auth.uid() is null or not public.is_center_member(p_center_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  select c.is_demo into v_demo from public.centers c where c.id = p_center_id;
  v_reasons := public.booking_block_reasons(p_center_id);
  select * into a from public.center_agreements x where x.center_id = p_center_id and x.status = 'active';
  return jsonb_build_object('outcome', 'eligibility', 'demo', v_demo,
                            'eligible', cardinality(v_reasons) = 0, 'reasons', to_jsonb(v_reasons),
                            'agreement', case when a.id is null then null else jsonb_build_object(
                              'reference', a.reference, 'signed_on', a.signed_on,
                              'effective_from', a.effective_from, 'effective_until', a.effective_until,
                              'status', case when a.effective_until is not null and a.effective_until < v_today then 'expired'
                                             when a.effective_from > v_today then 'scheduled'
                                             else 'active' end) end);
end;
$$;

-- ---------------------------------------------------------------------------
-- 12. Privileges
-- ---------------------------------------------------------------------------
revoke all on function public.my_ticket(uuid, date, time) from public, anon;
revoke all on function public.my_tickets(date, date) from public, anon;
revoke all on function public.center_scan_ticket(text, text) from public, anon;
revoke all on function public.center_verify_ticket_code(text, text, date, time, text) from public, anon;
revoke all on function public.center_set_attendance(text, uuid, date, time, text, text) from public, anon;
revoke all on function public.teacher_set_attendance(text, uuid, date, time, text, text) from public, anon;
revoke all on function public.center_sessions(text, date, date) from public, anon;
revoke all on function public.center_attendance_roster(text, text, date, time) from public, anon;
grant execute on function public.my_ticket(uuid, date, time) to authenticated;
grant execute on function public.my_tickets(date, date) to authenticated;
grant execute on function public.center_scan_ticket(text, text) to authenticated;
grant execute on function public.center_verify_ticket_code(text, text, date, time, text) to authenticated;
grant execute on function public.center_set_attendance(text, uuid, date, time, text, text) to authenticated;
grant execute on function public.teacher_set_attendance(text, uuid, date, time, text, text) to authenticated;
grant execute on function public.center_sessions(text, date, date) to authenticated;
grant execute on function public.center_attendance_roster(text, text, date, time) to authenticated;

commit;
