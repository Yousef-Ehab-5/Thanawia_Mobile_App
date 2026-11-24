-- Thanawia: student accounts (step B7, first migration).
--
-- What this creates:
--   1. Reference tables for the study choices (areas, education systems, grades,
--      academic tracks, and which tracks each system and grade offers). They hold
--      the same values as the app's bundled catalog.
--   2. student_profiles: one row per signed-in student, created automatically
--      when the account is created.
--   3. The security rules (Row Level Security): a student can read and change
--      only their own profile, and only their study details.
--
-- Passwords and emails are NOT stored here. Supabase's sign-in system keeps them
-- in its own protected table (auth.users); the password is hashed there.
--
-- Run this once in the Supabase SQL editor (see supabase/README.md).

-- ---------------------------------------------------------------------------
-- 1. Reference tables
-- ---------------------------------------------------------------------------

create table public.areas (
  id text primary key,
  name text not null,
  governorate text not null,
  sort_order integer not null
);

create table public.education_systems (
  id text primary key,
  name text not null
);

create table public.grades (
  id text primary key,
  name text not null,
  level integer not null unique
);

create table public.academic_tracks (
  id text primary key,
  system_id text not null references public.education_systems (id),
  name text not null
);

-- Which tracks a student of a system and grade chooses from. A pair with no row
-- here has no tracks (Secondary 1 of both systems).
create table public.track_options (
  system_id text not null references public.education_systems (id),
  grade_id text not null references public.grades (id),
  track_id text not null references public.academic_tracks (id),
  primary key (system_id, grade_id, track_id)
);

insert into public.areas (id, name, governorate, sort_order) values
  ('shoubra', 'Shoubra', 'Cairo', 1),
  ('shoubra-el-kheima', 'Shoubra El Kheima', 'Qalyubia', 2),
  ('ain-shams', 'Ain Shams', 'Cairo', 3);

insert into public.education_systems (id, name) values
  ('thanaweya-amma', 'Thanaweya Amma'),
  ('egyptian-baccalaureate', 'Egyptian Baccalaureate');

insert into public.grades (id, name, level) values
  ('secondary-1', 'Secondary 1', 1),
  ('secondary-2', 'Secondary 2', 2),
  ('secondary-3', 'Secondary 3', 3);

insert into public.academic_tracks (id, system_id, name) values
  ('ta-scientific', 'thanaweya-amma', 'Scientific'),
  ('ta-literary', 'thanaweya-amma', 'Literary'),
  ('ta-science', 'thanaweya-amma', 'Science'),
  ('ta-mathematics', 'thanaweya-amma', 'Mathematics'),
  ('eb-medicine-life-sciences', 'egyptian-baccalaureate', 'Medicine and Life Sciences'),
  ('eb-engineering-computer-science', 'egyptian-baccalaureate', 'Engineering and Computer Science'),
  ('eb-business', 'egyptian-baccalaureate', 'Business'),
  ('eb-arts-literature', 'egyptian-baccalaureate', 'Arts and Literature');

insert into public.track_options (system_id, grade_id, track_id) values
  ('thanaweya-amma', 'secondary-2', 'ta-scientific'),
  ('thanaweya-amma', 'secondary-2', 'ta-literary'),
  ('thanaweya-amma', 'secondary-3', 'ta-science'),
  ('thanaweya-amma', 'secondary-3', 'ta-mathematics'),
  ('thanaweya-amma', 'secondary-3', 'ta-literary'),
  ('egyptian-baccalaureate', 'secondary-2', 'eb-medicine-life-sciences'),
  ('egyptian-baccalaureate', 'secondary-2', 'eb-engineering-computer-science'),
  ('egyptian-baccalaureate', 'secondary-2', 'eb-business'),
  ('egyptian-baccalaureate', 'secondary-2', 'eb-arts-literature'),
  ('egyptian-baccalaureate', 'secondary-3', 'eb-medicine-life-sciences'),
  ('egyptian-baccalaureate', 'secondary-3', 'eb-engineering-computer-science'),
  ('egyptian-baccalaureate', 'secondary-3', 'eb-business'),
  ('egyptian-baccalaureate', 'secondary-3', 'eb-arts-literature');

-- Anyone may read the reference lists (the sign-up form needs them before
-- sign-in); nobody can change them through the app.
alter table public.areas enable row level security;
alter table public.education_systems enable row level security;
alter table public.grades enable row level security;
alter table public.academic_tracks enable row level security;
alter table public.track_options enable row level security;

create policy "reference lists are public" on public.areas
  for select to anon, authenticated using (true);
create policy "reference lists are public" on public.education_systems
  for select to anon, authenticated using (true);
create policy "reference lists are public" on public.grades
  for select to anon, authenticated using (true);
create policy "reference lists are public" on public.academic_tracks
  for select to anon, authenticated using (true);
create policy "reference lists are public" on public.track_options
  for select to anon, authenticated using (true);

-- ---------------------------------------------------------------------------
-- 2. Student profiles
-- ---------------------------------------------------------------------------

create table public.student_profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  first_name text not null check (char_length(btrim(first_name)) between 2 and 40),
  second_name text not null check (char_length(btrim(second_name)) between 2 and 40),
  last_name text not null check (char_length(btrim(last_name)) between 2 and 40),
  date_of_birth date not null,
  area_id text not null references public.areas (id),
  system_id text not null references public.education_systems (id),
  grade_id text not null references public.grades (id),
  track_id text references public.academic_tracks (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- The rules that cannot be a simple CHECK: the student's age, and a track that
-- must match the system and grade. The app checks the same things first for
-- friendly messages; this is the part nobody can bypass.
create function public.validate_student_profile()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  has_tracks boolean;
begin
  if new.date_of_birth > current_date
     or extract(year from age(current_date, new.date_of_birth)) < 10
     or extract(year from age(current_date, new.date_of_birth)) > 30 then
    raise exception 'date_of_birth must make the student between 10 and 30 years old'
      using errcode = '23514';
  end if;

  select exists (
    select 1 from public.track_options o
    where o.system_id = new.system_id and o.grade_id = new.grade_id
  ) into has_tracks;

  if has_tracks then
    if new.track_id is null or not exists (
      select 1 from public.track_options o
      where o.system_id = new.system_id
        and o.grade_id = new.grade_id
        and o.track_id = new.track_id
    ) then
      raise exception 'track_id is required and must belong to the system and grade'
        using errcode = '23514';
    end if;
  elsif new.track_id is not null then
    raise exception 'this system and grade have no tracks'
      using errcode = '23514';
  end if;

  new.updated_at = now();
  return new;
end;
$$;

create trigger student_profiles_validate
  before insert or update on public.student_profiles
  for each row execute function public.validate_student_profile();

-- Creates the profile in the same step as the account, from the details the app
-- sends with the sign-up. If any detail is missing or invalid, the whole sign-up
-- fails, so there are never accounts without a valid profile.
create function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.student_profiles (
    id, first_name, second_name, last_name, date_of_birth,
    area_id, system_id, grade_id, track_id
  ) values (
    new.id,
    new.raw_user_meta_data ->> 'first_name',
    new.raw_user_meta_data ->> 'second_name',
    new.raw_user_meta_data ->> 'last_name',
    (new.raw_user_meta_data ->> 'date_of_birth')::date,
    new.raw_user_meta_data ->> 'area_id',
    new.raw_user_meta_data ->> 'system_id',
    new.raw_user_meta_data ->> 'grade_id',
    nullif(new.raw_user_meta_data ->> 'track_id', '')
  );
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------------------
-- 3. Security rules
-- ---------------------------------------------------------------------------

alter table public.student_profiles enable row level security;

-- A student sees only their own profile.
create policy "students read their own profile" on public.student_profiles
  for select to authenticated
  using (id = (select auth.uid()));

-- A student may change only their own profile ...
create policy "students update their own profile" on public.student_profiles
  for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- ... and only the study details. Names and date of birth are fixed after
-- sign-up (a correction goes through support, a later step). There is no insert
-- or delete policy: the profile is created by the trigger above and removed with
-- the account.
revoke all on public.student_profiles from anon, authenticated;
grant select on public.student_profiles to authenticated;
grant update (area_id, system_id, grade_id, track_id)
  on public.student_profiles to authenticated;
