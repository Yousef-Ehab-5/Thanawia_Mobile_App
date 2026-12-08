-- Tests for 20261129000023_student_live_updates.sql (Phase 7D): each student
-- gets a signal for changes to their own records and booked periods only, the
-- signal carries no data beyond a kind and an id, and nobody writes it.
-- Everything is rolled back; ids start with "sl-". Look for the notice
-- "student live update tests passed".

begin;

create schema sl_test;
grant usage on schema sl_test to anon, authenticated;
create function sl_test.call(stmt text) returns jsonb language plpgsql as $$
declare j jsonb; begin execute stmt into j; return j; end; $$;
create function sl_test.state_of(stmt text) returns text language plpgsql as $$
begin execute stmt; return '00000'; exception when others then return sqlstate; end; $$;
create function sl_test.as_user(who text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('sl.' || who), 'role', 'authenticated')::text, true);
end; $$;
-- A student's signals as "kind:ref" in order (test helper, past RLS).
create function sl_test.signals(who text) returns text language sql stable security definer as $$
  select coalesce(string_agg(e.kind || ':' || e.ref_id, ' ' order by e.id), '')
    from public.student_events e where e.student_id = current_setting('sl.' || who)::uuid
$$;
grant execute on all functions in schema sl_test to anon, authenticated;

do $$
declare
  names text[] := array['s1', 's2', 'owner'];
  ids uuid[] := array[gen_random_uuid(), gen_random_uuid(), gen_random_uuid()];
  born text := (current_date - interval '16 years')::date::text;
  i integer;
begin
  for i in 1..3 loop
    insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
    values (ids[i], '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            'sl-' || names[i] || '@example.test', now(),
            jsonb_build_object('first_name', 'Sl', 'second_name', 'Test', 'last_name', initcap(names[i]),
              'date_of_birth', born, 'area_id', 'shoubra', 'system_id', 'thanaweya-amma',
              'grade_id', 'secondary-3', 'track_id', 'ta-science'));
    perform set_config('sl.' || names[i], ids[i]::text, true);
  end loop;
  insert into public.centers (id, name, status) values ('sl-c', 'SL Center', 'published');
  insert into public.branches (id, center_id, name, area_id, status, verified_on) values
    ('sl-c-1', 'sl-c', 'A', 'shoubra', 'published', current_date);
  insert into public.teachers (id, name, main_subject_id, status)
  values ('sl-t', 'SL Teacher', 'physics', 'published');
  insert into public.teacher_center_affiliations (teacher_id, center_id, status) values ('sl-t', 'sl-c', 'active');
  insert into public.offerings (id, teacher_id, branch_id, subject_id, status, verified_on)
  values ('sl-g', 'sl-t', 'sl-c-1', 'physics', 'published', current_date);
  insert into public.offering_grades values ('sl-g', 'secondary-3');
  insert into public.role_grants (account_id, role, center_id) values (ids[3], 'center_owner', 'sl-c');
  -- Real test centers take bookings only when the center is verified, has an
  -- agreement in effect and the platform gate is open (migration 29). This
  -- rolled-back test opens them for its own real centers only.
  update public.platform_flags set real_bookings_enabled = true;
  update public.centers set verification_status = 'verified' where id like 'sl-%' and not is_demo;
  insert into public.center_agreements (center_id, reference, signed_on, effective_from, recorded_by)
  select c.id, 'TEST-' || c.id, current_date - 30, current_date - 30, gen_random_uuid()
    from public.centers c where c.id like 'sl-%' and not c.is_demo;
  insert into public.group_booking_settings (offering_id, bookings_enabled, requires_registration, agreement_reference)
  values ('sl-g', true, false, 'AGR-SL');
  -- Migration 47: a real class also needs a verified teacher and its own opening.
  update public.teachers set verification_status = 'verified'
   where not is_demo and id in (select o.teacher_id from public.offerings o where o.id like 'sl-%');
  insert into public.class_booking_authorizations (offering_id, state, reason, updated_by)
  select o.id, 'open', 'test fixture', gen_random_uuid() from public.offerings o
   where o.id like 'sl-%' and not o.is_demo;
  insert into public.booking_periods (id, offering_id, kind, label, starts_on, ends_on, opens_on,
                                      price_piasters, quota, quota_confirmed_on, bookings_open) values
    ('sl-p', 'sl-g', 'month', 'One', current_date + 10, current_date + 40, current_date - 1, 80000, 5, current_date, true),
    ('sl-q', 'sl-g', 'month', 'Two', current_date + 60, current_date + 90, current_date - 1, 80000, 5, current_date, true);
  insert into public.period_sessions (period_id, session_date, start_time, end_time) values
    ('sl-p', current_date + 10, '18:00', '19:30'), ('sl-q', current_date + 60, '18:00', '19:30');
end;
$$;

do $$
declare
  j jsonb;
  b uuid;
begin
  -- s1 books period p; the center confirms it.
  set local role authenticated;
  perform sl_test.as_user('s1');
  j := sl_test.call($q$select public.request_booking('sl-p', 'sl-key-0001')$q$);
  b := (j ->> 'booking_id')::uuid;
  if b is null then raise exception 'request: %', j; end if;
  -- A retry with the same key: no second signal.
  perform sl_test.call($q$select public.request_booking('sl-p', 'sl-key-0001')$q$);
  perform sl_test.as_user('owner');
  j := sl_test.call(format('select public.decide_booking(%L, true)', b));
  if j ->> 'status' <> 'confirmed' then raise exception 'confirm: %', j; end if;
  reset role;
  if sl_test.signals('s1') <> format('booking_changed:%s booking_changed:%s', b, b) then
    raise exception 's1 signals after booking: %', sl_test.signals('s1');
  end if;

  -- A lecture moved in p, seats of p changed, a change in q (nobody booked).
  insert into public.session_changes (period_id, old_date, old_start, new_date, new_start, new_end, reason)
  values ('sl-p', current_date + 10, '18:00', current_date + 11, '18:00', '19:30', 'Room change');
  update public.booking_periods set quota = 6 where id = 'sl-p';
  update public.booking_periods set label = 'One (renamed)' where id = 'sl-p';
  update public.booking_periods set quota = 7 where id = 'sl-q';
  insert into public.session_changes (period_id, old_date, old_start, new_date, reason)
  values ('sl-q', current_date + 60, '18:00', null, 'Holiday');
  if sl_test.signals('s1') <> format('booking_changed:%s booking_changed:%s lecture_changed:sl-p period_changed:sl-p', b, b) then
    raise exception 's1 signals after period changes: %', sl_test.signals('s1');
  end if;
  if sl_test.signals('s2') <> '' then
    raise exception 's2 got signals of another student: %', sl_test.signals('s2');
  end if;

  -- RLS: each student reads only their own signals; nobody writes.
  set local role authenticated;
  perform sl_test.as_user('s2');
  if (select count(*) from public.student_events) <> 0 then
    raise exception 's2 read s1 signals';
  end if;
  if sl_test.state_of(format($q$insert into public.student_events (student_id, kind, ref_id)
       values (%L, 'booking_changed', 'x')$q$, current_setting('sl.s1'))) <> '42501' then
    raise exception 'a client wrote a signal';
  end if;
  perform sl_test.as_user('s1');
  if (select count(*) from public.student_events) <> 4 then
    raise exception 's1 cannot read own signals';
  end if;
  if sl_test.state_of('delete from public.student_events') <> '42501'
     or sl_test.state_of('select public.prune_student_events()') <> '42501' then
    raise exception 'a client deleted signals';
  end if;
  -- The signal row has no column for names, reasons or anything else.
  if exists (select 1 from information_schema.columns
              where table_schema = 'public' and table_name = 'student_events'
                and column_name not in ('id', 'student_id', 'kind', 'ref_id', 'at')) then
    raise exception 'the signal carries more than a kind and an id';
  end if;
  reset role;

  -- Pruning keeps recent signals.
  if public.prune_student_events() <> 0 then raise exception 'recent signals pruned'; end if;
  raise notice 'student live update tests passed';
end;
$$;

rollback;
