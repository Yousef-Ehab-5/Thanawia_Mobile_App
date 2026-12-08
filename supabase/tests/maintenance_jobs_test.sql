-- Tests for 20261129000027_maintenance_jobs.sql: hold expiry and signal
-- cleanup run through run_maintenance are correct, idempotent, recorded,
-- roll back their own changes on failure, skip rows a decision holds, and are
-- visible to administrators only. Overlapping runs (two connections) are
-- tested in supabase/local-postgres/concurrency_test.py. Rolled back; ids
-- start with "mj-". Look for the notice "maintenance job tests passed".

begin;

create schema mj_test;
grant usage on schema mj_test to anon, authenticated, service_role;
create function mj_test.state_of(stmt text) returns text language plpgsql as $$
begin execute stmt; return '00000'; exception when others then return sqlstate; end; $$;
create function mj_test.as_user(who text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('mj.' || who), 'role', 'authenticated', 'aal', 'aal2')::text, true);
end; $$;
grant execute on all functions in schema mj_test to anon, authenticated, service_role;

do $$
declare
  names text[] := array['s1', 's2', 'owner', 'admin'];
  ids uuid[] := array[gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid()];
  born text := (current_date - interval '16 years')::date::text;
  i integer;
begin
  for i in 1..4 loop
    insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
    values (ids[i], '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            'mj-' || names[i] || '@example.test', now(),
            jsonb_build_object('first_name', 'Mj', 'second_name', 'Test', 'last_name', initcap(names[i]),
              'date_of_birth', born, 'area_id', 'shoubra', 'system_id', 'thanaweya-amma',
              'grade_id', 'secondary-3', 'track_id', 'ta-science'));
    perform set_config('mj.' || names[i], ids[i]::text, true);
  end loop;
  insert into public.centers (id, name, status) values ('mj-c', 'MJ Center', 'published');
  insert into public.branches (id, center_id, name, area_id, status, verified_on) values
    ('mj-c-1', 'mj-c', 'A', 'shoubra', 'published', current_date);
  insert into public.teachers (id, name, main_subject_id, status)
  values ('mj-t', 'MJ Teacher', 'physics', 'published');
  insert into public.teacher_center_affiliations (teacher_id, center_id, status) values ('mj-t', 'mj-c', 'active');
  insert into public.offerings (id, teacher_id, branch_id, subject_id, status, verified_on)
  values ('mj-g', 'mj-t', 'mj-c-1', 'physics', 'published', current_date);
  insert into public.offering_grades values ('mj-g', 'secondary-3');
  insert into public.role_grants (account_id, role, center_id) values (ids[3], 'center_owner', 'mj-c');
  insert into public.role_grants (account_id, role, admin_level) values (ids[4], 'thanawia_admin', 'staff');
  -- Real test centers take bookings only when the center is verified, has an
  -- agreement in effect and the platform gate is open (migration 29). This
  -- rolled-back test opens them for its own real centers only.
  update public.platform_flags set real_bookings_enabled = true;
  update public.centers set verification_status = 'verified' where id like 'mj-%' and not is_demo;
  insert into public.center_agreements (center_id, reference, signed_on, effective_from, recorded_by)
  select c.id, 'TEST-' || c.id, current_date - 30, current_date - 30, gen_random_uuid()
    from public.centers c where c.id like 'mj-%' and not c.is_demo;
  insert into public.group_booking_settings (offering_id, bookings_enabled, requires_registration, agreement_reference)
  values ('mj-g', true, false, 'AGR-MJ');
  -- Migration 47: a real class also needs a verified teacher and its own opening.
  update public.teachers set verification_status = 'verified'
   where not is_demo and id in (select o.teacher_id from public.offerings o where o.id like 'mj-%');
  insert into public.class_booking_authorizations (offering_id, state, reason, updated_by)
  select o.id, 'open', 'test fixture', gen_random_uuid() from public.offerings o
   where o.id like 'mj-%' and not o.is_demo;
  insert into public.booking_periods (id, offering_id, kind, label, starts_on, ends_on, opens_on,
                                      price_piasters, quota, quota_confirmed_on, bookings_open) values
    ('mj-p', 'mj-g', 'month', 'One', current_date + 10, current_date + 40, current_date - 1, 80000, 5, current_date, true);
  insert into public.period_sessions (period_id, session_date, start_time, end_time) values
    ('mj-p', current_date + 10, '18:00', '19:30');
  -- Nothing else is due in this database for the counts below.
  update public.bookings set hold_ends_at = now() + interval '30 days'
   where status = 'pending' and hold_ends_at <= now() + interval '3 days';
end;
$$;

do $$
declare
  j jsonb;
  b1 uuid;
  b2 uuid;
  n integer;
begin
  -- Two requests, then the clock moves past their holds.
  set local role authenticated;
  perform mj_test.as_user('s1');
  b1 := (public.request_booking('mj-p', 'mj-key-0001') ->> 'booking_id')::uuid;
  perform mj_test.as_user('s2');
  b2 := (public.request_booking('mj-p', 'mj-key-0002') ->> 'booking_id')::uuid;
  reset role;
  perform set_config('request.jwt.claims', '', true);
  perform set_config('thanawia.clock_offset', '3 days', true);

  -- Clients cannot run the jobs.
  set local role authenticated;
  perform mj_test.as_user('owner');
  if mj_test.state_of($q$select public.run_maintenance('expire_holds')$q$) <> '42501'
     or mj_test.state_of('select public.expire_holds_batch(10)') <> '42501'
     or mj_test.state_of('select count(*) from public.maintenance_runs') <> '42501' then
    raise exception 'a client can run or read the jobs';
  end if;
  reset role;

  -- Unknown job: refused, nothing recorded.
  if public.run_maintenance('everything') ->> 'reason' <> 'unknown_job' then raise exception 'unknown job ran'; end if;

  -- Expire: both closed, with history and a live signal for each student.
  set local role service_role;
  j := public.run_maintenance('expire_holds');
  reset role;
  if j ->> 'outcome' <> 'done' or (j ->> 'rows')::int <> 2 then raise exception 'expire: %', j; end if;
  if (select count(*) from public.bookings where id in (b1, b2)
        and status = 'canceled' and expired_hold and ended_by = 'system') <> 2 then
    raise exception 'holds not closed';
  end if;
  if (select count(*) from public.lifecycle_events where booking_id in (b1, b2)
        and event = 'booking_hold_expired' and actor_role = 'system') <> 2
     or (select count(*) from public.student_events where ref_id in (b1::text, b2::text)) <> 4 then
    raise exception 'history or signals missing';
  end if;
  -- Again: nothing left, nothing duplicated.
  j := public.run_maintenance('expire_holds');
  if (j ->> 'rows')::int <> 0
     or (select count(*) from public.lifecycle_events where booking_id in (b1, b2)
           and event = 'booking_hold_expired') <> 2 then
    raise exception 'not idempotent: %', j;
  end if;

  -- A failure rolls back the run's own changes and is recorded.
  set local role authenticated;
  perform mj_test.as_user('s1');
  b1 := (public.request_booking('mj-p', 'mj-key-0003') ->> 'booking_id')::uuid;
  reset role;
  perform set_config('request.jwt.claims', '', true);
  perform set_config('thanawia.clock_offset', '6 days', true);
  create function mj_test.boom() returns trigger language plpgsql as $f$
  begin raise exception 'simulated failure'; end; $f$;
  create trigger mj_boom before update on public.bookings for each row execute function mj_test.boom();
  j := public.run_maintenance('expire_holds');
  if j ->> 'outcome' <> 'failed'
     or (select status from public.bookings where id = b1) <> 'pending'
     or not exists (select 1 from public.maintenance_runs where job = 'expire_holds' and outcome = 'failed'
                      and error like 'P0001: simulated failure%') then
    raise exception 'failure handling: %', j;
  end if;
  drop trigger mj_boom on public.bookings;
  -- Recovery: the next run does the work.
  j := public.run_maintenance('expire_holds');
  if (j ->> 'rows')::int <> 1 or (select status from public.bookings where id = b1) <> 'canceled' then
    raise exception 'recovery: %', j;
  end if;
  perform set_config('thanawia.clock_offset', '', true);

  -- Prune: only signals older than 14 days go.
  insert into public.student_events (student_id, kind, ref_id, at)
  select current_setting('mj.s2')::uuid, 'booking_changed', 'old-' || g, now() - interval '15 days'
    from generate_series(1, 7) g;
  select count(*) into n from public.student_events where student_id = current_setting('mj.s2')::uuid;
  j := public.run_maintenance('prune_signals');
  if (j ->> 'rows')::int < 7
     or (select count(*) from public.student_events where student_id = current_setting('mj.s2')::uuid) <> n - 7 then
    raise exception 'prune: %', j;
  end if;
  if (public.run_maintenance('prune_signals') ->> 'rows')::int <> 0 then raise exception 'prune not idempotent'; end if;

  -- Monitoring: administrators see each job; others do not.
  set local role authenticated;
  perform mj_test.as_user('admin');
  j := public.admin_maintenance_status();
  if j ->> 'outcome' <> 'maintenance'
     or not (j -> 'jobs') @> '[{"job": "expire_holds", "last_outcome": "done", "overdue": false},
                              {"job": "prune_signals", "last_outcome": "done", "overdue": false}]' then
    raise exception 'status: %', j;
  end if;
  perform mj_test.as_user('owner');
  if public.admin_maintenance_status() ->> 'outcome' is not null then
    raise exception 'a center owner read the maintenance status';
  end if;
  reset role;
  raise notice 'maintenance job tests passed';
end;
$$;

rollback;
