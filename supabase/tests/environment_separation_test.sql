-- Tests for 20261203000036_environment_separation.sql: the project's
-- environment is one-way, promotion needs a project with no fictional data, a
-- production project refuses fictional rows and reserved test e-mail domains,
-- and the audit lists what must not exist. Rolled back; ids start with "es-".
-- Look for the notice "environment separation tests passed".

begin;

create schema es_test;
grant usage on schema es_test to anon, authenticated, service_role;
create function es_test.state_of(stmt text) returns text language plpgsql as $$
begin execute stmt; return '00000'; exception when others then return sqlstate; end; $$;
grant execute on all functions in schema es_test to anon, authenticated, service_role;

do $$
declare
  v_state text;
  v_demo_before bigint;
  v_audit bigint;
begin
  -- Development is the default and nothing is blocked there.
  assert public.platform_environment() = 'development', 'development by default';
  insert into public.centers (id, name, status, is_demo) values ('es-demo', 'ES Demo', 'draft', true);
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at)
  values (gen_random_uuid(), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
          'es-dev@example.test', now());

  -- The reserved-domain rule.
  assert public.is_reserved_test_email('a@example.test'), 'example.test';
  assert public.is_reserved_test_email('A@Example.COM'), 'example.com, any case';
  assert public.is_reserved_test_email('a@school.invalid'), '.invalid';
  assert public.is_reserved_test_email('a@x.example'), '.example';
  assert not public.is_reserved_test_email('a@gmail.com'), 'gmail is real';
  assert not public.is_reserved_test_email('a@notexample.com'), 'notexample.com is real';
  assert not public.is_reserved_test_email('a@example.com.eg'), 'example.com.eg is a real suffix';
  assert not public.is_reserved_test_email(null), 'null';

  -- Promotion is refused while fictional data exists.
  select count(*) into v_demo_before from public.demo_row_counts();
  assert v_demo_before > 0, 'the test has fictional rows (es-demo at least)';
  v_state := es_test.state_of($q$update public.platform_flags set environment = 'production'$q$);
  assert v_state = '23514', 'promotion refused with demo data: ' || v_state;
  assert public.platform_environment() = 'development', 'still development';

  -- An unknown value is refused.
  v_state := es_test.state_of($q$update public.platform_flags set environment = 'staging'$q$);
  assert v_state = '23514', 'unknown environment: ' || v_state;

  -- Promotion itself (with the demo rows out of the way: triggers are skipped
  -- for the flip only, in this rolled-back transaction).
  set local session_replication_role = replica;
  update public.platform_flags set environment = 'production';
  set local session_replication_role = origin;
  assert public.platform_environment() = 'production', 'now production';

  -- Production refuses fictional rows, new or turned fictional.
  v_state := es_test.state_of($q$insert into public.centers (id, name, status, is_demo) values ('es-demo2', 'ES Demo 2', 'draft', true)$q$);
  assert v_state = '23514', 'demo insert refused in production: ' || v_state;
  insert into public.centers (id, name, status, is_demo) values ('es-real', 'ES Real', 'draft', false);
  -- Not flagged, but named like a fixture: only the audit can tell.
  insert into public.centers (id, name, status, is_demo) values ('demo-es-unflagged', 'Fixture-looking', 'draft', false);
  v_state := es_test.state_of($q$update public.centers set is_demo = true where id = 'es-real'$q$);
  assert v_state = '23514', 'turning a record fictional is refused: ' || v_state;
  v_state := es_test.state_of($q$insert into public.teachers (id, name, main_subject_id, status, is_demo) values ('es-t', 'ES T', (select id from public.subjects limit 1), 'draft', true)$q$);
  assert v_state = '23514', 'teachers too: ' || v_state;

  -- Production refuses accounts on test domains, new or re-addressed.
  v_state := es_test.state_of($q$insert into auth.users (id, instance_id, aud, role, email) values (gen_random_uuid(), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'es-prod@example.test')$q$);
  assert v_state = '23514', 'test domain refused: ' || v_state;
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at)
  values ('00000000-0000-4000-8000-0000000e5001', '00000000-0000-0000-0000-000000000000',
          'authenticated', 'authenticated', 'real.person@gmail.com', now());
  v_state := es_test.state_of($q$update auth.users set email = 'real.person@example.com' where id = '00000000-0000-4000-8000-0000000e5001'$q$);
  assert v_state = '23514', 'changing to a test domain refused: ' || v_state;

  -- One way only.
  v_state := es_test.state_of($q$update public.platform_flags set environment = 'development'$q$);
  assert v_state = '23514', 'no way back: ' || v_state;
  v_state := es_test.state_of($q$delete from public.platform_flags$q$);
  assert v_state = '23514', 'the row cannot be deleted: ' || v_state;
  assert public.platform_environment() = 'production', 'still production';

  -- The real booking switch is unaffected.
  assert not (select f.real_bookings_enabled from public.platform_flags f), 'bookings still closed';

  -- The audit lists the rows that must not exist (the ones this test left in).
  select count(*) into v_audit from public.production_data_audit()
   where category = 'demo_flagged_rows' and item = 'centers';
  assert v_audit = 1, 'the audit lists demo centers';
  select count(*) into v_audit from public.production_data_audit()
   where category = 'test_domain_accounts';
  assert v_audit = 1, 'the audit lists test-domain accounts';
  select count(*) into v_audit from public.production_data_audit()
   where category = 'fixture_id_prefix' and item = 'centers';
  assert v_audit = 1, 'the audit lists fixture id prefixes';
  select count(*) into v_audit from public.production_data_audit()
   where category = 'environment_not_production';
  assert v_audit = 0, 'environment is production';

  -- Clients cannot call any of it.
  set local role authenticated;
  v_state := es_test.state_of($q$select public.production_data_audit()$q$);
  assert v_state = '42501', 'audit not callable by clients: ' || v_state;
  v_state := es_test.state_of($q$select public.platform_environment()$q$);
  assert v_state = '42501', 'environment not readable through functions by clients: ' || v_state;
  v_state := es_test.state_of($q$update public.platform_flags set environment = 'development'$q$);
  assert v_state = '42501', 'no client write: ' || v_state;
  reset role;

  raise notice 'environment separation tests passed';
end
$$;

rollback;
