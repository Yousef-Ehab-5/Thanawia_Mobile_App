-- Per-class booking authorization.
--
-- A real class takes bookings only when EVERY condition holds:
--   1. it is published, and its teacher is published, verified, not suspended
--      and not archived;
--   2. center class: the center's existing conditions (verified, not suspended,
--      written agreement in effect);
--      independent class: approved review and a written teacher agreement in
--      effect;
--   3. the platform switch platform_flags.real_bookings_enabled (the master:
--      this migration neither sets it nor adds a setter);
--   4. a platform owner has opened THIS class. No row means closed.
--
-- pause: no new requests; waiting requests can still be decided.
-- close: no new requests and no further confirmations.
-- Neither one changes any existing booking.
-- Demo classes behave as before unless an administrator pauses or closes one.
-- Annual registration keeps its own, unchanged gate (migration 39).
begin;

create table public.teacher_agreements (
  id uuid primary key default gen_random_uuid(),
  teacher_id text not null references public.teachers (id),
  reference text not null check (char_length(btrim(reference)) between 2 and 100),
  signed_on date not null,
  effective_from date not null,
  effective_until date,
  status text not null default 'active' check (status in ('active', 'revoked')),
  recorded_by uuid not null,
  recorded_at timestamptz not null default now(),
  revoked_by uuid,
  revoked_at timestamptz,
  revoke_reason text check (revoke_reason is null or char_length(btrim(revoke_reason)) between 3 and 500),
  check (effective_from >= signed_on),
  check (effective_until is null or effective_until >= effective_from),
  check ((status = 'revoked') = (revoked_at is not null))
);
create unique index teacher_agreements_one_active on public.teacher_agreements (teacher_id)
  where status = 'active';

create table public.class_booking_authorizations (
  offering_id text primary key references public.offerings (id) on delete cascade,
  state text not null check (state in ('open', 'paused', 'closed')),
  reason text not null,
  updated_by uuid not null,
  updated_at timestamptz not null default now()
);

-- History is kept even if a class were ever removed: no foreign keys.
create table public.class_booking_events (
  id bigint generated always as identity primary key,
  offering_id text not null,
  from_state text not null check (from_state in ('open', 'paused', 'closed')),
  to_state text not null check (to_state in ('open', 'paused', 'closed')),
  reason text not null,
  actor uuid not null,
  at timestamptz not null default now()
);
create index class_booking_events_offering_idx on public.class_booking_events (offering_id, id desc);

create function public.refuse_history_change()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  raise exception 'booking activation history is append-only' using errcode = '42501';
end;
$$;
create trigger class_booking_events_append_only before update or delete on public.class_booking_events
  for each row execute function public.refuse_history_change();

alter table public.teacher_agreements enable row level security;
alter table public.class_booking_authorizations enable row level security;
alter table public.class_booking_events enable row level security;
revoke all on public.teacher_agreements, public.class_booking_authorizations, public.class_booking_events
  from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Eligibility
-- ---------------------------------------------------------------------------
-- The organizer's side: what must hold before the group can be switched on.
create function public.class_organizer_block_reasons(p_offering_id text)
returns text[]
language sql
stable
security definer
set search_path = ''
as $$
  select case
    when o.is_demo then array[]::text[]
    when public.offering_center(o.id) is not null
      then coalesce(public.booking_block_reasons(public.offering_center(o.id)), array['no_center'])
    when d.offering_id is null then array['no_center']
    else array_remove(array[
      case when d.review_status <> 'approved' then 'class_not_approved' end,
      case when t.verification_status <> 'verified' then 'teacher_not_verified' end,
      case when t.suspended_at is not null then 'teacher_suspended' end,
      case when t.archived_at is not null then 'teacher_archived' end,
      case when not exists (select 1 from public.teacher_agreements a
                             where a.teacher_id = t.id and a.status = 'active'
                               and a.effective_from <= public.cairo_today(public.app_now())
                               and (a.effective_until is null
                                    or a.effective_until >= public.cairo_today(public.app_now())))
           then 'no_agreement_in_effect' end,
      case when not coalesce((select f.real_bookings_enabled from public.platform_flags f), false)
           then 'real_bookings_not_open' end], null)
  end
    from public.offerings o
    join public.teachers t on t.id = o.teacher_id
    left join public.class_details d on d.offering_id = o.id and d.hosting <> 'center'
   where o.id = p_offering_id
$$;

-- Everything except the administrator's own decision about this class.
create function public.class_eligibility_reasons(p_offering_id text)
returns text[]
language sql
stable
security definer
set search_path = ''
as $$
  select case when o.is_demo then array[]::text[] else
    array_remove(array[
      case when o.status <> 'published' then 'class_not_published' end,
      case when t.status <> 'published' then 'teacher_not_published' end,
      case when public.offering_center(o.id) is not null and t.verification_status <> 'verified'
           then 'teacher_not_verified' end,
      case when public.offering_center(o.id) is not null and t.suspended_at is not null
           then 'teacher_suspended' end,
      case when public.offering_center(o.id) is not null and t.archived_at is not null
           then 'teacher_archived' end], null)
    || public.class_organizer_block_reasons(o.id)
  end
    from public.offerings o
    join public.teachers t on t.id = o.teacher_id
   where o.id = p_offering_id
$$;

create function public.class_booking_state(p_offering_id text)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select a.state from public.class_booking_authorizations a where a.offering_id = p_offering_id),
    case when (select o.is_demo from public.offerings o where o.id = p_offering_id) then 'open' else 'closed' end)
$$;

-- Why a new booking request is refused today (empty: it is accepted).
create function public.class_booking_block_reasons(p_offering_id text)
returns text[]
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(public.class_eligibility_reasons(p_offering_id), array['not_found'])
    || case public.class_booking_state(p_offering_id)
         when 'open' then array[]::text[]
         when 'paused' then array['class_paused']
         else array['class_closed'] end
$$;
revoke all on function public.class_organizer_block_reasons(text) from public, anon, authenticated;
revoke all on function public.class_eligibility_reasons(text) from public, anon, authenticated;
revoke all on function public.class_booking_state(text) from public, anon, authenticated;
revoke all on function public.class_booking_block_reasons(text) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Enforcement: the existing gates now ask about the class
-- ---------------------------------------------------------------------------
create or replace function public.refuse_unauthorized_real_booking()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_offering text;
  v_reasons text[];
begin
  if tg_op = 'UPDATE' and not (new.status = 'confirmed' and old.status is distinct from 'confirmed') then
    return new;
  end if;
  select p.offering_id into v_offering from public.booking_periods p where p.id = new.period_id;
  v_reasons := public.class_booking_block_reasons(v_offering);
  -- A paused class still lets its organizer decide the requests already waiting.
  if tg_op = 'UPDATE' then v_reasons := array_remove(v_reasons, 'class_paused'); end if;
  if cardinality(v_reasons) > 0 then
    raise exception 'bookings for this class are not authorized' using errcode = '23514';
  end if;
  return new;
end;
$$;

create or replace function public.validate_group_booking_settings()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_demo boolean;
  v_center text;
  v_teacher text;
  v_reasons text[];
begin
  select o.is_demo, public.offering_center(o.id), o.teacher_id into v_demo, v_center, v_teacher
    from public.offerings o where o.id = new.offering_id;
  if new.bookings_enabled and not coalesce(v_demo, false) then
    v_reasons := coalesce(public.class_organizer_block_reasons(new.offering_id), array['no_center']);
    if cardinality(v_reasons) > 0 then
      raise exception 'a real group can take bookings only with a written agreement (%)',
        array_to_string(v_reasons, ', ') using errcode = '23514';
    end if;
    if v_center is not null then
      select a.reference into new.agreement_reference from public.center_agreements a
       where a.center_id = v_center and a.status = 'active';
    else
      select a.reference into new.agreement_reference from public.teacher_agreements a
       where a.teacher_id = v_teacher and a.status = 'active';
    end if;
    if nullif(btrim(coalesce(new.agreement_reference, '')), '') is null then
      raise exception 'a real group can take bookings only with a written agreement'
        using errcode = '23514';
    end if;
  end if;
  return new;
end;
$$;

-- Availability: a blocked class is "not_enabled", and an independent class is
-- staffed by its teacher's account.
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
  select count(*) into taken from public.bookings bk
   where bk.period_id = p.id and public.booking_holds_seat(bk, t);
  if p.quota - taken > 0 then
    return query select 'available'::text, (p.quota - taken)::integer;
  else
    return query select 'no_seats'::text, 0;
  end if;
end;
$$;

-- A center's confirmation of a blocked class gets an answer, not an error.
alter function public.decide_booking(uuid, boolean, text) rename to decide_booking_checked;
revoke all on function public.decide_booking_checked(uuid, boolean, text) from public, anon, authenticated;
create function public.decide_booking(p_booking_id uuid, p_confirm boolean, p_reason text default null)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  return public.decide_booking_checked(p_booking_id, p_confirm, p_reason);
exception when check_violation then
  return jsonb_build_object('outcome', 'refused', 'reason', 'not_authorized');
end;
$$;

-- ---------------------------------------------------------------------------
-- Administrator: booking management of one class
-- ---------------------------------------------------------------------------
create function public.class_booking_json(p_offering_id text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'offering_id', o.id,
    'is_demo', o.is_demo,
    'publication_status', o.status,
    'hosting', coalesce(d.hosting, case when c.id is null then null else 'center' end),
    'delivery_mode', d.delivery_mode,
    'title', coalesce(d.title, o.group_label),
    'subject', su.name,
    'teacher_id', t.id, 'teacher', t.name,
    'teacher_status', t.status,
    'teacher_verification', t.verification_status,
    'teacher_suspended', t.suspended_at is not null,
    'center_id', c.id, 'center', c.name,
    'center_verification', c.verification_status,
    'center_suspended', c.suspended_at is not null,
    'review_status', d.review_status,
    'agreement', case when c.id is not null then
        (select jsonb_build_object('reference', a.reference, 'effective_from', a.effective_from,
                  'effective_until', a.effective_until)
           from public.center_agreements a where a.center_id = c.id and a.status = 'active')
      else
        (select jsonb_build_object('id', a.id, 'reference', a.reference, 'effective_from', a.effective_from,
                  'effective_until', a.effective_until)
           from public.teacher_agreements a where a.teacher_id = t.id and a.status = 'active')
      end,
    'platform_open', coalesce((select f.real_bookings_enabled from public.platform_flags f), false),
    'organizer_enabled', coalesce((select s.bookings_enabled from public.group_booking_settings s
                                    where s.offering_id = o.id), false),
    'state', public.class_booking_state(o.id),
    'eligibility_reasons', to_jsonb(public.class_eligibility_reasons(o.id)),
    'block_reasons', to_jsonb(public.class_booking_block_reasons(o.id)),
    'periods', coalesce((
      select jsonb_agg(jsonb_build_object('id', p.id, 'label', p.label, 'starts_on', p.starts_on,
               'ends_on', p.ends_on, 'opens_on', p.opens_on, 'bookings_open', p.bookings_open,
               'quota', p.quota, 'used', public.period_seats_used(p.id),
               'availability', a.code, 'seats_left', a.seats_left) order by p.starts_on)
        from public.booking_periods p
        left join lateral public.period_availability(p.id) a on true
       where p.offering_id = o.id), '[]'::jsonb),
    'confirmed_bookings', (select count(*) from public.bookings b
        join public.booking_periods p on p.id = b.period_id
       where p.offering_id = o.id and b.status = 'confirmed'),
    'history', coalesce((
      select jsonb_agg(jsonb_build_object('from', e.from_state, 'to', e.to_state, 'reason', e.reason,
               'at', e.at, 'by', u.email) order by e.id desc)
        from public.class_booking_events e
        left join auth.users u on u.id = e.actor
       where e.offering_id = o.id), '[]'::jsonb))
    from public.offerings o
    join public.teachers t on t.id = o.teacher_id
    join public.subjects su on su.id = o.subject_id
    left join public.class_details d on d.offering_id = o.id
    left join public.centers c on c.id = public.offering_center(o.id)
   where o.id = p_offering_id
$$;
revoke all on function public.class_booking_json(text) from public, anon, authenticated;

create function public.admin_class_booking(p_offering_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if not exists (select 1 from public.offerings o where o.id = p_offering_id
                    and (not public.catalog_real_only() or not o.is_demo)) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  return jsonb_build_object('outcome', 'booking') || public.class_booking_json(p_offering_id);
end;
$$;

create function public.admin_set_class_booking(p_offering_id text, p_action text, p_reason text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate(true);
  v_reason text := btrim(coalesce(p_reason, ''));
  v_from text;
  v_to text;
  v_reasons text[];
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if char_length(v_reason) not between 10 and 500 then
    return jsonb_build_object('reason', 'reason_required');
  end if;
  -- One decision at a time for this class.
  perform 1 from public.offerings o where o.id = p_offering_id for update;
  if not found then return jsonb_build_object('reason', 'not_found'); end if;
  v_from := public.class_booking_state(p_offering_id);
  v_to := case p_action when 'open' then 'open' when 'reopen' then 'open'
                        when 'pause' then 'paused' when 'close' then 'closed' end;
  if v_to is null then return jsonb_build_object('reason', 'invalid_action'); end if;
  if v_to = v_from or (v_to = 'paused' and v_from <> 'open') then
    return jsonb_build_object('reason', 'invalid_transition', 'state', v_from);
  end if;
  if v_to = 'open' then
    v_reasons := public.class_eligibility_reasons(p_offering_id);
    if cardinality(v_reasons) > 0 then
      return jsonb_build_object('reason', 'not_eligible', 'block_reasons', to_jsonb(v_reasons));
    end if;
  end if;
  insert into public.class_booking_authorizations (offering_id, state, reason, updated_by)
  values (p_offering_id, v_to, v_reason, auth.uid())
  on conflict (offering_id) do update set state = excluded.state, reason = excluded.reason,
    updated_by = excluded.updated_by, updated_at = now();
  insert into public.class_booking_events (offering_id, from_state, to_state, reason, actor)
  values (p_offering_id, v_from, v_to, v_reason, auth.uid());
  perform public.admin_audit('booking_' || v_to, 'offering', p_offering_id,
                             public.offering_center(p_offering_id), v_reason,
                             jsonb_build_object('from', v_from, 'to', v_to));
  return jsonb_build_object('outcome', 'saved', 'state', v_to);
end;
$$;

-- What the class's own organizer may know: its state and why it is blocked.
create function public.class_booking_status(p_offering_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not (
       coalesce(public.is_center_member(public.offering_center(p_offering_id)), false)
       or exists (select 1 from public.offerings o
                   where o.id = p_offering_id and public.is_teacher_account(o.teacher_id))) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  return jsonb_build_object('outcome', 'status', 'state', public.class_booking_state(p_offering_id),
    'block_reasons', to_jsonb(public.class_booking_block_reasons(p_offering_id)));
end;
$$;

create function public.admin_teacher_agreements(p_teacher_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  return jsonb_build_object('outcome', 'agreements', 'agreements', coalesce((
    select jsonb_agg(jsonb_build_object('id', a.id, 'reference', a.reference, 'signed_on', a.signed_on,
             'effective_from', a.effective_from, 'effective_until', a.effective_until, 'status', a.status,
             'recorded_at', a.recorded_at, 'revoke_reason', a.revoke_reason) order by a.recorded_at desc)
      from public.teacher_agreements a where a.teacher_id = p_teacher_id), '[]'::jsonb));
end;
$$;

create function public.admin_record_teacher_agreement(
  p_teacher_id text, p_reference text, p_signed_on date, p_effective_from date,
  p_effective_until date, p_reason text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate(true);
  v_demo boolean;
  v_id uuid;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if char_length(btrim(coalesce(p_reason, ''))) < 10 then
    return jsonb_build_object('reason', 'reason_required');
  end if;
  select t.is_demo into v_demo from public.teachers t where t.id = p_teacher_id for update;
  if v_demo is null then return jsonb_build_object('reason', 'not_found'); end if;
  if v_demo then return jsonb_build_object('reason', 'demo_teacher'); end if;
  if char_length(btrim(coalesce(p_reference, ''))) not between 2 and 100
     or p_signed_on is null or p_signed_on > public.cairo_today(public.app_now())
     or p_effective_from is null or p_effective_from < p_signed_on
     or (p_effective_until is not null and p_effective_until < p_effective_from) then
    return jsonb_build_object('reason', 'invalid_agreement');
  end if;
  if exists (select 1 from public.teacher_agreements a where a.teacher_id = p_teacher_id and a.status = 'active') then
    return jsonb_build_object('reason', 'agreement_exists');
  end if;
  insert into public.teacher_agreements (teacher_id, reference, signed_on, effective_from, effective_until, recorded_by)
  values (p_teacher_id, btrim(p_reference), p_signed_on, p_effective_from, p_effective_until, auth.uid())
  returning id into v_id;
  perform public.admin_audit('record_agreement', 'teacher_agreement', v_id::text, null, p_reason,
                             jsonb_build_object('reference', btrim(p_reference), 'teacher_id', p_teacher_id));
  return jsonb_build_object('outcome', 'saved', 'agreement_id', v_id);
end;
$$;

create function public.admin_revoke_teacher_agreement(p_agreement_id uuid, p_reason text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate(true);
  a public.teacher_agreements;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if char_length(btrim(coalesce(p_reason, ''))) < 10 then
    return jsonb_build_object('reason', 'reason_required');
  end if;
  select * into a from public.teacher_agreements x where x.id = p_agreement_id for update;
  if a.id is null then return jsonb_build_object('reason', 'not_found'); end if;
  if a.status <> 'active' then return jsonb_build_object('reason', 'not_active'); end if;
  update public.teacher_agreements x
     set status = 'revoked', revoked_by = auth.uid(), revoked_at = now(), revoke_reason = btrim(p_reason)
   where x.id = a.id;
  update public.group_booking_settings s set bookings_enabled = false
   where s.bookings_enabled
     and s.offering_id in (select o.id from public.offerings o
                            where not o.is_demo and o.teacher_id = a.teacher_id and o.branch_id is null);
  perform public.admin_audit('revoke_agreement', 'teacher_agreement', a.id::text, null, p_reason,
                             jsonb_build_object('reference', a.reference, 'teacher_id', a.teacher_id));
  return jsonb_build_object('outcome', 'revoked');
end;
$$;

-- A recorded agreement is history too: it blocks a permanent delete.
alter function public.teacher_dependencies(text) rename to teacher_dependencies_without_agreements;
create function public.teacher_dependencies(p_teacher_id text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select case when n.c = 0 then d.j || jsonb_build_object('agreements', 0)
         else d.j || jsonb_build_object('agreements', n.c,
                'blockers', (d.j -> 'blockers') || '["has_agreement"]'::jsonb) end
    from (select public.teacher_dependencies_without_agreements(p_teacher_id) as j) d,
         (select count(*) as c from public.teacher_agreements a where a.teacher_id = p_teacher_id) n
$$;
revoke all on function public.teacher_dependencies(text) from public, anon, authenticated;

do $$
declare f text;
begin
  foreach f in array array[
    'decide_booking(uuid, boolean, text)', 'admin_class_booking(text)',
    'admin_set_class_booking(text, text, text)', 'class_booking_status(text)',
    'admin_teacher_agreements(text)',
    'admin_record_teacher_agreement(text, text, date, date, date, text)',
    'admin_revoke_teacher_agreement(uuid, text)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end;
$$;

commit;
