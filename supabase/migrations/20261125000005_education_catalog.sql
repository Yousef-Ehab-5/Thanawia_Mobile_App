-- Thanawia: the education catalog (teachers, centers, branches, assignments,
-- offerings, schedules, prices), photo storage, and the role foundation for the
-- future Teacher, Center and Administration portals.
--
-- WHAT THIS CREATES
--   Reference data   subjects, track_subjects (which subjects a branch/track sees)
--   Catalog          centers, branches, teachers, teacher_center_affiliations,
--                    offerings (+ offering_grades, schedule_slots), contact_channels
--   Roles            role_grants and the helper functions the portals will use
--   Photos           two public storage buckets and upload policies by role
--
-- WHO MAY DO WHAT (row level security on every table)
--   * Everybody (anon and signed in) reads PUBLISHED records only. A branch counts
--     only while its center is published; an offering only while its teacher, its
--     branch (and that branch's center) are published. Contact channels are shown
--     only for published, non-demo owners.
--   * Nobody writes catalog rows through the API in this migration: no insert,
--     update or delete policy exists, and the privileges are revoked. Writes come
--     from the dashboard now and from role-checked functions in the portal phases.
--   * A person with a role grant (center owner or staff, teacher, administrator)
--     can also READ their own center's or their own teacher record when it is not
--     published. Centers are isolated from each other.
--   * Roles are never taken from user metadata or sign-up: only from role_grants,
--     which no client can write.
--
-- DEMO DATA vs REAL DATA
--   Every catalog row has is_demo. Synthetic development rows (supabase/seed/
--   dev_demo_catalog.sql) are is_demo = true; real business records are false.
--   The seed is NOT part of this migration and must never be run in production;
--   supabase/seed/remove_dev_demo_catalog.sql deletes exactly the demo rows.
--
-- Run once in the SQL editor. Undo: supabase/rollbacks/20261125000005_rollback.sql

begin;

-- ---------------------------------------------------------------------------
-- 0. Helpers
-- ---------------------------------------------------------------------------

create or replace function public.touch_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- 1. Reference data: subjects and which subjects each branch (track) sees
-- ---------------------------------------------------------------------------

create table public.subjects (
  id text primary key,
  name text not null check (char_length(btrim(name)) between 1 and 60),
  curriculum_order integer not null unique,
  icon_key text
);

insert into public.subjects (id, name, curriculum_order, icon_key) values
  ('physics', 'Physics', 1, 'atom'),
  ('chemistry', 'Chemistry', 2, 'flask'),
  ('math', 'Math', 3, 'calculator'),
  ('english', 'English', 4, 'book'),
  ('arabic', 'Arabic', 5, 'quill'),
  ('biology', 'Biology', 6, 'microscope');

-- A first draft, to be confirmed by the owner (decision D8): the same table the
-- app has in lib/data/catalog/subject_scope.dart, now as data. A student with no
-- branch (Secondary 1) sees every subject.
create table public.track_subjects (
  track_id text not null references public.academic_tracks (id),
  subject_id text not null references public.subjects (id),
  primary key (track_id, subject_id)
);

insert into public.track_subjects (track_id, subject_id) values
  ('ta-science', 'physics'), ('ta-science', 'chemistry'), ('ta-science', 'biology'),
  ('ta-science', 'english'), ('ta-science', 'arabic'),
  ('ta-mathematics', 'math'), ('ta-mathematics', 'physics'), ('ta-mathematics', 'chemistry'),
  ('ta-mathematics', 'english'), ('ta-mathematics', 'arabic'),
  ('ta-literary', 'english'), ('ta-literary', 'arabic'),
  ('eb-engineering-computer-science', 'math'), ('eb-engineering-computer-science', 'physics'),
  ('eb-engineering-computer-science', 'chemistry'), ('eb-engineering-computer-science', 'english'),
  ('eb-engineering-computer-science', 'arabic'),
  ('eb-business', 'math'), ('eb-business', 'english'), ('eb-business', 'arabic'),
  ('eb-arts-literature', 'english'), ('eb-arts-literature', 'arabic');

-- ---------------------------------------------------------------------------
-- 2. Centers, branches, teachers
-- ---------------------------------------------------------------------------

create table public.centers (
  id text primary key default gen_random_uuid()::text,
  name text not null check (char_length(btrim(name)) between 1 and 120),
  description text check (description is null or char_length(btrim(description)) > 0),
  cover_path text,
  status text not null default 'draft' check (status in ('draft', 'published', 'unlisted')),
  is_demo boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.branches (
  id text primary key default gen_random_uuid()::text,
  center_id text not null references public.centers (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 1 and 120),
  area_id text not null references public.areas (id),
  address text check (address is null or char_length(btrim(address)) > 0),
  opening_information text,
  sort_order integer not null default 0,
  verified_on date,
  status text not null default 'draft' check (status in ('draft', 'published', 'unlisted')),
  is_demo boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.teachers (
  id text primary key default gen_random_uuid()::text,
  name text not null check (char_length(btrim(name)) between 1 and 120),
  main_subject_id text not null references public.subjects (id),
  about text check (about is null or char_length(btrim(about)) > 0),
  photo_path text,
  -- The sign-in account of this teacher, set when the teacher claims the profile
  -- (Teacher Management Portal, later). Null for teachers Thanawia entered.
  account_id uuid unique references auth.users (id) on delete set null,
  status text not null default 'draft' check (status in ('draft', 'published', 'unlisted')),
  is_demo boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- A teacher can work at several centers. This is the assignment: a teacher may
-- have offerings at a center's branch only while the assignment is active.
create table public.teacher_center_affiliations (
  teacher_id text not null references public.teachers (id) on delete cascade,
  center_id text not null references public.centers (id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'active', 'ended')),
  requested_by uuid references auth.users (id) on delete set null,
  decided_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  decided_at timestamptz,
  primary key (teacher_id, center_id)
);

-- ---------------------------------------------------------------------------
-- 3. Offerings (what a teacher teaches where), grades, weekly schedule
-- ---------------------------------------------------------------------------

create table public.offerings (
  id text primary key default gen_random_uuid()::text,
  teacher_id text not null references public.teachers (id) on delete cascade,
  -- null = online
  branch_id text references public.branches (id) on delete cascade,
  subject_id text not null references public.subjects (id),
  group_label text check (group_label is null or char_length(btrim(group_label)) > 0),
  -- Money is whole piasters (1 EGP = 100), never a float.
  price_piasters integer check (price_piasters is null or price_piasters >= 0),
  price_unit text check (price_unit is null or price_unit in ('per_session', 'per_month')),
  price_verified_on date,
  verified_on date,
  center_handles_inquiries boolean not null default false,
  status text not null default 'draft' check (status in ('draft', 'published', 'unlisted')),
  is_demo boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  -- A price is complete or absent: amount, unit and its verification date go together.
  constraint offerings_price_complete check (
    (price_piasters is null) = (price_unit is null)
    and (price_piasters is null) = (price_verified_on is null)
  ),
  -- Online offerings have no center to handle inquiries (T-6).
  constraint offerings_online_has_no_center check (
    branch_id is not null or not center_handles_inquiries
  )
);

create table public.offering_grades (
  offering_id text not null references public.offerings (id) on delete cascade,
  grade_id text not null references public.grades (id),
  primary key (offering_id, grade_id)
);

create table public.schedule_slots (
  id uuid primary key default gen_random_uuid(),
  offering_id text not null references public.offerings (id) on delete cascade,
  day text not null check (day in
    ('saturday', 'sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday')),
  start_time time not null,
  end_time time not null,
  valid_from date,
  valid_until date,
  constraint schedule_slots_ends_after_start check (end_time > start_time),
  constraint schedule_slots_valid_range check (
    valid_from is null or valid_until is null or valid_until >= valid_from
  )
);

-- Phone numbers, one row per number, owned by exactly one teacher, center or
-- branch. Shown to the public only for published, non-demo owners.
create table public.contact_channels (
  id uuid primary key default gen_random_uuid(),
  teacher_id text references public.teachers (id) on delete cascade,
  center_id text references public.centers (id) on delete cascade,
  branch_id text references public.branches (id) on delete cascade,
  kind text not null check (kind in ('call', 'whatsapp')),
  phone_number text not null check (phone_number ~ '^\+[1-9][0-9]{7,14}$'),
  verified_on date not null,
  constraint contact_channels_one_owner check (
    num_nonnulls(teacher_id, center_id, branch_id) = 1
  )
);
create unique index contact_channels_teacher_kind on public.contact_channels (teacher_id, kind)
  where teacher_id is not null;
create unique index contact_channels_center_kind on public.contact_channels (center_id, kind)
  where center_id is not null;
create unique index contact_channels_branch_kind on public.contact_channels (branch_id, kind)
  where branch_id is not null;

create index branches_center_idx on public.branches (center_id);
create index branches_area_idx on public.branches (area_id);
create index teachers_subject_idx on public.teachers (main_subject_id);
create index affiliations_center_idx on public.teacher_center_affiliations (center_id);
create index offerings_teacher_idx on public.offerings (teacher_id);
create index offerings_branch_idx on public.offerings (branch_id);
create index offerings_subject_idx on public.offerings (subject_id);
create index offering_grades_grade_idx on public.offering_grades (grade_id);
create index schedule_slots_offering_idx on public.schedule_slots (offering_id);

create trigger centers_touch before update on public.centers
  for each row execute function public.touch_updated_at();
create trigger branches_touch before update on public.branches
  for each row execute function public.touch_updated_at();
create trigger teachers_touch before update on public.teachers
  for each row execute function public.touch_updated_at();
create trigger offerings_touch before update on public.offerings
  for each row execute function public.touch_updated_at();

-- ---------------------------------------------------------------------------
-- 4. Integrity rules that cannot be a simple CHECK
-- ---------------------------------------------------------------------------

-- A published in-person offering needs an ACTIVE assignment of its teacher to the
-- center that owns the branch.
create function public.validate_offering()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  owner_center text;
begin
  if new.status = 'published' and new.branch_id is not null then
    select b.center_id into owner_center from public.branches b where b.id = new.branch_id;
    if not exists (
      select 1 from public.teacher_center_affiliations a
       where a.teacher_id = new.teacher_id
         and a.center_id = owner_center
         and a.status = 'active'
    ) then
      raise exception 'the teacher has no active assignment to this center'
        using errcode = '23514';
    end if;
  end if;
  return new;
end;
$$;

create trigger offerings_validate before insert or update on public.offerings
  for each row execute function public.validate_offering();

-- Never show an unverified schedule: slots need the offering's verification date.
create function public.validate_schedule_slot()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if not exists (
    select 1 from public.offerings o where o.id = new.offering_id and o.verified_on is not null
  ) then
    raise exception 'an offering with a schedule needs a verification date'
      using errcode = '23514';
  end if;
  return new;
end;
$$;

create trigger schedule_slots_validate before insert or update on public.schedule_slots
  for each row execute function public.validate_schedule_slot();

-- Demo listings never carry contact numbers.
create function public.validate_contact_channel()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  demo boolean;
begin
  select coalesce(
    (select t.is_demo from public.teachers t where t.id = new.teacher_id),
    (select c.is_demo from public.centers c where c.id = new.center_id),
    (select b.is_demo from public.branches b where b.id = new.branch_id)
  ) into demo;
  if demo then
    raise exception 'demo listings must not have contact channels' using errcode = '23514';
  end if;
  return new;
end;
$$;

create trigger contact_channels_validate before insert or update on public.contact_channels
  for each row execute function public.validate_contact_channel();

-- ---------------------------------------------------------------------------
-- 5. Roles for the future portals (read side now, writes through functions later)
-- ---------------------------------------------------------------------------

create table public.role_grants (
  id uuid primary key default gen_random_uuid(),
  account_id uuid not null references auth.users (id) on delete cascade,
  role text not null check (role in ('thanawia_admin', 'center_owner', 'center_staff', 'teacher')),
  center_id text references public.centers (id) on delete cascade,
  teacher_id text references public.teachers (id) on delete cascade,
  status text not null default 'active' check (status in ('active', 'revoked')),
  granted_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  revoked_at timestamptz,
  -- The scope matches the role: a center role names a center, a teacher role names
  -- a teacher, an administrator names neither.
  constraint role_grants_scope check (
    (role in ('center_owner', 'center_staff') and center_id is not null and teacher_id is null)
    or (role = 'teacher' and teacher_id is not null and center_id is null)
    or (role = 'thanawia_admin' and center_id is null and teacher_id is null)
  )
);
create unique index role_grants_unique_active on public.role_grants
  (account_id, role, coalesce(center_id, ''), coalesce(teacher_id, ''))
  where status = 'active';

-- Helper functions. SECURITY DEFINER so they can read role_grants, which a
-- student cannot; they answer only about the CALLER (auth.uid()).
create function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.role_grants g
     where g.account_id = auth.uid() and g.status = 'active' and g.role = 'thanawia_admin'
  )
$$;

create function public.is_center_member(p_center_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_admin() or exists (
    select 1 from public.role_grants g
     where g.account_id = auth.uid() and g.status = 'active'
       and g.role in ('center_owner', 'center_staff') and g.center_id = p_center_id
  )
$$;

create function public.is_teacher_account(p_teacher_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_admin() or exists (
    select 1 from public.role_grants g
     where g.account_id = auth.uid() and g.status = 'active'
       and g.role = 'teacher' and g.teacher_id = p_teacher_id
  )
$$;

revoke all on function public.is_admin() from public, anon;
revoke all on function public.is_center_member(text) from public, anon;
revoke all on function public.is_teacher_account(text) from public, anon;
grant execute on function public.is_admin() to authenticated;
grant execute on function public.is_center_member(text) to authenticated;
grant execute on function public.is_teacher_account(text) to authenticated;

-- ---------------------------------------------------------------------------
-- 6. Privileges and row level security
-- ---------------------------------------------------------------------------

alter table public.subjects enable row level security;
alter table public.track_subjects enable row level security;
alter table public.centers enable row level security;
alter table public.branches enable row level security;
alter table public.teachers enable row level security;
alter table public.teacher_center_affiliations enable row level security;
alter table public.offerings enable row level security;
alter table public.offering_grades enable row level security;
alter table public.schedule_slots enable row level security;
alter table public.contact_channels enable row level security;
alter table public.role_grants enable row level security;

-- Start from nothing (hosted Supabase may grant new tables to the API roles by
-- default), then give back read access only.
revoke all on public.subjects, public.track_subjects, public.centers, public.branches,
  public.teachers, public.teacher_center_affiliations, public.offerings,
  public.offering_grades, public.schedule_slots, public.contact_channels,
  public.role_grants from anon, authenticated;

grant select on public.subjects, public.track_subjects, public.centers, public.branches,
  public.teachers, public.teacher_center_affiliations, public.offerings,
  public.offering_grades, public.schedule_slots, public.contact_channels
  to anon, authenticated;
grant select on public.role_grants to authenticated;

-- Reference data: public.
create policy "subjects are public" on public.subjects
  for select to anon, authenticated using (true);
create policy "track subjects are public" on public.track_subjects
  for select to anon, authenticated using (true);

-- Centers.
create policy "published centers are public" on public.centers
  for select to anon, authenticated using (status = 'published');
create policy "center members read their center" on public.centers
  for select to authenticated using (public.is_center_member(id));

-- Branches: public only while the center is published too (the subquery is
-- itself filtered by the centers policies above).
create policy "published branches are public" on public.branches
  for select to anon, authenticated
  using (
    status = 'published'
    and exists (select 1 from public.centers c where c.id = center_id and c.status = 'published')
  );
create policy "center members read their branches" on public.branches
  for select to authenticated using (public.is_center_member(center_id));

-- Teachers.
create policy "published teachers are public" on public.teachers
  for select to anon, authenticated using (status = 'published');
create policy "teachers read their own record" on public.teachers
  for select to authenticated using (public.is_teacher_account(id));

-- Assignments: public when active and both sides are visible.
create policy "active assignments are public" on public.teacher_center_affiliations
  for select to anon, authenticated
  using (
    status = 'active'
    and exists (select 1 from public.teachers t where t.id = teacher_id and t.status = 'published')
    and exists (select 1 from public.centers c where c.id = center_id and c.status = 'published')
  );
create policy "members read their assignments" on public.teacher_center_affiliations
  for select to authenticated
  using (public.is_center_member(center_id) or public.is_teacher_account(teacher_id));

-- Offerings: published, with a published teacher, and (in person) a published
-- branch of a published center.
create policy "published offerings are public" on public.offerings
  for select to anon, authenticated
  using (
    status = 'published'
    and exists (select 1 from public.teachers t where t.id = teacher_id and t.status = 'published')
    and (
      branch_id is null
      or exists (select 1 from public.branches b where b.id = branch_id and b.status = 'published')
    )
  );
create policy "members read their offerings" on public.offerings
  for select to authenticated
  using (
    public.is_teacher_account(teacher_id)
    or (branch_id is not null and public.is_center_member(
      (select b.center_id from public.branches b where b.id = branch_id)))
  );

-- Grades and slots follow their offering (the subquery sees only offerings the
-- caller may see).
create policy "offering grades follow the offering" on public.offering_grades
  for select to anon, authenticated
  using (exists (select 1 from public.offerings o where o.id = offering_id));
create policy "schedule slots follow the offering" on public.schedule_slots
  for select to anon, authenticated
  using (exists (select 1 from public.offerings o where o.id = offering_id));

-- Contact channels: only for published, non-demo owners.
create policy "contacts of published listings are public" on public.contact_channels
  for select to anon, authenticated
  using (
    exists (select 1 from public.teachers t
             where t.id = teacher_id and t.status = 'published' and not t.is_demo)
    or exists (select 1 from public.centers c
                where c.id = center_id and c.status = 'published' and not c.is_demo)
    or exists (select 1 from public.branches b
                where b.id = branch_id and b.status = 'published' and not b.is_demo)
  );

-- Role grants: a person reads only their own grants; nobody writes from the API.
create policy "people read their own role grants" on public.role_grants
  for select to authenticated using (account_id = (select auth.uid()));

-- ---------------------------------------------------------------------------
-- 7. Photographs (Supabase Storage)
-- ---------------------------------------------------------------------------
-- Two public buckets (a listing's photograph is shown to everyone). Objects are
-- named "<center id>/<file>" or "<teacher id>/<file>". Reading needs no policy
-- (public bucket); WRITING is allowed only to people with the matching role.
-- Nothing in the app uploads yet: until the portals exist, an administrator
-- uploads from the dashboard (the dashboard bypasses these policies).

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  ('teacher-photos', 'teacher-photos', true, 2097152,
   array['image/jpeg', 'image/png', 'image/webp']),
  ('center-photos', 'center-photos', true, 2097152,
   array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do nothing;

create policy "center members upload their center photos" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'center-photos'
    and public.is_center_member((storage.foldername(name))[1])
  );
create policy "center members replace their center photos" on storage.objects
  for update to authenticated
  using (
    bucket_id = 'center-photos'
    and public.is_center_member((storage.foldername(name))[1])
  );
create policy "center members delete their center photos" on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'center-photos'
    and public.is_center_member((storage.foldername(name))[1])
  );
create policy "teachers upload their photo" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'teacher-photos'
    and public.is_teacher_account((storage.foldername(name))[1])
  );
create policy "teachers replace their photo" on storage.objects
  for update to authenticated
  using (
    bucket_id = 'teacher-photos'
    and public.is_teacher_account((storage.foldername(name))[1])
  );
create policy "teachers delete their photo" on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'teacher-photos'
    and public.is_teacher_account((storage.foldername(name))[1])
  );

commit;
