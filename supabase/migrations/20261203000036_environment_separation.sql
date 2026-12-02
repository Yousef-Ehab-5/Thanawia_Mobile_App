-- Phase 8: the database knows whether it is the development project or the
-- production project, and a production project refuses fictional data.
--
-- Until now the separation between fictional demo data and real records was a
-- convention (`is_demo` flags, a seed file only the development project loads).
-- This migration makes it a rule of the database itself, so it holds even if a
-- seed script, a test script or a copied SQL file is run on the wrong project:
--
--   * platform_flags.environment is 'development' (the default, so every
--     existing project is unchanged) or 'production'. It is set once, by the
--     owner, in the SQL editor of the production project at provisioning
--     (supabase/production/01_mark_production.sql). No client can write it, and
--     it can never be set back to 'development'.
--   * Marking a project 'production' is refused while any fictional record
--     (is_demo = true) exists, so a database that holds demo data can never be
--     promoted by mistake.
--   * On a production project, no row with is_demo = true can be inserted or
--     updated into existence on any table that has the column (found by name,
--     so a table added later is covered automatically), and no account whose
--     e-mail is on a reserved test domain (example.com/net/org, *.test,
--     *.example, *.invalid, *.localhost) can be created or re-addressed.
--   * production_data_audit() lists everything that must not exist in
--     production (demo-flagged rows, demo/fixture id prefixes, test-domain
--     accounts). It returns no rows on a clean project. It has no client grant:
--     the owner runs it in the SQL editor (supabase/production/02_audit.sql).
--
-- Nothing here changes behaviour on the development project: its environment
-- stays 'development', so the triggers do nothing there.

begin;

alter table public.platform_flags
  add column environment text not null default 'development'
    check (environment in ('development', 'production'));

comment on column public.platform_flags.environment is
  'development or production. Set once to production at provisioning; never back.';

-- The environment of this project; development when nothing says otherwise.
create function public.platform_environment()
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select f.environment from public.platform_flags f), 'development')
$$;
revoke all on function public.platform_environment() from public, anon, authenticated;

-- How many fictional rows exist, table by table (every public base table that
-- has an is_demo column). Used to refuse promotion and by the audit.
create function public.demo_row_counts()
returns table (table_name text, demo_rows bigint)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  t record;
  n bigint;
begin
  for t in
    select c.table_name
      from information_schema.columns c
      join information_schema.tables x
        on x.table_schema = c.table_schema and x.table_name = c.table_name
     where c.table_schema = 'public' and c.column_name = 'is_demo'
       and x.table_type = 'BASE TABLE'
     order by c.table_name
  loop
    execute format('select count(*) from public.%I where is_demo', t.table_name) into n;
    if n > 0 then
      table_name := t.table_name;
      demo_rows := n;
      return next;
    end if;
  end loop;
end
$$;
revoke all on function public.demo_row_counts() from public, anon, authenticated;

-- The environment is one-way, and promotion needs a project with no fictional data.
create function public.guard_platform_environment()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'DELETE' then
    raise exception 'the platform flags row cannot be deleted' using errcode = '23514';
  end if;
  if old.environment = 'production' and new.environment <> 'production' then
    raise exception 'a production project cannot be changed back to development'
      using errcode = '23514';
  end if;
  if new.environment = 'production' and old.environment <> 'production'
     and exists (select 1 from public.demo_row_counts()) then
    raise exception 'this project holds fictional demo data and cannot be marked production: %',
      (select string_agg(d.table_name || ' (' || d.demo_rows || ')', ', ') from public.demo_row_counts() d)
      using errcode = '23514';
  end if;
  new.changed_at := now();
  return new;
end
$$;
revoke all on function public.guard_platform_environment() from public, anon, authenticated;

create trigger platform_flags_guard_environment
  before update or delete on public.platform_flags
  for each row execute function public.guard_platform_environment();

-- A production project accepts no fictional row. AFTER the row is written, so
-- values filled in by other triggers are the ones judged.
create function public.refuse_demo_in_production()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.is_demo and public.platform_environment() = 'production' then
    raise exception 'demo records are not allowed on the production project (%)', tg_table_name
      using errcode = '23514';
  end if;
  return new;
end
$$;
revoke all on function public.refuse_demo_in_production() from public, anon, authenticated;

do $$
declare
  t record;
begin
  for t in
    select c.table_name
      from information_schema.columns c
      join information_schema.tables x
        on x.table_schema = c.table_schema and x.table_name = c.table_name
     where c.table_schema = 'public' and c.column_name = 'is_demo'
       and x.table_type = 'BASE TABLE'
  loop
    execute format(
      'create trigger refuse_demo_in_production '
      'after insert or update on public.%I '
      'for each row execute function public.refuse_demo_in_production()',
      t.table_name);
  end loop;
end
$$;

-- E-mail addresses that can only belong to a test account (RFC 2606 names and
-- the reserved example domains). Patterns avoid backslashes on purpose.
create function public.is_reserved_test_email(p_email text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select lower(coalesce(p_email, '')) ~ '@(example[.](com|net|org)|[^@]*[.](test|example|invalid|localhost))$'
$$;
revoke all on function public.is_reserved_test_email(text) from public, anon, authenticated;

create function public.refuse_test_accounts_in_production()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if public.platform_environment() = 'production'
     and public.is_reserved_test_email(new.email) then
    raise exception 'test e-mail domains are not allowed on the production project'
      using errcode = '23514';
  end if;
  return new;
end
$$;
revoke all on function public.refuse_test_accounts_in_production() from public, anon, authenticated;

create trigger refuse_test_accounts_in_production
  before insert or update of email on auth.users
  for each row execute function public.refuse_test_accounts_in_production();

-- Everything that must not exist in production. No rows = clean.
create function public.production_data_audit()
returns table (category text, item text, row_count bigint)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  n bigint;
begin
  category := 'demo_flagged_rows';
  for item, row_count in select d.table_name, d.demo_rows from public.demo_row_counts() d loop
    return next;
  end loop;

  category := 'fixture_id_prefix';
  select count(*) into n from public.centers where id ~ '^(demo|rh|mj|qv|tk)-';
  if n > 0 then item := 'centers'; row_count := n; return next; end if;
  select count(*) into n from public.teachers where id ~ '^(demo|rh|mj|qv|tk)-';
  if n > 0 then item := 'teachers'; row_count := n; return next; end if;
  select count(*) into n from public.branches where id ~ '^(demo|rh|mj|qv|tk)-';
  if n > 0 then item := 'branches'; row_count := n; return next; end if;
  select count(*) into n from public.offerings where id ~ '^(demo|rh|mj|qv|tk)-';
  if n > 0 then item := 'offerings'; row_count := n; return next; end if;

  category := 'test_domain_accounts';
  select count(*) into n from auth.users u where public.is_reserved_test_email(u.email);
  if n > 0 then item := 'auth.users'; row_count := n; return next; end if;

  category := 'environment_not_production';
  if public.platform_environment() <> 'production' then
    item := 'platform_flags.environment is ' || public.platform_environment();
    row_count := 1;
    return next;
  end if;
end
$$;
revoke all on function public.production_data_audit() from public, anon, authenticated;

commit;
