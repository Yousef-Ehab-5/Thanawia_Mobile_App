-- Tests for 20261207000041_real_catalog_statistics.sql. Rolled back; ids and
-- emails start with "rs-". The names are placeholders for the test, not catalog
-- data. Each figure is compared before and after adding fictional records and a
-- test account, so rows already in the database do not matter. Look for the
-- notice "real catalog statistics tests passed".

begin;

create schema rs_test;
grant usage on schema rs_test to authenticated;
create function rs_test.mode(p_real boolean) returns void language plpgsql as $$
begin
  perform set_config('request.headers',
    case when p_real then '{"x-thanawia-catalog":"real"}' else '' end, true);
end; $$;
-- The figures this migration filters, for the current mode.
create function rs_test.figures() returns jsonb language plpgsql as $$
declare
  o jsonb := public.admin_overview() -> 'metrics';
  w jsonb := public.admin_report(current_date - 6, current_date, null, null) -> 'weeks';
  a jsonb := public.admin_attendance_overview(current_date - 6, current_date, null);
begin
  return jsonb_build_object(
    'students', o -> 'student_accounts',
    'student_rows', public.admin_students('', 'all', 0, 50) -> 'total',
    'invitations', o -> 'invitations_pending',
    'expiring', jsonb_array_length(public.admin_queues() -> 'invitations_expiring'),
    'week_students', (select sum((x ->> 'students')::int) from jsonb_array_elements(w) x),
    'week_teachers', (select sum((x ->> 'teachers')::int) from jsonb_array_elements(w) x),
    'week_centers', (select sum((x ->> 'centers')::int) from jsonb_array_elements(w) x),
    'scans', a -> 'scans' -> 'total',
    'scan_log', public.admin_scan_log() -> 'total');
end; $$;
grant execute on all functions in schema rs_test to authenticated;

do $$
declare
  v_owner uuid := gen_random_uuid();
  v_test uuid := gen_random_uuid();
  v_person uuid := gen_random_uuid();
  born text := (current_date - interval '16 years')::date::text;
  before_real jsonb;
  before_all jsonb;
  after_real jsonb;
  after_all jsonb;
  k text;
  expected_real jsonb;

begin
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
  values (v_owner, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
          'rs-owner@example.test', now(), jsonb_build_object('full_name', 'Rs Owner'));
  insert into public.role_grants (account_id, role, admin_level) values (v_owner, 'thanawia_admin', 'owner');
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', v_owner, 'role', 'authenticated', 'aal', 'aal2')::text, true);

  set local role authenticated;
  perform rs_test.mode(true);
  before_real := rs_test.figures();
  perform rs_test.mode(false);
  before_all := rs_test.figures();
  reset role;

  -- Fictional: a center with an invitation and a scan, a teacher, and a student
  -- on a reserved test domain. Real: one of each of center, teacher, student.
  insert into public.centers (id, name, status, is_demo) values
    ('rs-real', 'RS Center A', 'published', false),
    ('rs-demo', 'RS Center B', 'published', true);
  insert into public.teachers (id, name, main_subject_id, status, is_demo) values
    ('rs-t-real', 'RS Teacher A', 'physics', 'published', false),
    ('rs-t-demo', 'RS Teacher B', 'physics', 'published', true);
  insert into public.staff_invitations (center_id, email, code_hash, invited_by, expires_at)
  values ('rs-demo', 'rs-invitee@example.test', 'rs-hash-1', v_owner, now() + interval '24 hours');
  insert into public.ticket_scans (center_id, actor_id, method, result)
  values ('rs-demo', v_owner, 'code', 'not_found'), ('rs-real', v_owner, 'code', 'not_found');
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
  select u.id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', u.email, now(),
         jsonb_build_object('account_kind', 'student', 'first_name', 'Rs', 'second_name', 'Test',
           'last_name', 'Student', 'date_of_birth', born, 'area_id', 'shoubra',
           'system_id', 'thanaweya-amma', 'grade_id', 'secondary-3', 'track_id', 'ta-science',
           'whatsapp_number', '01011112222')
    from (values (v_test, 'rs-student@example.test'), (v_person, 'rs-student@rs-check.dev')) as u(id, email);

  set local role authenticated;
  perform rs_test.mode(true);
  after_real := rs_test.figures();
  perform rs_test.mode(false);
  after_all := rs_test.figures();
  reset role;

  -- Real mode grows only by the real center, teacher, student and scan.
  expected_real := '{"students": 1, "student_rows": 1, "invitations": 0, "expiring": 0,
    "week_students": 1, "week_teachers": 1, "week_centers": 1, "scans": 1, "scan_log": 1}';
  for k in select jsonb_object_keys(expected_real) loop
    if (after_real ->> k)::int - (before_real ->> k)::int <> (expected_real ->> k)::int then
      raise exception 'real mode %: % to %', k, before_real ->> k, after_real ->> k;
    end if;
  end loop;
  -- Without the header every record still counts.
  expected_real := '{"students": 2, "student_rows": 2, "invitations": 1, "expiring": 1,
    "week_students": 2, "week_teachers": 2, "week_centers": 2, "scans": 2, "scan_log": 2}';
  for k in select jsonb_object_keys(expected_real) loop
    if (after_all ->> k)::int - (before_all ->> k)::int <> (expected_real ->> k)::int then
      raise exception 'all records %: % to %', k, before_all ->> k, after_all ->> k;
    end if;
  end loop;

  -- The helpers are not part of the API.
  set local role authenticated;
  begin
    perform public.center_counted('rs-demo');
    raise exception 'a client can call center_counted';
  exception when insufficient_privilege then null;
  end;
  reset role;
  raise notice 'real catalog statistics tests passed';
end;
$$;

rollback;
