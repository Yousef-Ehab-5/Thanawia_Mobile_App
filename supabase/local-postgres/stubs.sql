-- Stand-ins for the parts of Supabase that the Thanawia SQL depends on, so the
-- migrations and the SQL tests can run on a PLAIN PostgreSQL (see README.md).
-- This is NOT Supabase: it only mimics the few objects we use (roles, auth.users,
-- auth.sessions, auth.uid(), auth.jwt(), storage.buckets/objects). Never run it
-- on the hosted project (it would fail anyway: those objects already exist).
--
-- Unlike hosted Supabase it sets NO default privileges, so a migration that
-- forgets a GRANT fails here (the first accounts migration forgot one).

-- Roles live in the whole server, not in one database: create them only once.
do $$
begin
  if not exists (select 1 from pg_roles where rolname = 'anon') then
    create role anon nologin;
  end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then
    create role authenticated nologin;
  end if;
  if not exists (select 1 from pg_roles where rolname = 'service_role') then
    create role service_role nologin bypassrls;
  end if;
end;
$$;

-- Supabase installs pgcrypto in the "extensions" schema; the ticket functions
-- (migration 31) call extensions.hmac.
create schema extensions;
create extension pgcrypto with schema extensions;

create schema auth;
grant usage on schema auth to anon, authenticated, service_role;

create table auth.users (
  id uuid primary key,
  instance_id uuid,
  aud text,
  role text,
  email text,
  email_confirmed_at timestamptz,
  last_sign_in_at timestamptz,
  banned_until timestamptz,
  raw_user_meta_data jsonb,
  raw_app_meta_data jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create table auth.sessions (
  id uuid primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz
);

create function auth.jwt() returns jsonb
language sql stable as $$
  select coalesce(
    nullif(current_setting('request.jwt.claim', true), ''),
    nullif(current_setting('request.jwt.claims', true), '')
  )::jsonb
$$;

create function auth.uid() returns uuid
language sql stable as $$
  select nullif(auth.jwt() ->> 'sub', '')::uuid
$$;

grant execute on function auth.jwt(), auth.uid() to anon, authenticated, service_role;

-- Storage: buckets and objects, with row level security like the real thing.
create schema storage;
grant usage on schema storage to anon, authenticated, service_role;

create table storage.buckets (
  id text primary key,
  name text not null unique,
  public boolean not null default false,
  file_size_limit bigint,
  allowed_mime_types text[],
  created_at timestamptz not null default now()
);

create table storage.objects (
  id uuid primary key default gen_random_uuid(),
  bucket_id text references storage.buckets (id),
  name text,
  owner uuid,
  metadata jsonb,
  created_at timestamptz not null default now()
);
alter table storage.objects enable row level security;
grant select on storage.buckets, storage.objects to anon, authenticated, service_role;

-- storage.foldername(name): the folders of an object path, like the real helper.
create function storage.foldername(name text) returns text[]
language plpgsql immutable as $$
declare _parts text[];
begin
  select string_to_array(name, '/') into _parts;
  return _parts[1:array_length(_parts, 1) - 1];
end;
$$;
grant execute on function storage.foldername(text) to anon, authenticated, service_role;

-- Like the real storage.objects: signed-in users may try to insert, update and
-- delete (row level security then decides).
grant insert, update, delete on storage.objects to authenticated;
