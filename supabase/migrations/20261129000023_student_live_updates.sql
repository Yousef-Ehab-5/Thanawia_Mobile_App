-- Thanawia: live updates for the student app (Phase 7D).
--
-- WHAT THIS ADDS
-- * public.student_events: a signal feed for one student. Each row says only
--   WHAT kind of thing changed and WHICH of the student's own records (or
--   which period they booked) it concerns: no names, no reasons, no other
--   student's data, no center or staff identity. The app treats a row as
--   "read again" and reads everything through the usual functions and RLS.
-- * Written by triggers (SECURITY DEFINER) in the same transaction as the
--   change:
--     registration_changed / booking_changed  every lifecycle event of the
--       student's registration or booking (migration 22), whoever acted, so a
--       second device of the same student also updates;
--     lecture_changed  a lecture moved or canceled in a period where the
--       student has a live (pending or confirmed) booking;
--     period_changed   the seats, dates or booking switch of such a period.
-- * Row Level Security: a student reads only their own rows; nobody writes
--   (no insert, update or delete privilege). In the supabase_realtime
--   publication, so Realtime delivers each row only to its student (Realtime
--   applies the subscriber's RLS).
-- * Retention: signals are useful for minutes. prune_student_events() deletes
--   rows older than 14 days; it is for a scheduled job (service role only).
--   A student's rows are deleted with their account (cascade).
--
-- Non-destructive. Undo (development only): drop the triggers, functions and
-- the table (and remove it from the publication).

begin;

create table public.student_events (
  id bigint generated always as identity primary key,
  student_id uuid not null references auth.users (id) on delete cascade,
  kind text not null check (kind in (
    'registration_changed', 'booking_changed', 'lecture_changed', 'period_changed')),
  -- The student's own registration or booking id, or the booked period id.
  ref_id text not null check (char_length(ref_id) <= 100),
  at timestamptz not null default now()
);
create index student_events_student on public.student_events (student_id, id desc);
create index student_events_at on public.student_events (at);
alter table public.student_events enable row level security;
revoke all on public.student_events from anon, authenticated;
grant select on public.student_events to authenticated;
create policy "students read their own signals" on public.student_events
  for select to authenticated using (student_id = (select auth.uid()));

-- Every history row of a registration or booking is also a signal for its student.
create function public.student_event_from_lifecycle()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.student_events (student_id, kind, ref_id)
  values (new.student_id,
          case when new.entity = 'registration' then 'registration_changed' else 'booking_changed' end,
          coalesce(new.registration_id, new.booking_id)::text);
  return null;
end;
$$;
revoke all on function public.student_event_from_lifecycle() from public, anon, authenticated;
create trigger student_events_lifecycle
  after insert on public.lifecycle_events
  for each row execute function public.student_event_from_lifecycle();

-- The students with a live booking in a period.
create function public.student_events_for_period(p_period_id text, p_kind text)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.student_events (student_id, kind, ref_id)
  select distinct b.student_id, p_kind, p_period_id
    from public.bookings b
   where b.period_id = p_period_id and b.status in ('pending', 'confirmed')
$$;
revoke all on function public.student_events_for_period(text, text) from public, anon, authenticated;

create function public.student_event_from_session_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.student_events_for_period(new.period_id, 'lecture_changed');
  return null;
end;
$$;
revoke all on function public.student_event_from_session_change() from public, anon, authenticated;
create trigger student_events_session_change
  after insert on public.session_changes
  for each row execute function public.student_event_from_session_change();

create function public.student_event_from_period()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (new.quota, new.quota_confirmed_on, new.bookings_open, new.starts_on, new.ends_on, new.join_deadline)
     is distinct from
     (old.quota, old.quota_confirmed_on, old.bookings_open, old.starts_on, old.ends_on, old.join_deadline) then
    perform public.student_events_for_period(new.id, 'period_changed');
  end if;
  return null;
end;
$$;
revoke all on function public.student_event_from_period() from public, anon, authenticated;
create trigger student_events_period
  after update on public.booking_periods
  for each row execute function public.student_event_from_period();

-- For a scheduled job: signals older than 14 days are of no use.
create function public.prune_student_events()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  n integer;
begin
  delete from public.student_events where at < now() - interval '14 days';
  get diagnostics n = row_count;
  return n;
end;
$$;
revoke all on function public.prune_student_events() from public, anon, authenticated;
grant execute on function public.prune_student_events() to service_role;

-- Realtime (guarded: the local test PostgreSQL has no publication).
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (select 1 from pg_publication_tables
                      where pubname = 'supabase_realtime' and schemaname = 'public'
                        and tablename = 'student_events') then
    alter publication supabase_realtime add table public.student_events;
  end if;
end;
$$;

commit;
