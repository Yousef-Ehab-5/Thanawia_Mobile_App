-- Thanawia: explicit, server-validated staff confirmation; lecture-scoped
-- scanning; audited corrections; read-only attendance for teachers
-- (2 Dec 2026, after the owner's review of the QR work).
--
-- 1. Confirmation. center_scan_ticket and center_verify_ticket_code take
--    p_confirm. Without it the call is a PREVIEW: every check runs and the
--    answer is {"outcome":"ready", "confirm": <token>, ...} with the student,
--    class, the status it would record and the cash balance, and NOTHING is
--    written. Recording needs the token from a preview: it is signed with the
--    server secret, bound to the staff member who previewed, the method, the
--    booking and the lecture, and valid for 120 seconds. There is no way to
--    record attendance by scanning in one call, to use another person's
--    confirmation, or to confirm a different ticket. (A script can still make
--    the two calls in a row: the server cannot make a person look at a screen.)
--    Refusals and bad confirmations are logged.
-- 2. Wrong lecture / branch. center_scan_ticket takes the lecture the scanner
--    is open on (p_period_id, p_date, p_start). A ticket of another lecture of
--    the same center (another branch, group or time) is refused as
--    'wrong_lecture', logged, and not recorded. A ticket of another center is
--    still 'wrong_center'. Without the three arguments the scan is
--    center-wide, as before.
-- 3. Audit. attendance_apply now writes an audit_log row for every manual
--    record and every correction (any change of an existing record, including
--    a ticket scanned after the student was marked absent), whoever makes it.
--    center_set_attendance no longer writes its own row (it would be a
--    duplicate).
-- 4. Teachers are read-only. teacher_set_attendance (migration 31) is no
--    longer executable by clients: teachers see attendance but cannot record
--    or change it, until editing is explicitly approved (re-enabling is one
--    grant in a later migration). The function and its history roles are kept.
--
-- The old scan and code signatures are dropped: with the new defaults two
-- overloads would make a two-argument API call ambiguous.

begin;

drop function public.center_scan_ticket(text, text);
drop function public.center_verify_ticket_code(text, text, date, time, text);
drop function public.ticket_check_in(text, uuid, date, time, text, uuid, text);

create or replace function public.attendance_apply(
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
  v_center text;
begin
  select * into b from public.bookings x where x.id = p_booking;
  select p.is_demo, public.offering_center(p.offering_id) into v_demo, v_center
    from public.booking_periods p where p.id = b.period_id;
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
    if p_method = 'manual' then
      insert into public.audit_log (actor, center_id, action, entity, entity_id, details, reason)
      values (auth.uid(), v_center, 'attendance_' || p_status, 'booking', p_booking::text,
              jsonb_build_object('date', p_date, 'start', to_char(p_start, 'HH24:MI'), 'method', p_method, 'role', p_role),
              left(nullif(btrim(coalesce(p_reason, '')), ''), 500));
    end if;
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
  insert into public.audit_log (actor, center_id, action, entity, entity_id, details, reason)
  values (auth.uid(), v_center, 'attendance_' || p_status, 'booking', p_booking::text,
          jsonb_build_object('date', p_date, 'start', to_char(p_start, 'HH24:MI'), 'from', existing.status,
                             'method', p_method, 'role', p_role),
          left(nullif(btrim(coalesce(p_reason, '')), ''), 500));
  return jsonb_build_object('changed', true, 'created', false, 'from', existing.status, 'status', p_status,
                            'method', p_method, 'at', public.app_now());
end;
$$;

-- The confirmation a staff member must hold to record a check-in: made by the
-- preview, bound to the person who previewed, the method, the booking and the
-- lecture, valid for 120 seconds, signed with the same server secret. A caller
-- cannot make one, cannot use someone else's, and cannot record without one.
create function public.ticket_confirm_token(p_actor uuid, p_method text, p_booking uuid, p_date date, p_start time)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select (floor(extract(epoch from public.app_now())) + 120)::bigint::text || '.'
         || translate(encode(substring(public.ticket_mac('CF1:' || p_actor::text || ':' || p_method, p_booking, p_date, p_start,
                                                        (floor(extract(epoch from public.app_now())) + 120)::bigint) from 1 for 16),
                             'base64'), '+/=', '-_')
$$;
revoke all on function public.ticket_confirm_token(uuid, text, uuid, date, time) from public, anon, authenticated;

-- 'ok', 'expired' or 'invalid'.
create function public.ticket_confirm_check(p_confirm text, p_actor uuid, p_method text, p_booking uuid, p_date date, p_start time)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_exp bigint;
  v_now bigint := floor(extract(epoch from public.app_now()))::bigint;
begin
  if p_confirm is null or p_confirm !~ '^[0-9]{9,12}[.][A-Za-z0-9_-]{22}$' then return 'invalid'; end if;
  v_exp := split_part(p_confirm, '.', 1)::bigint;
  if translate(encode(substring(public.ticket_mac('CF1:' || p_actor::text || ':' || p_method, p_booking, p_date, p_start, v_exp)
                                from 1 for 16), 'base64'), '+/=', '-_') is distinct from split_part(p_confirm, '.', 2) then
    return 'invalid';
  end if;
  if v_exp < v_now or v_exp > v_now + 125 then return 'expired'; end if;
  return 'ok';
end;
$$;
revoke all on function public.ticket_confirm_check(text, uuid, text, uuid, date, time) from public, anon, authenticated;

create function public.ticket_check_in(p_center text, p_booking uuid, p_date date, p_start time,
                                       p_method text, p_actor uuid, p_role text, p_confirm text default null)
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
  v_confirm text;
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
  if p_confirm is null then
    -- A preview. Nothing is written: the staff member sees who this is and
    -- confirms with the token returned here (which only this person can use,
    -- for this ticket, for two minutes).
    return jsonb_build_object('outcome', 'ready', 'status', v_status, 'was_marked', existing.status,
                              'confirm', public.ticket_confirm_token(p_actor, p_method, p_booking, p_date, p_start),
                              'detail', public.ticket_detail(p_booking, p_date, p_start));
  end if;
  v_confirm := public.ticket_confirm_check(p_confirm, p_actor, p_method, p_booking, p_date, p_start);
  if v_confirm <> 'ok' then
    perform public.ticket_log(p_center, p_actor, v_log_method, 'confirmation_' || v_confirm, p_booking, v_period, p_date, p_start);
    return jsonb_build_object('outcome', 'refused', 'reason', 'confirmation_' || v_confirm);
  end if;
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
revoke all on function public.ticket_check_in(text, uuid, date, time, text, uuid, text, text) from public, anon, authenticated;

create function public.center_scan_ticket(p_center_id text, p_token text, p_confirm text default null,
                                          p_period_id text default null, p_date date default null,
                                          p_start time default null)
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
  v_period text;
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
  -- The scanner of one lecture accepts that lecture's tickets only (a ticket
  -- of another lecture or branch of this center is refused and nothing is
  -- recorded; a ticket of another center falls through to wrong_center).
  if p_period_id is not null then
    select b.period_id into v_period from public.bookings b where b.id = v_booking;
    if (v_period is distinct from p_period_id or v_date is distinct from p_date or v_start is distinct from p_start)
       and v_period is not null
       and public.offering_center((select p.offering_id from public.booking_periods p where p.id = v_period))
             is not distinct from p_center_id then
      perform public.ticket_log(p_center_id, me, 'qr', 'wrong_lecture', v_booking, v_period, v_date, v_start);
      return jsonb_build_object('outcome', 'refused', 'reason', 'wrong_lecture',
                                'detail', public.ticket_detail(v_booking, v_date, v_start));
    end if;
  end if;
  return public.ticket_check_in(p_center_id, v_booking, v_date, v_start, 'qr', me, v_role, p_confirm);
end;
$$;

create function public.center_verify_ticket_code(p_center_id text, p_period_id text, p_date date, p_start time, p_code text,
                                                 p_confirm text default null)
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
        return public.ticket_check_in(p_center_id, v_booking, p_date, p_start, 'code', me, v_role, p_confirm);
      end if;
    end loop;
  end loop;
  perform public.ticket_log(p_center_id, me, 'code', 'code_wrong', null, p_period_id, p_date, p_start);
  return jsonb_build_object('outcome', 'refused', 'reason', 'code_wrong');
end;
$$;

create or replace function public.center_set_attendance(p_center_id text, p_booking_id uuid, p_date date, p_start time,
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
  return jsonb_build_object('outcome', case when (r ->> 'changed')::boolean then 'saved' else 'unchanged' end,
                            'attendance', r);
end;
$$;

revoke all on function public.center_scan_ticket(text, text, text, text, date, time) from public, anon;
revoke all on function public.center_verify_ticket_code(text, text, date, time, text, text) from public, anon;
grant execute on function public.center_scan_ticket(text, text, text, text, date, time) to authenticated;
grant execute on function public.center_verify_ticket_code(text, text, date, time, text, text) to authenticated;

revoke execute on function public.teacher_set_attendance(text, uuid, date, time, text, text) from authenticated;

commit;
