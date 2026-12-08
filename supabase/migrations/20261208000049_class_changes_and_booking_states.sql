-- Migration 49: changes to existing classes protect students' commitments, and
-- students can see each listed class's booking state.
--
--   * A "commitment" is a booking that holds a seat (confirmed, or a live hold)
--     in a period that has not ended. While one exists, the facts the student
--     booked cannot be changed: branch, classification, delivery, area, weekly
--     times, a date range that would cut booked lectures, or capacity below the
--     seats given.
--   * A teacher's change to a center class is applied only by the center, only
--     if the class is still what the teacher was looking at, and only within
--     those protections.
--   * An independent booking period can be edited: its price is fixed once
--     someone holds a seat or has paid, its dates once anyone ever booked it.
--   * class_booking_states() tells anyone only: open, full, paused or closed.
--
-- Nothing here opens a booking or a registration, and no existing row changes.
-- Center staff's own direct editing of center classes and periods is unchanged.

begin;

-- ---------------------------------------------------------------------------
-- What a class is now, in the same keys a proposal uses
-- ---------------------------------------------------------------------------
create function public.sorted_text_array(p_values jsonb)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select coalesce(jsonb_agg(v order by v), '[]'::jsonb)
    from jsonb_array_elements_text(
      case when jsonb_typeof(p_values) = 'array' then p_values else '[]'::jsonb end) v
$$;
revoke all on function public.sorted_text_array(jsonb) from public, anon, authenticated;

-- Weekly times in one comparable form; unreadable input is returned unchanged
-- (the writer then refuses it).
create function public.normalized_slots(p_slots jsonb)
returns jsonb
language plpgsql
stable
set search_path = ''
as $$
begin
  return coalesce((
    select jsonb_agg(jsonb_build_object('day', s ->> 'day', 'start', to_char((s ->> 'start')::time, 'HH24:MI'),
                                        'end', to_char((s ->> 'end')::time, 'HH24:MI'))
                     order by s ->> 'day', (s ->> 'start')::time)
      from jsonb_array_elements(p_slots) s), '[]'::jsonb);
exception when others then
  return p_slots;
end;
$$;
revoke all on function public.normalized_slots(jsonb) from public, anon, authenticated;

create function public.class_snapshot(p_offering_id text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'branch_id', o.branch_id, 'subject_id', o.subject_id, 'group_label', o.group_label,
    'price_piasters', o.price_piasters, 'price_unit', o.price_unit, 'system_id', o.system_id,
    'track_scope', o.track_scope, 'track_ids', public.sorted_text_array(to_jsonb(o.track_ids)),
    'academic_year_id', o.academic_year_id,
    'grade_ids', coalesce((select jsonb_agg(g.grade_id order by g.grade_id)
                             from public.offering_grades g where g.offering_id = o.id), '[]'::jsonb),
    'slots', coalesce((select jsonb_agg(jsonb_build_object('day', s.day,
                                'start', to_char(s.start_time, 'HH24:MI'), 'end', to_char(s.end_time, 'HH24:MI'))
                                order by s.day, s.start_time)
                         from public.schedule_slots s where s.offering_id = o.id), '[]'::jsonb),
    'hosting', coalesce(d.hosting, 'center'), 'delivery_mode', coalesce(d.delivery_mode, 'in_person'),
    'title', d.title, 'description', d.description, 'starts_on', d.starts_on, 'ends_on', d.ends_on,
    'capacity', d.capacity, 'online_platform', d.online_platform, 'area_id', d.area_id)
    from public.offerings o
    left join public.class_details d on d.offering_id = o.id
   where o.id = p_offering_id
$$;
revoke all on function public.class_snapshot(text) from public, anon, authenticated;

-- Seats given in periods that are not over, and the booked lectures' range.
create function public.class_commitments(p_offering_id text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with held as (
    select p.id, count(*)::int as used
      from public.booking_periods p
      join public.bookings b on b.period_id = p.id and public.booking_holds_seat(b, public.app_now())
     where p.offering_id = p_offering_id and p.ends_on >= public.cairo_today(public.app_now())
     group by p.id)
  select jsonb_build_object(
    'bookings', coalesce((select sum(used) from held), 0),
    'most_in_period', coalesce((select max(used) from held), 0),
    'first_date', (select min(s.session_date) from public.period_sessions s where s.period_id in (select id from held)),
    'last_date', (select max(s.session_date) from public.period_sessions s where s.period_id in (select id from held)))
$$;
revoke all on function public.class_commitments(text) from public, anon, authenticated;

-- Why a change would break a commitment, or null. Only keys present in
-- p_new are compared.
create function public.class_change_problem(p_offering_id text, p_new jsonb)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  c jsonb := public.class_commitments(p_offering_id);
  s jsonb := public.class_snapshot(p_offering_id);
  k text;
  v_date date;
  v_capacity integer;
begin
  if s is null or (c ->> 'bookings')::int = 0 then return null; end if;
  if p_new ? 'branch_id' and p_new ->> 'branch_id' is distinct from s ->> 'branch_id' then
    return 'branch_committed';
  end if;
  foreach k in array array['subject_id', 'system_id', 'academic_year_id', 'track_scope'] loop
    -- A class that was never classified may be classified.
    if p_new ? k and s ->> k is not null and p_new ->> k is distinct from s ->> k then
      return 'classification_committed';
    end if;
  end loop;
  if p_new ? 'track_ids' and s ->> 'track_scope' = 'listed'
     and not public.sorted_text_array(p_new -> 'track_ids') @> (s -> 'track_ids') then
    return 'classification_committed';
  end if;
  -- Adding a grade is harmless; removing one is not.
  if p_new ? 'grade_ids' and not public.sorted_text_array(p_new -> 'grade_ids') @> (s -> 'grade_ids') then
    return 'classification_committed';
  end if;
  foreach k in array array['hosting', 'delivery_mode'] loop
    if p_new ? k and p_new ->> k is distinct from s ->> k then return 'delivery_committed'; end if;
  end loop;
  if p_new ? 'area_id' and s ->> 'area_id' is not null and p_new ->> 'area_id' is distinct from s ->> 'area_id' then
    return 'location_committed';
  end if;
  if p_new ? 'slots' and jsonb_typeof(p_new -> 'slots') = 'array' and jsonb_array_length(p_new -> 'slots') > 0
     and public.normalized_slots(p_new -> 'slots') is distinct from public.normalized_slots(s -> 'slots') then
    return 'times_committed';
  end if;
  begin
    v_capacity := (p_new ->> 'capacity')::integer;
    if v_capacity is not null and v_capacity < (c ->> 'most_in_period')::int then
      return 'capacity_below_used';
    end if;
    v_date := (p_new ->> 'ends_on')::date;
    if v_date is not null and v_date < (c ->> 'last_date')::date then return 'dates_committed'; end if;
    v_date := (p_new ->> 'starts_on')::date;
    if v_date is not null and v_date > (c ->> 'first_date')::date then return 'dates_committed'; end if;
  exception when others then
    return 'invalid_form';
  end;
  return null;
end;
$$;
revoke all on function public.class_change_problem(text, jsonb) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Proposed changes to a center class
-- ---------------------------------------------------------------------------
-- What the teacher was looking at when they asked.
alter table public.class_proposals add column base jsonb;

create function public.remember_proposal_base()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.base := case when new.offering_id is not null then public.class_snapshot(new.offering_id) end;
  return new;
end;
$$;
revoke all on function public.remember_proposal_base() from public, anon, authenticated;
create trigger class_proposals_base before insert on public.class_proposals
  for each row execute function public.remember_proposal_base();
update public.class_proposals p set base = public.class_snapshot(p.offering_id)
 where p.status = 'pending' and p.offering_id is not null;

-- The current facts of the teacher's own center class, to start a change from.
create function public.teacher_class_for_change(p_offering_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_center text := public.offering_center(p_offering_id);
begin
  if auth.uid() is null or v_center is null or not exists (
       select 1 from public.offerings o
         join public.teacher_center_affiliations a
           on a.teacher_id = o.teacher_id and a.center_id = v_center and a.status = 'active'
        where o.id = p_offering_id and public.is_teacher_account(o.teacher_id)) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  return jsonb_build_object('outcome', 'class', 'data', public.class_snapshot(p_offering_id),
    'commitments', public.class_commitments(p_offering_id),
    'pending', exists (select 1 from public.class_proposals p
                        where p.offering_id = p_offering_id and p.status = 'pending'));
end;
$$;

-- The center sees what would change, what students hold, and whether the
-- change can be applied at all.
create or replace function public.proposal_json(p public.class_proposals)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('id', p.id, 'teacher_id', p.teacher_id,
    'teacher', (select t.name from public.teachers t where t.id = p.teacher_id),
    'center_id', p.center_id, 'center', (select c.name from public.centers c where c.id = p.center_id),
    'branch_id', p.branch_id, 'branch', (select b.name from public.branches b where b.id = p.branch_id),
    'offering_id', p.offering_id, 'data', p.data, 'status', p.status, 'note', p.note,
    'created_at', p.created_at, 'decided_at', p.decided_at,
    'subject', (select s.name from public.subjects s where s.id = p.data ->> 'subject_id'),
    'grades', (select jsonb_agg(g.name order by g.level) from public.grades g
                where g.id in (select jsonb_array_elements_text(p.data -> 'grade_ids'))),
    'before', p.base,
    'commitments', case when p.status = 'pending' and p.offering_id is not null
                     then public.class_commitments(p.offering_id) end,
    'stale', p.status = 'pending' and p.offering_id is not null
             and p.base is distinct from public.class_snapshot(p.offering_id),
    'blocked', case when p.status = 'pending' and p.offering_id is not null then
                 public.class_change_problem(p.offering_id,
                   coalesce(p.base, '{}'::jsonb) || p.data || jsonb_build_object('branch_id', p.branch_id)) end)
$$;

create or replace function public.center_decide_class_proposal(p_proposal_id uuid, p_approve boolean, p_note text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  p public.class_proposals%rowtype;
  v_note text := nullif(btrim(coalesce(p_note, '')), '');
  v_data jsonb;
  v_saved jsonb;
  v_id text;
  v_problem text;
begin
  select * into p from public.class_proposals x where x.id = p_proposal_id for update;
  if p.id is null or auth.uid() is null or not public.is_center_member(p.center_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if p.status <> 'pending' then return jsonb_build_object('reason', 'not_pending'); end if;
  if char_length(coalesce(v_note, '')) > 500 or (not p_approve and char_length(coalesce(v_note, '')) < 3) then
    return jsonb_build_object('reason', 'reason_required');
  end if;
  if p_approve then
    v_data := p.data || jsonb_build_object('branch_id', p.branch_id);
    if p.offering_id is not null then
      perform 1 from public.offerings o
        where o.id = p.offering_id and o.teacher_id = p.teacher_id for update;
      if not found or public.offering_center(p.offering_id) is distinct from p.center_id then
        return jsonb_build_object('reason', 'not_found');
      end if;
      -- The locks request_booking takes: nothing is booked while we decide.
      perform 1 from public.booking_periods x where x.offering_id = p.offering_id for update;
      if p.base is distinct from public.class_snapshot(p.offering_id) then
        return jsonb_build_object('reason', 'class_changed_since');
      end if;
      -- What the proposal does not mention stays as it is.
      v_data := p.base || v_data;
      v_problem := public.class_change_problem(p.offering_id, v_data);
      if v_problem is not null then return jsonb_build_object('reason', v_problem); end if;
    end if;
    begin
      v_saved := public.center_save_class(
        p.center_id, p.offering_id, p.teacher_id, p.branch_id, v_data ->> 'subject_id',
        nullif(btrim(coalesce(v_data ->> 'group_label', '')), ''),
        (v_data ->> 'price_piasters')::integer, v_data ->> 'price_unit',
        array(select jsonb_array_elements_text(v_data -> 'grade_ids')),
        v_data ->> 'system_id', v_data ->> 'track_scope',
        array(select jsonb_array_elements_text(coalesce(v_data -> 'track_ids', '[]'::jsonb))),
        v_data ->> 'academic_year_id',
        coalesce((select o.center_handles_inquiries from public.offerings o where o.id = p.offering_id), false));
      if v_saved ->> 'outcome' is null then return v_saved; end if;
      v_id := v_saved ->> 'offering_id';
      v_problem := public.write_center_class_details(v_id, v_data);
      if v_problem is not null then raise exception using message = v_problem, errcode = 'P0001'; end if;
      if jsonb_array_length(coalesce(v_data -> 'slots', '[]'::jsonb)) > 0
         and public.normalized_slots(v_data -> 'slots')
             is distinct from public.normalized_slots(public.class_snapshot(v_id) -> 'slots') then
        v_problem := public.apply_class_times(v_id, v_data -> 'slots');
        if v_problem is not null then raise exception using message = v_problem, errcode = 'P0001'; end if;
      end if;
    exception when raise_exception then
      return jsonb_build_object('reason', sqlerrm);
    end;
  end if;
  update public.class_proposals x set status = case when p_approve then 'approved' else 'rejected' end,
         note = v_note, decided_by = auth.uid(), decided_at = now(),
         offering_id = coalesce(v_id, x.offering_id)
   where x.id = p.id;
  perform public.audit(p.center_id, case when p_approve then 'approve' else 'reject' end, 'class_proposal',
                       p.id::text, jsonb_build_object('offering_id', coalesce(v_id, p.offering_id)));
  return jsonb_build_object('outcome', case when p_approve then 'approved' else 'rejected' end,
                            'offering_id', coalesce(v_id, p.offering_id));
end;
$$;

-- ---------------------------------------------------------------------------
-- Independent classes: edits keep commitments
-- ---------------------------------------------------------------------------
alter function public.teacher_save_class(text, text, jsonb) rename to teacher_save_class_unchecked;
revoke all on function public.teacher_save_class_unchecked(text, text, jsonb) from public, anon, authenticated;

create function public.teacher_save_class(p_teacher_id text, p_offering_id text, p_data jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_problem text;
begin
  -- Anyone else falls through to the checks of the save itself.
  if p_offering_id is not null and auth.uid() is not null and public.is_teacher_account(p_teacher_id)
     and public.owns_independent_class(p_offering_id) = p_teacher_id then
    perform 1 from public.offerings o where o.id = p_offering_id for update;
    perform 1 from public.booking_periods x where x.offering_id = p_offering_id for update;
    v_problem := public.class_change_problem(p_offering_id, p_data);
    if v_problem is not null then return jsonb_build_object('reason', v_problem); end if;
  end if;
  return public.teacher_save_class_unchecked(p_teacher_id, p_offering_id, p_data);
end;
$$;

-- The periods of one independent class, with what may still be changed.
create function public.teacher_class_periods(p_offering_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if public.owns_independent_class(p_offering_id) is null then
    return jsonb_build_object('reason', 'not_found');
  end if;
  return jsonb_build_object('outcome', 'periods',
    'capacity', (select d.capacity from public.class_details d where d.offering_id = p_offering_id),
    'periods', coalesce((
      select jsonb_agg(jsonb_build_object('id', p.id, 'label', p.label, 'starts_on', p.starts_on,
               'ends_on', p.ends_on, 'opens_on', p.opens_on, 'price_piasters', p.price_piasters,
               'quota', p.quota, 'bookings_open', p.bookings_open,
               'used', public.period_seats_used(p.id),
               'price_locked', public.period_price_committed(p.id),
               'dates_locked', public.period_dates_committed(p.id)) order by p.starts_on, p.id)
        from public.booking_periods p where p.offering_id = p_offering_id), '[]'::jsonb));
end;
$$;

-- Someone holds a seat, or money was recorded: the price they agreed to stays.
create function public.period_price_committed(p_period_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.bookings b
                  where b.period_id = p_period_id
                    and (public.booking_holds_seat(b, public.app_now())
                         or b.payment_status in ('partial', 'received')))
$$;
revoke all on function public.period_price_committed(text) from public, anon, authenticated;

-- Anyone ever booked it, or a lecture was moved or attended: its dates are history.
create function public.period_dates_committed(p_period_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.bookings b where b.period_id = p_period_id)
      or exists (select 1 from public.session_changes c where c.period_id = p_period_id)
      or exists (select 1 from public.attendance_records a where a.period_id = p_period_id)
$$;
revoke all on function public.period_dates_committed(text) from public, anon, authenticated;

create or replace function public.teacher_save_period(
  p_offering_id text, p_period_id text, p_label text, p_starts_on date, p_ends_on date, p_opens_on date,
  p_price_piasters integer, p_quota integer, p_bookings_open boolean default true)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_teacher text := public.owns_independent_class(p_offering_id);
  today date := public.cairo_today(public.app_now());
  d public.class_details%rowtype;
  e public.booking_periods%rowtype;
  v_demo boolean;
  v_label text := btrim(coalesce(p_label, ''));
  v_id text := p_period_id;
  v_sessions integer;
  v_used integer;
  v_moved boolean := false;
begin
  if v_teacher is null then return jsonb_build_object('reason', 'not_found'); end if;
  select * into d from public.class_details x where x.offering_id = p_offering_id;
  if v_id is not null then
    -- The lock request_booking takes.
    select * into e from public.booking_periods p where p.id = v_id and p.offering_id = p_offering_id for update;
    if e.id is null then return jsonb_build_object('reason', 'not_found'); end if;
    v_moved := e.starts_on is distinct from p_starts_on or e.ends_on is distinct from p_ends_on;
  end if;
  if char_length(v_label) not between 1 and 80 or p_starts_on is null or p_ends_on is null or p_opens_on is null
     or p_ends_on < p_starts_on or p_opens_on > p_starts_on or p_ends_on > p_starts_on + 366 or p_ends_on < today then
    return jsonb_build_object('reason', 'invalid_dates');
  end if;
  if p_price_piasters is null or p_price_piasters not between 0 and 100000000 then
    return jsonb_build_object('reason', 'invalid_price');
  end if;
  -- Never more seats than the class holds.
  if p_quota is null or p_quota < 0 or p_quota > coalesce(d.capacity, 0) then
    return jsonb_build_object('reason', 'invalid_quota');
  end if;
  if v_id is not null then
    v_used := public.period_seats_used(v_id);
    if p_quota < v_used then return jsonb_build_object('reason', 'quota_below_used', 'used', v_used); end if;
    if e.price_piasters is distinct from p_price_piasters and public.period_price_committed(v_id) then
      return jsonb_build_object('reason', 'price_committed');
    end if;
    if v_moved and public.period_dates_committed(v_id) then
      return jsonb_build_object('reason', 'dates_committed');
    end if;
  end if;
  select o.is_demo into v_demo from public.offerings o where o.id = p_offering_id;
  begin
    if v_id is null then
      insert into public.booking_periods (offering_id, kind, label, starts_on, ends_on, opens_on, price_piasters,
                                          quota, quota_confirmed_on, bookings_open, is_demo)
      values (p_offering_id, 'course', v_label, p_starts_on, p_ends_on, p_opens_on, p_price_piasters,
              p_quota, today, coalesce(p_bookings_open, true), v_demo)
      returning booking_periods.id into v_id;
    else
      update public.booking_periods p set label = v_label, starts_on = p_starts_on, ends_on = p_ends_on,
             opens_on = p_opens_on, price_piasters = p_price_piasters, quota = p_quota,
             quota_confirmed_on = today, bookings_open = coalesce(p_bookings_open, true)
       where p.id = v_id;
    end if;
    if p_period_id is null or v_moved then
      delete from public.period_sessions s where s.period_id = v_id;
      insert into public.period_sessions (period_id, session_date, start_time, end_time)
      select v_id, x::date, s.start_time, s.end_time
        from public.schedule_slots s
        join generate_series(p_starts_on, p_ends_on, interval '1 day') x
          on lower(to_char(x, 'FMDay')) = s.day
       where s.offering_id = p_offering_id
      on conflict do nothing;
      get diagnostics v_sessions = row_count;
      if v_sessions = 0 then raise exception using message = 'no_sessions', errcode = 'P0001'; end if;
    end if;
  exception when raise_exception then
    return jsonb_build_object('reason', sqlerrm);
  end;
  perform public.audit(null, case when p_period_id is null then 'create' else 'update' end, 'period', v_id,
                       jsonb_build_object('quota', p_quota, 'price', p_price_piasters, 'moved', v_moved));
  return jsonb_build_object('outcome', 'saved', 'period_id', v_id);
end;
$$;

-- ---------------------------------------------------------------------------
-- What a student may know about booking a listed class
-- ---------------------------------------------------------------------------
-- 'open' | 'full' | 'paused' | 'closed' for each listed class of one listed
-- teacher. No reasons, counts, agreements or names.
create function public.class_booking_states(p_teacher_id text)
returns table (offering_id text, state text)
language sql
stable
security definer
set search_path = ''
as $$
  select o.id,
    case
      when not coalesce(s.bookings_enabled, false) then 'closed'
      when public.class_booking_block_reasons(o.id) = array['class_paused'] then 'paused'
      when exists (select 1 from public.booking_periods p,
                          lateral public.period_availability(p.id) a
                    where p.offering_id = o.id and a.code = 'available') then 'open'
      when exists (select 1 from public.booking_periods p,
                          lateral public.period_availability(p.id) a
                    where p.offering_id = o.id and a.code = 'no_seats') then 'full'
      else 'closed'
    end
    from public.offerings o
    join public.teachers t on t.id = o.teacher_id and t.status = 'published'
    left join public.group_booking_settings s on s.offering_id = o.id
   where o.teacher_id = p_teacher_id and o.status = 'published'
     and (o.branch_id is null or exists (
           select 1 from public.branches b join public.centers c on c.id = b.center_id
            where b.id = o.branch_id and b.status = 'published' and c.status = 'published'))
     and not (public.catalog_real_only() and (o.is_demo or t.is_demo))
$$;

-- ---------------------------------------------------------------------------
-- Who may call what
-- ---------------------------------------------------------------------------
do $$
declare f text;
begin
  foreach f in array array[
    'teacher_save_class(text, text, jsonb)', 'teacher_class_for_change(text)', 'teacher_class_periods(text)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end;
$$;
revoke all on function public.class_booking_states(text) from public;
grant execute on function public.class_booking_states(text) to anon, authenticated;

-- Applications ask for a listed group's seats (group_availability) or a class's
-- booking state. Answering for any period ID, listed or not and at any chosen
-- time, is an internal step and no longer callable by clients.
revoke all on function public.period_availability(text, timestamptz) from public, anon, authenticated;

-- Who reviewed or authorized, kept after that account is deleted (owner,
-- 8 Dec 2026). The columns on the records themselves are cleared on deletion.
-- Only the account ID is kept: no name, email or role, and it grants nothing.
-- Private: no client can read or write it. Retention is still to be decided.
create table public.review_authorship (
  id bigint generated always as identity primary key,
  action text not null check (action in ('teacher_archived', 'link_reviewed', 'class_reviewed',
                                         'proposal_decided', 'registration_authorized')),
  subject_id text not null,
  actor uuid not null,
  at timestamptz not null default now()
);
alter table public.review_authorship enable row level security;
revoke all on public.review_authorship from public, anon, authenticated;

-- Arguments: action, actor column, time column, subject ID column.
create function public.remember_review_author() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  now_row jsonb := to_jsonb(new);
  old_row jsonb := case when tg_op = 'UPDATE' then to_jsonb(old) else '{}'::jsonb end;
begin
  if now_row ->> tg_argv[1] is not null
     and (now_row ->> tg_argv[1] is distinct from old_row ->> tg_argv[1]
          or now_row ->> tg_argv[2] is distinct from old_row ->> tg_argv[2]) then
    insert into public.review_authorship (action, subject_id, actor)
    values (tg_argv[0], now_row ->> tg_argv[3], (now_row ->> tg_argv[1])::uuid);
  end if;
  return null;
end;
$$;
revoke all on function public.remember_review_author() from public, anon, authenticated;

create trigger teachers_archive_author after insert or update on public.teachers
  for each row execute function public.remember_review_author('teacher_archived', 'archived_by', 'archived_at', 'id');
create trigger teacher_links_review_author after insert or update on public.teacher_links
  for each row execute function public.remember_review_author('link_reviewed', 'reviewed_by', 'reviewed_at', 'id');
create trigger class_details_review_author after insert or update on public.class_details
  for each row execute function public.remember_review_author('class_reviewed', 'reviewed_by', 'reviewed_at', 'offering_id');
create trigger class_proposals_decision_author after insert or update on public.class_proposals
  for each row execute function public.remember_review_author('proposal_decided', 'decided_by', 'decided_at', 'id');
create trigger center_registration_author after insert or update on public.center_registration_authorizations
  for each row execute function public.remember_review_author('registration_authorized', 'updated_by', 'updated_at', 'center_id');

-- An existing class has no title or capacity: proposing a change must not
-- require inventing them.
create or replace function public.teacher_propose_class(p_teacher_id text, p_branch_id text, p_offering_id text, p_data jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_center text;
  v_problem text;
  v_id uuid;
begin
  if auth.uid() is null or not public.is_teacher_account(p_teacher_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  select b.center_id into v_center from public.branches b where b.id = p_branch_id;
  -- An unrelated center answers exactly like a branch that does not exist.
  if v_center is null or not exists (select 1 from public.teacher_center_affiliations a
        where a.teacher_id = p_teacher_id and a.center_id = v_center and a.status = 'active') then
    return jsonb_build_object('reason', 'not_affiliated');
  end if;
  if p_offering_id is not null and not exists (select 1 from public.offerings o
        where o.id = p_offering_id and o.teacher_id = p_teacher_id and public.offering_center(o.id) = v_center) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if jsonb_typeof(p_data) is distinct from 'object' or length(p_data::text) > 8000
     or (char_length(btrim(coalesce(p_data ->> 'title', ''))) not between 3 and 120
         -- A change to a class that never had a title does not have to invent one.
         and not (p_offering_id is not null and btrim(coalesce(p_data ->> 'title', '')) = ''
                  and (public.class_snapshot(p_offering_id) ->> 'title') is null)) then
    return jsonb_build_object('reason', 'invalid_form');
  end if;
  begin
    v_problem := public.class_classification_problem(
      p_data ->> 'system_id', array(select jsonb_array_elements_text(p_data -> 'grade_ids')),
      p_data ->> 'track_scope', array(select jsonb_array_elements_text(coalesce(p_data -> 'track_ids', '[]'::jsonb))),
      p_data ->> 'subject_id', p_data ->> 'academic_year_id');
  exception when others then
    return jsonb_build_object('reason', 'invalid_form');
  end;
  if v_problem is not null then return jsonb_build_object('reason', v_problem); end if;
  if (select count(*) from public.class_proposals x
       where x.teacher_id = p_teacher_id and x.status = 'pending') >= 20 then
    return jsonb_build_object('reason', 'too_many_pending');
  end if;
  insert into public.class_proposals (teacher_id, center_id, branch_id, offering_id, data, proposed_by)
  values (p_teacher_id, v_center, p_branch_id, p_offering_id, p_data, auth.uid())
  returning id into v_id;
  perform public.audit(v_center, 'propose', 'class_proposal', v_id::text, jsonb_build_object('teacher_id', p_teacher_id));
  return jsonb_build_object('outcome', 'proposed', 'proposal_id', v_id);
end;
$$;

-- The teacher's own lists: how a class is really delivered (an in-person private
-- group has no branch and is not "online"), whether it is independent, and whether
-- students can book it now.
create function public.with_teacher_class_facts(p_rows jsonb)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(
           r.x || jsonb_build_object(
             'mode', case coalesce(d.delivery_mode, case when o.branch_id is null then 'online' else 'in_person' end)
                       when 'online' then 'online' when 'hybrid' then 'hybrid' else 'in_person' end,
             'independent', coalesce(d.hosting <> 'center', false),
             'booking_state', case
                when not coalesce(s.bookings_enabled, false) then 'closed'
                when public.class_booking_block_reasons(o.id) = array['class_paused'] then 'paused'
                when cardinality(public.class_booking_block_reasons(o.id)) = 0 then 'open'
                else 'closed' end)
           order by r.n), '[]'::jsonb)
    from jsonb_array_elements(p_rows) with ordinality r(x, n)
    left join public.offerings o on o.id = r.x ->> 'offering_id'
    left join public.class_details d on d.offering_id = o.id
    left join public.group_booking_settings s on s.offering_id = o.id
$$;
revoke all on function public.with_teacher_class_facts(jsonb) from public, anon, authenticated;

alter function public.teacher_classes(text) rename to teacher_classes_base;
revoke all on function public.teacher_classes_base(text) from public, anon, authenticated;
create function public.teacher_classes(p_teacher_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v jsonb := public.teacher_classes_base(p_teacher_id);
begin
  if v ->> 'outcome' is distinct from 'classes' then return v; end if;
  return jsonb_set(v, '{classes}', public.with_teacher_class_facts(v -> 'classes'));
end;
$$;

alter function public.teacher_schedule(text, date, date) rename to teacher_schedule_base;
revoke all on function public.teacher_schedule_base(text, date, date) from public, anon, authenticated;
create function public.teacher_schedule(p_teacher_id text, p_from date, p_to date)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v jsonb := public.teacher_schedule_base(p_teacher_id, p_from, p_to);
begin
  if v ->> 'outcome' is distinct from 'schedule' then return v; end if;
  return jsonb_set(v, '{lectures}', public.with_teacher_class_facts(v -> 'lectures'));
end;
$$;
revoke all on function public.teacher_classes(text), public.teacher_schedule(text, date, date) from public, anon;
grant execute on function public.teacher_classes(text), public.teacher_schedule(text, date, date) to authenticated;

commit;
