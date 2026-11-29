-- Thanawia: append-only lifecycle history of registrations and bookings
-- (Phase 7B).
--
-- WHAT THIS ADDS
-- * public.lifecycle_events: one row per state change of a registration or a
--   booking, written by triggers in the same transaction as the change (so a
--   change and its history commit or roll back together). Each row keeps the
--   entity, the previous and new state, who acted (role, and the account for
--   administrators), the business time (app_now(); for an expired hold, the
--   moment the hold ended), the recording time, the reason and a few safe
--   details (never the registration form, never contact details).
-- * Events: registration requested / details updated / correction requested /
--   resubmitted / confirmed / rejected / canceled / fee status changed /
--   change requested / change applied; booking requested / confirmed /
--   rejected / canceled / hold expired / payment status changed.
-- * No duplicates on idempotent retries: a retry changes no row, so no
--   trigger fires. Updates that do not change a tracked field write nothing.
-- * The original confirmation time is kept: `confirmed_at` on registrations
--   and bookings is set once, when the row becomes confirmed, and can never
--   change afterwards (decided_at is overwritten by a later cancellation).
--   Rows confirmed before this migration take their current decided_at, which
--   is the confirmation time for a row still confirmed; rows already ended
--   keep confirmed_at empty (unknown, not invented).
-- * No historical events are invented: rows created before this migration
--   have no "requested" event, and the timeline functions say the history is
--   incomplete ("recorded since") for them.
-- * Append-only: no client privilege on the table; a trigger refuses every
--   update and every delete except the cascade of an account or entity
--   deletion (privacy: deleting a student's account removes their history
--   with their registrations and bookings). The administrator's actor id has
--   no foreign key (decision A8 allows no new "set null" exception without the
--   owner); after that account is deleted the id matches nobody.
-- * Timelines, each scoped: my_lifecycle_history (the student's own),
--   center_lifecycle_history (members of the center, no account ids),
--   admin_lifecycle_history (administrators at aal2, audited). Teachers get
--   no timeline: their roster and feed already say what they need.
--
-- Undo (development only, destructive): drop the functions, triggers, the
-- table and the two confirmed_at columns.

begin;

-- ---------------------------------------------------------------------------
-- 1. The original confirmation time
-- ---------------------------------------------------------------------------
alter table public.registrations add column confirmed_at timestamptz;
alter table public.bookings add column confirmed_at timestamptz;

create function public.keep_confirmed_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if old.confirmed_at is not null and new.confirmed_at is distinct from old.confirmed_at then
    raise exception 'the confirmation time never changes' using errcode = '42501';
  end if;
  if new.status = 'confirmed' and old.status is distinct from 'confirmed' and new.confirmed_at is null then
    new.confirmed_at := coalesce(new.decided_at, public.app_now());
  end if;
  return new;
end;
$$;
revoke all on function public.keep_confirmed_at() from public, anon, authenticated;
create trigger registrations_keep_confirmed_at before update on public.registrations
  for each row execute function public.keep_confirmed_at();
create trigger bookings_keep_confirmed_at before update on public.bookings
  for each row execute function public.keep_confirmed_at();

-- Rows still confirmed: decided_at is their confirmation time.
update public.registrations set confirmed_at = decided_at
 where status = 'confirmed' and decided_at is not null;
update public.bookings set confirmed_at = decided_at
 where status = 'confirmed' and decided_at is not null;

-- ---------------------------------------------------------------------------
-- 2. The history table
-- ---------------------------------------------------------------------------
create table public.lifecycle_events (
  id bigint generated always as identity primary key,
  entity text not null check (entity in ('registration', 'booking')),
  registration_id uuid references public.registrations (id) on delete cascade,
  booking_id uuid references public.bookings (id) on delete cascade,
  student_id uuid not null references auth.users (id) on delete cascade,
  center_id text references public.centers (id) on delete cascade,
  event text not null check (event in (
    'registration_requested', 'registration_details_updated',
    'registration_correction_requested', 'registration_resubmitted',
    'registration_confirmed', 'registration_rejected', 'registration_canceled',
    'registration_fee_status_changed',
    'registration_change_requested', 'registration_change_applied',
    'booking_requested', 'booking_confirmed', 'booking_rejected', 'booking_canceled',
    'booking_hold_expired', 'booking_payment_status_changed')),
  from_status text,
  to_status text,
  actor_role text not null check (actor_role in (
    'student', 'center_owner', 'center_staff', 'admin', 'system', 'other')),
  actor_id uuid,
  reason text check (reason is null or char_length(reason) <= 1000),
  details jsonb not null default '{}'::jsonb check (jsonb_typeof(details) = 'object'),
  occurred_at timestamptz not null,
  recorded_at timestamptz not null default now(),
  constraint lifecycle_events_one_entity check (
    (entity = 'registration' and registration_id is not null and booking_id is null)
    or (entity = 'booking' and booking_id is not null and registration_id is null))
);
create index lifecycle_events_registration on public.lifecycle_events (registration_id, id)
  where registration_id is not null;
create index lifecycle_events_booking on public.lifecycle_events (booking_id, id)
  where booking_id is not null;
create index lifecycle_events_student on public.lifecycle_events (student_id);
create index lifecycle_events_center on public.lifecycle_events (center_id, occurred_at desc);

alter table public.lifecycle_events enable row level security;
-- Read only through the timeline functions below.
revoke all on public.lifecycle_events from anon, authenticated;

create function public.lifecycle_events_append_only()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  -- A delete inside another trigger is the cascade of an account, registration
  -- or booking deletion (privacy); any other change is refused.
  if tg_op = 'DELETE' and pg_trigger_depth() > 1 then
    return old;
  end if;
  raise exception 'the lifecycle history is append-only' using errcode = '42501';
end;
$$;
revoke all on function public.lifecycle_events_append_only() from public, anon, authenticated;
create trigger lifecycle_events_append_only
  before update or delete on public.lifecycle_events
  for each row execute function public.lifecycle_events_append_only();

-- ---------------------------------------------------------------------------
-- 3. Who acted
-- ---------------------------------------------------------------------------
-- The role of the signed-in account for a change of a student's record at a
-- center. p_prefer_admin: the change came through an administrator function
-- (an administrator cancellation is the only change ended "by the system"
-- with a signed-in actor).
create function public.lifecycle_actor_role(p_student uuid, p_center text, p_prefer_admin boolean)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  v_role text;
  v_admin boolean;
begin
  if me is null then return 'system'; end if;
  if me = p_student then return 'student'; end if;
  v_admin := exists (select 1 from public.role_grants g
                      where g.account_id = me and g.role = 'thanawia_admin' and g.status = 'active');
  if p_prefer_admin and v_admin then return 'admin'; end if;
  select g.role into v_role from public.role_grants g
   where g.account_id = me and g.status = 'active' and g.center_id = p_center
     and g.role in ('center_owner', 'center_staff')
   order by g.role = 'center_owner' desc
   limit 1;
  if v_role is not null then return v_role; end if;
  if v_admin then return 'admin'; end if;
  return 'other';
end;
$$;
revoke all on function public.lifecycle_actor_role(uuid, text, boolean) from public, anon, authenticated;

create function public.write_lifecycle_event(
  p_entity text, p_id uuid, p_student uuid, p_center text, p_event text,
  p_from text, p_to text, p_role text, p_reason text, p_details jsonb, p_at timestamptz)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.lifecycle_events (entity, registration_id, booking_id, student_id, center_id,
                                       event, from_status, to_status, actor_role, actor_id,
                                       reason, details, occurred_at)
  values (p_entity,
          case when p_entity = 'registration' then p_id end,
          case when p_entity = 'booking' then p_id end,
          p_student, p_center, p_event, p_from, p_to, p_role,
          -- Only an administrator's account is kept (accountability); students
          -- and center members are named by role.
          case when p_role = 'admin' then auth.uid() end,
          nullif(btrim(coalesce(p_reason, '')), ''), coalesce(p_details, '{}'::jsonb),
          coalesce(p_at, public.app_now()))
$$;
revoke all on function public.write_lifecycle_event(text, uuid, uuid, text, text, text, text, text, text, jsonb, timestamptz)
  from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 4. Registration events
-- ---------------------------------------------------------------------------
create function public.lifecycle_from_registration()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_role text := public.lifecycle_actor_role(new.student_id, new.center_id, false);
begin
  if tg_op = 'INSERT' then
    perform public.write_lifecycle_event('registration', new.id, new.student_id, new.center_id,
      'registration_requested', null, new.status, v_role, null,
      jsonb_strip_nulls(jsonb_build_object('academic_year_id', new.academic_year_id,
                                           'version', new.version,
                                           'previous_id', new.previous_id)),
      new.submitted_at);
    return null;
  end if;

  if new.version > old.version then
    perform public.write_lifecycle_event('registration', new.id, new.student_id, new.center_id,
      'registration_details_updated', old.status, new.status, v_role, null,
      jsonb_build_object('version', new.version), null);
  end if;
  if old.correction_message is null and new.correction_message is not null then
    perform public.write_lifecycle_event('registration', new.id, new.student_id, new.center_id,
      'registration_correction_requested', old.status, new.status, v_role, new.correction_message,
      jsonb_build_object('version', new.version), null);
  elsif old.correction_message is not null and new.correction_message is null
        and new.status = 'pending' then
    perform public.write_lifecycle_event('registration', new.id, new.student_id, new.center_id,
      'registration_resubmitted', old.status, new.status, v_role, null,
      jsonb_build_object('version', new.version), null);
  end if;
  if new.status is distinct from old.status then
    perform public.write_lifecycle_event('registration', new.id, new.student_id, new.center_id,
      case new.status
        when 'confirmed' then 'registration_confirmed'
        when 'rejected' then 'registration_rejected'
        else 'registration_canceled' end,
      old.status, new.status, v_role,
      case when new.status in ('rejected', 'canceled') then new.reason end,
      jsonb_strip_nulls(jsonb_build_object('ended_by', new.ended_by,
                                           'decided_version', new.decided_version)),
      coalesce(new.decided_at, public.app_now()));
  end if;
  if new.fee_status is distinct from old.fee_status then
    perform public.write_lifecycle_event('registration', new.id, new.student_id, new.center_id,
      'registration_fee_status_changed', new.status, new.status, v_role, null,
      jsonb_build_object('fee_from', old.fee_status, 'fee_to', new.fee_status), null);
  end if;
  return null;
end;
$$;
revoke all on function public.lifecycle_from_registration() from public, anon, authenticated;
create trigger registrations_lifecycle
  after insert or update of status, version, correction_message, fee_status on public.registrations
  for each row execute function public.lifecycle_from_registration();

create function public.lifecycle_from_correction_request()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.registrations;
begin
  select * into r from public.registrations where id = new.registration_id;
  if tg_op = 'INSERT' then
    perform public.write_lifecycle_event('registration', r.id, r.student_id, r.center_id,
      'registration_change_requested', r.status, r.status,
      public.lifecycle_actor_role(r.student_id, r.center_id, false), new.note,
      jsonb_build_object('correction_id', new.id), new.created_at);
  elsif new.status = 'applied' and old.status = 'pending' then
    perform public.write_lifecycle_event('registration', r.id, r.student_id, r.center_id,
      'registration_change_applied', r.status, r.status,
      public.lifecycle_actor_role(r.student_id, r.center_id, false), null,
      jsonb_build_object('correction_id', new.id), new.decided_at);
  end if;
  return null;
end;
$$;
revoke all on function public.lifecycle_from_correction_request() from public, anon, authenticated;
create trigger correction_requests_lifecycle
  after insert or update of status on public.correction_requests
  for each row execute function public.lifecycle_from_correction_request();

-- ---------------------------------------------------------------------------
-- 5. Booking events
-- ---------------------------------------------------------------------------
create function public.booking_center(p_period_id text)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select br.center_id from public.booking_periods p
    join public.offerings o on o.id = p.offering_id
    left join public.branches br on br.id = o.branch_id
   where p.id = p_period_id
$$;
revoke all on function public.booking_center(text) from public, anon, authenticated;

create function public.lifecycle_from_booking()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_center text := public.booking_center(new.period_id);
  v_expired boolean := tg_op = 'UPDATE' and new.expired_hold and not old.expired_hold;
  v_role text;
begin
  if v_expired then
    v_role := 'system';
  else
    v_role := public.lifecycle_actor_role(new.student_id, v_center,
                tg_op = 'UPDATE' and new.ended_by = 'system');
  end if;
  if tg_op = 'INSERT' then
    perform public.write_lifecycle_event('booking', new.id, new.student_id, v_center,
      'booking_requested', null, new.status, v_role, null,
      jsonb_build_object('period_id', new.period_id, 'hold_ends_at', new.hold_ends_at),
      new.requested_at);
    return null;
  end if;
  if new.status is distinct from old.status then
    perform public.write_lifecycle_event('booking', new.id, new.student_id, v_center,
      case
        when v_expired then 'booking_hold_expired'
        when new.status = 'confirmed' then 'booking_confirmed'
        when new.status = 'rejected' then 'booking_rejected'
        else 'booking_canceled' end,
      old.status, new.status, v_role,
      case when new.status in ('rejected', 'canceled') and not v_expired then new.reason end,
      jsonb_strip_nulls(jsonb_build_object('ended_by', new.ended_by)),
      -- An expired hold ended when its time ran out, whenever it was closed.
      case when v_expired then least(new.hold_ends_at, coalesce(new.decided_at, public.app_now()))
           else coalesce(new.decided_at, public.app_now()) end);
  end if;
  if new.payment_status is distinct from old.payment_status then
    perform public.write_lifecycle_event('booking', new.id, new.student_id, v_center,
      'booking_payment_status_changed', new.status, new.status, v_role, null,
      jsonb_build_object('payment_from', old.payment_status, 'payment_to', new.payment_status), null);
  end if;
  return null;
end;
$$;
revoke all on function public.lifecycle_from_booking() from public, anon, authenticated;
create trigger bookings_lifecycle
  after insert or update of status, payment_status on public.bookings
  for each row execute function public.lifecycle_from_booking();

-- ---------------------------------------------------------------------------
-- 6. Timelines
-- ---------------------------------------------------------------------------
-- The common part: the events of one entity, oldest first, with how a viewer
-- sees each actor. p_view: 'student', 'center' or 'admin'.
create function public.lifecycle_timeline(p_entity text, p_id uuid, p_view text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'complete', coalesce(bool_or(e.event in ('registration_requested', 'booking_requested')), false),
    'recorded_since', min(e.recorded_at),
    'events', coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
        'id', e.id,
        'event', e.event,
        'from', e.from_status,
        'to', e.to_status,
        'at', e.occurred_at,
        'actor', case
          when p_view = 'admin' then e.actor_role
          when e.actor_role = 'student' then 'student'
          when e.actor_role in ('center_owner', 'center_staff') and p_view = 'center' then e.actor_role
          when e.actor_role in ('center_owner', 'center_staff') then 'center'
          when e.actor_role = 'admin' then 'thanawia'
          when e.actor_role = 'system' then 'system'
          else 'other' end,
        'actor_id', case when p_view = 'admin' then e.actor_id end,
        'reason', e.reason,
        'details', case when p_view = 'student'
                        then e.details - 'period_id' - 'correction_id' - 'decided_version'
                        else e.details end)) order by e.id), '[]'::jsonb))
    from public.lifecycle_events e
   where (p_entity = 'registration' and e.registration_id = p_id)
      or (p_entity = 'booking' and e.booking_id = p_id)
$$;
revoke all on function public.lifecycle_timeline(text, uuid, text) from public, anon, authenticated;

-- The student's own registration or booking.
create function public.my_lifecycle_history(p_entity text, p_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  v_status text;
  v_confirmed timestamptz;
begin
  if me is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;
  if p_entity = 'registration' then
    select r.status, r.confirmed_at into v_status, v_confirmed
      from public.registrations r where r.id = p_id and r.student_id = me;
  elsif p_entity = 'booking' then
    select b.status, b.confirmed_at into v_status, v_confirmed
      from public.bookings b where b.id = p_id and b.student_id = me;
  end if;
  if v_status is null then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_found');
  end if;
  return jsonb_build_object('outcome', 'history', 'entity', p_entity, 'id', p_id,
                            'status', v_status, 'confirmed_at', v_confirmed)
         || public.lifecycle_timeline(p_entity, p_id, 'student');
end;
$$;

-- A registration or booking at the member's center.
create function public.center_lifecycle_history(p_entity text, p_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_center text;
  v_status text;
  v_confirmed timestamptz;
begin
  if auth.uid() is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;
  if p_entity = 'registration' then
    select r.center_id, r.status, r.confirmed_at into v_center, v_status, v_confirmed
      from public.registrations r where r.id = p_id;
  elsif p_entity = 'booking' then
    select public.booking_center(b.period_id), b.status, b.confirmed_at
      into v_center, v_status, v_confirmed
      from public.bookings b where b.id = p_id;
  end if;
  if v_status is null or v_center is null or not public.is_center_member(v_center) then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_found');
  end if;
  return jsonb_build_object('outcome', 'history', 'entity', p_entity, 'id', p_id,
                            'status', v_status, 'confirmed_at', v_confirmed)
         || public.lifecycle_timeline(p_entity, p_id, 'center');
end;
$$;

-- Any registration or booking, for administrators (read is audited).
create function public.admin_lifecycle_history(p_entity text, p_id uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate(false);
  v_center text;
  v_status text;
  v_confirmed timestamptz;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if p_entity = 'registration' then
    select r.center_id, r.status, r.confirmed_at into v_center, v_status, v_confirmed
      from public.registrations r where r.id = p_id;
  elsif p_entity = 'booking' then
    select public.booking_center(b.period_id), b.status, b.confirmed_at
      into v_center, v_status, v_confirmed
      from public.bookings b where b.id = p_id;
  end if;
  if v_status is null then return jsonb_build_object('reason', 'not_found'); end if;
  perform public.admin_audit('view_history', p_entity, p_id::text, v_center, null, '{}'::jsonb);
  return jsonb_build_object('outcome', 'history', 'entity', p_entity, 'id', p_id,
                            'status', v_status, 'confirmed_at', v_confirmed)
         || public.lifecycle_timeline(p_entity, p_id, 'admin');
end;
$$;

revoke all on function public.my_lifecycle_history(text, uuid) from public, anon;
revoke all on function public.center_lifecycle_history(text, uuid) from public, anon;
revoke all on function public.admin_lifecycle_history(text, uuid) from public, anon;
grant execute on function public.my_lifecycle_history(text, uuid) to authenticated;
grant execute on function public.center_lifecycle_history(text, uuid) to authenticated;
grant execute on function public.admin_lifecycle_history(text, uuid) to authenticated;

commit;
