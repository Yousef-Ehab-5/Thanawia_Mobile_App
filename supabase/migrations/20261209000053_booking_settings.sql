-- Thanawia, migration 53: the platform owner's booking settings (9 December 2026).
--
-- * The platform-wide switch (platform_flags.real_bookings_enabled) gets its one
--   setter: a platform owner with two-step verification, a written reason and,
--   to switch it on, the typed words OPEN REAL BOOKINGS. Every change is kept in
--   an append-only history and the audit log. This file does NOT set it.
-- * No eligibility rule changes. Switching it on opens no class by itself (each
--   class still needs the owner's own decision) and no annual registration (each
--   center still needs its own authorization).
-- * The class "Booking management" answer also says what else a student needs:
--   weekly times, an account that can decide requests, each period's own
--   problems and the annual registration rule.

begin;

create table public.platform_booking_events (
  id bigint generated always as identity primary key,
  enabled boolean not null,
  reason text not null check (char_length(btrim(reason)) between 10 and 500),
  -- No foreign key: the history outlives the account.
  actor uuid not null,
  at timestamptz not null default now()
);
create trigger platform_booking_events_append_only before update or delete on public.platform_booking_events
  for each row execute function public.refuse_history_change();
alter table public.platform_booking_events enable row level security;
revoke all on public.platform_booking_events from public, anon, authenticated;

create function public.admin_booking_settings()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate(true);
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  return jsonb_build_object(
    'outcome', 'settings',
    'enabled', coalesce((select f.real_bookings_enabled from public.platform_flags f), false),
    'environment', public.platform_environment(),
    -- Real classes that would take requests as soon as the switch is on.
    'would_open', coalesce((
      select jsonb_agg(jsonb_build_object('offering_id', o.id, 'teacher', t.name, 'center', c.name,
               'title', coalesce(d.title, o.group_label, s.name)) order by t.name, o.id)
        from public.offerings o
        join public.teachers t on t.id = o.teacher_id
        join public.subjects s on s.id = o.subject_id
        join public.group_booking_settings gs on gs.offering_id = o.id and gs.bookings_enabled
        left join public.class_details d on d.offering_id = o.id
        left join public.centers c on c.id = public.offering_center(o.id)
       where not o.is_demo and public.class_booking_state(o.id) = 'open'
         and cardinality(array_remove(public.class_eligibility_reasons(o.id), 'real_bookings_not_open')) = 0),
      '[]'::jsonb),
    -- Real centers whose annual registration was authorized separately.
    'registration_centers', coalesce((
      select jsonb_agg(c.name order by c.name)
        from public.center_registration_authorizations a
        join public.centers c on c.id = a.center_id
       where a.open and not c.is_demo), '[]'::jsonb),
    'waiting_requests', (select count(*) from public.bookings b
        where not b.is_demo and b.status = 'pending' and public.app_now() < b.hold_ends_at),
    'confirmed_bookings', (select count(*) from public.bookings b
        where not b.is_demo and b.status = 'confirmed'),
    'history', coalesce((
      select jsonb_agg(jsonb_build_object('enabled', e.enabled, 'reason', e.reason, 'at', e.at,
               'by', u.email) order by e.id desc)
        from public.platform_booking_events e
        left join auth.users u on u.id = e.actor), '[]'::jsonb));
end;
$$;

create function public.admin_set_real_bookings(p_enabled boolean, p_reason text, p_confirmation text default null)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate(true);
  v_reason text := btrim(coalesce(p_reason, ''));
  v_now boolean;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if p_enabled is null then return jsonb_build_object('reason', 'invalid_action'); end if;
  if char_length(v_reason) not between 10 and 500 then
    return jsonb_build_object('reason', 'reason_required');
  end if;
  if p_enabled and btrim(coalesce(p_confirmation, '')) <> 'OPEN REAL BOOKINGS' then
    return jsonb_build_object('reason', 'confirmation_required');
  end if;
  -- One change at a time.
  select f.real_bookings_enabled into v_now from public.platform_flags f for update;
  if v_now is null then return jsonb_build_object('reason', 'not_found'); end if;
  if v_now = p_enabled then return jsonb_build_object('reason', 'no_change'); end if;
  update public.platform_flags f set real_bookings_enabled = p_enabled where f.id;
  insert into public.platform_booking_events (enabled, reason, actor) values (p_enabled, v_reason, auth.uid());
  perform public.admin_audit(case when p_enabled then 'real_bookings_on' else 'real_bookings_off' end,
                             'platform', 'real_bookings', null, v_reason, '{}'::jsonb);
  return jsonb_build_object('outcome', 'saved', 'enabled', p_enabled);
end;
$$;

-- A period's own reasons, whatever the class's gates say (the same tests as
-- period_availability, all of them rather than the first).
create function public.period_own_problems(p_period_id text)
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
      case when p.quota - (select count(*) from public.bookings b
                            where b.period_id = p.id and public.booking_holds_seat(b, t.at)) <= 0
           then 'no_seats' end], null)
  end
    from public.booking_periods p, t, s
   where p.id = p_period_id
$$;

alter function public.class_booking_json(text) rename to class_booking_json_basic;

create function public.class_booking_json(p_offering_id text)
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
        select jsonb_agg(e.item || jsonb_build_object('problems',
                 to_jsonb(public.period_own_problems(e.item ->> 'id'))) order by e.n)
          from jsonb_array_elements(j.v -> 'periods') with ordinality as e(item, n)), '[]'::jsonb))
    from public.offerings o,
         lateral (select public.class_booking_json_basic(o.id) as v) j
   where o.id = p_offering_id
$$;

revoke all on function
  public.period_own_problems(text),
  public.class_booking_json_basic(text),
  public.class_booking_json(text)
  from public, anon, authenticated;

revoke all on function public.admin_booking_settings(), public.admin_set_real_bookings(boolean, text, text)
  from public, anon;
grant execute on function public.admin_booking_settings(), public.admin_set_real_bookings(boolean, text, text)
  to authenticated;

commit;
