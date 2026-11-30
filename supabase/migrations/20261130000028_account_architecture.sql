-- Thanawia: an account is a person, not a student (pre-launch refinement,
-- owner's instruction of 30 Nov 2026).
--
-- BEFORE: handle_new_user() created a student profile for EVERY new Auth
-- account and failed the sign-up without student metadata. Center owners,
-- staff, teachers and administrators therefore had to register as students,
-- and an account could not be created in Supabase Authentication directly.
--
-- AFTER
-- * public.account_profiles: one minimal profile per account (full name,
--   phone), created with the account. No role, no school data.
-- * public.student_profiles is created only for a student: an explicit student
--   sign-up (metadata account_kind = 'student', WhatsApp number required) or,
--   for compatibility with existing tests and earlier builds, the previous
--   student metadata shape; or later by complete_student_onboarding() for a
--   signed-in account that chooses to become a student. Every rule of the
--   previous sign-up stays (names, date of birth, area, system, grade, track,
--   active catalog choices), now checked only when those details change.
-- * An account with no metadata (Supabase dashboard, dashboard activation) gets
--   only its account profile: no student profile, no role.
-- * Roles still come only from role_grants, written by the audited invitation
--   and administrator functions. Auth metadata is never read for
--   authorization; it is cleared after the profiles are written.
-- * student_profiles.status: active (a student), review (created by the old
--   sign-up for an account that holds a role and has no student activity:
--   kept, not deleted, excluded from student counts until reviewed), retired
--   (reviewed: not a student; kept). Only an active profile can register or
--   book. An administrator decides review profiles (audited); the account's
--   owner can also confirm it by completing student onboarding.
-- * Student counts (student_account_ids) count active student profiles.
-- * Account IDs, passwords, sessions, MFA factors, role grants, affiliations,
--   registrations, bookings and history are untouched.
--
-- Non-destructive: new table and columns, replaced functions, a status update
-- on existing profiles. Undo (development only): restore handle_new_user and
-- validate_student_profile of migration 3, drop the new objects.

begin;

-- ---------------------------------------------------------------------------
-- 1. Phone numbers
-- ---------------------------------------------------------------------------
-- "+20 10 1234 5678", "01012345678", "00201012345678" -> "+201012345678".
-- Null when empty; the caller's check refuses anything that is not E.164.
create function public.normalize_phone(p_phone text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case
    when v = '' then null
    when v ~ '^01[0-9]{9}$' then '+20' || substr(v, 2)
    when v ~ '^00[1-9]' then '+' || substr(v, 3)
    when v ~ '^20[0-9]{10}$' then '+' || v
    else v end
  from (select regexp_replace(coalesce(p_phone, ''), '[\s().-]', '', 'g') as v) x
$$;
grant execute on function public.normalize_phone(text) to anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2. The account profile
-- ---------------------------------------------------------------------------
create table public.account_profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  full_name text check (full_name is null or char_length(btrim(full_name)) between 2 and 120),
  phone text check (phone is null or phone ~ '^\+[1-9][0-9]{7,14}$'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.account_profiles enable row level security;
revoke all on public.account_profiles from anon, authenticated;
grant select on public.account_profiles to authenticated;
grant update (full_name, phone) on public.account_profiles to authenticated;
create policy "people read their own account profile" on public.account_profiles
  for select to authenticated
  using (id = (select auth.uid()) and (select public.is_active_account()));
create policy "people update their own account profile" on public.account_profiles
  for update to authenticated
  using (id = (select auth.uid()) and (select public.is_active_account()))
  with check (id = (select auth.uid()) and (select public.is_active_account()));

create function public.normalize_account_profile()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.full_name := nullif(btrim(regexp_replace(coalesce(new.full_name, ''), '\s+', ' ', 'g')), '');
  new.phone := public.normalize_phone(new.phone);
  new.updated_at := now();
  return new;
end;
$$;
revoke all on function public.normalize_account_profile() from public, anon, authenticated;
create trigger account_profiles_normalize before insert or update on public.account_profiles
  for each row execute function public.normalize_account_profile();

-- Every existing account gets one (its student name where there is one).
insert into public.account_profiles (id, full_name)
select u.id, nullif(btrim(concat_ws(' ', p.first_name, p.second_name, p.last_name)), '')
  from auth.users u left join public.student_profiles p on p.id = u.id
on conflict (id) do nothing;

-- ---------------------------------------------------------------------------
-- 3. Student profiles: WhatsApp number and status
-- ---------------------------------------------------------------------------
alter table public.student_profiles
  add column whatsapp_number text check (whatsapp_number is null or whatsapp_number ~ '^\+[1-9][0-9]{7,14}$'),
  add column status text not null default 'active' check (status in ('active', 'review', 'retired')),
  add column status_changed_at timestamptz,
  add column status_changed_by uuid;
grant update (whatsapp_number) on public.student_profiles to authenticated;

-- The previous rules, now checked when a student detail changes (a status or
-- WhatsApp change does not re-check the age of a profile made years ago).
create or replace function public.validate_student_profile()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  has_tracks boolean;
begin
  new.whatsapp_number := public.normalize_phone(new.whatsapp_number);
  if tg_op = 'UPDATE'
     and (new.first_name, new.second_name, new.last_name, new.date_of_birth,
          new.area_id, new.system_id, new.grade_id, new.track_id)
         is not distinct from
         (old.first_name, old.second_name, old.last_name, old.date_of_birth,
          old.area_id, old.system_id, old.grade_id, old.track_id) then
    new.updated_at = now();
    return new;
  end if;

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

-- Profiles the old sign-up created for accounts that hold (or held) a role
-- and have never registered or booked: kept, marked for review.
update public.student_profiles p
   set status = 'review', status_changed_at = now()
 where exists (select 1 from public.role_grants g where g.account_id = p.id)
   and not exists (select 1 from public.registrations r where r.student_id = p.id)
   and not exists (select 1 from public.bookings b where b.student_id = p.id);

-- ---------------------------------------------------------------------------
-- 4. Account creation
-- ---------------------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  m jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
  v_kind text := nullif(m ->> 'account_kind', '');
  v_student boolean;
begin
  -- A student only when the sign-up says so (the student app), or when it
  -- carries the previous student shape (earlier builds and tests).
  v_student := v_kind = 'student'
    or (v_kind is null and m ? 'date_of_birth' and m ? 'grade_id' and m ? 'system_id');

  insert into public.account_profiles (id, full_name, phone)
  values (new.id,
          coalesce(nullif(btrim(m ->> 'full_name'), ''),
                   nullif(btrim(concat_ws(' ', m ->> 'first_name', m ->> 'second_name', m ->> 'last_name')), '')),
          nullif(btrim(coalesce(m ->> 'phone', m ->> 'whatsapp_number', '')), ''));

  if v_student then
    if v_kind = 'student' and public.normalize_phone(m ->> 'whatsapp_number') is null then
      raise exception 'whatsapp_number is required' using errcode = '23514';
    end if;
    insert into public.student_profiles (
      id, first_name, second_name, last_name, date_of_birth,
      area_id, system_id, grade_id, track_id, whatsapp_number, status
    ) values (
      new.id,
      m ->> 'first_name',
      m ->> 'second_name',
      m ->> 'last_name',
      (m ->> 'date_of_birth')::date,
      m ->> 'area_id',
      m ->> 'system_id',
      m ->> 'grade_id',
      nullif(m ->> 'track_id', ''),
      nullif(m ->> 'whatsapp_number', ''),
      'active'
    );
  end if;

  -- The details now live in the profiles; the editable metadata keeps none.
  update auth.users
     set raw_user_meta_data = coalesce(raw_user_meta_data, '{}'::jsonb)
       - 'first_name' - 'second_name' - 'last_name' - 'date_of_birth'
       - 'area_id' - 'system_id' - 'grade_id' - 'track_id'
       - 'whatsapp_number' - 'phone' - 'full_name' - 'account_kind'
   where id = new.id;
  return new;
end;
$$;
revoke all on function public.handle_new_user() from public, anon, authenticated;

-- A signed-in account becomes a student (or confirms a profile under review)
-- with the same rules as the student sign-up.
create function public.complete_student_onboarding(
  p_first_name text,
  p_second_name text,
  p_last_name text,
  p_date_of_birth date,
  p_whatsapp_number text,
  p_area_id text,
  p_system_id text,
  p_grade_id text,
  p_track_id text default null
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  v_status text;
  v_phone text := public.normalize_phone(p_whatsapp_number);
begin
  if me is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;
  if not public.is_active_account() then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_found');
  end if;
  if v_phone is null or v_phone !~ '^\+[1-9][0-9]{7,14}$' then
    return jsonb_build_object('outcome', 'refused', 'reason', 'invalid_whatsapp');
  end if;
  select p.status into v_status from public.student_profiles p where p.id = me for update;
  if v_status = 'active' then
    return jsonb_build_object('outcome', 'refused', 'reason', 'already_student');
  end if;
  begin
    if v_status is null then
      insert into public.student_profiles (id, first_name, second_name, last_name, date_of_birth,
                                           area_id, system_id, grade_id, track_id, whatsapp_number,
                                           status, status_changed_at, status_changed_by)
      values (me, btrim(p_first_name), btrim(p_second_name), btrim(p_last_name), p_date_of_birth,
              p_area_id, p_system_id, p_grade_id, nullif(p_track_id, ''), v_phone,
              'active', now(), me);
    else
      update public.student_profiles p
         set first_name = btrim(p_first_name), second_name = btrim(p_second_name),
             last_name = btrim(p_last_name), date_of_birth = p_date_of_birth,
             area_id = p_area_id, system_id = p_system_id, grade_id = p_grade_id,
             track_id = nullif(p_track_id, ''), whatsapp_number = v_phone,
             status = 'active', status_changed_at = now(), status_changed_by = me
       where p.id = me;
    end if;
  exception when check_violation or not_null_violation or foreign_key_violation then
    return jsonb_build_object('outcome', 'refused', 'reason', 'invalid_profile', 'detail', sqlerrm);
  end;
  update public.account_profiles a
     set full_name = coalesce(a.full_name, concat_ws(' ', btrim(p_first_name), btrim(p_second_name), btrim(p_last_name)))
   where a.id = me;
  return jsonb_build_object('outcome', 'student');
end;
$$;
revoke all on function public.complete_student_onboarding(text, text, text, date, text, text, text, text, text)
  from public, anon;
grant execute on function public.complete_student_onboarding(text, text, text, date, text, text, text, text, text)
  to authenticated;

-- ---------------------------------------------------------------------------
-- 5. Only an active student registers or books
-- ---------------------------------------------------------------------------
create function public.require_active_student()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not exists (select 1 from public.student_profiles p
                  where p.id = new.student_id and p.status = 'active') then
    raise exception 'a student profile is required' using errcode = '23514';
  end if;
  return new;
end;
$$;
revoke all on function public.require_active_student() from public, anon, authenticated;
create trigger registrations_require_student before insert on public.registrations
  for each row execute function public.require_active_student();
create trigger bookings_require_student before insert on public.bookings
  for each row execute function public.require_active_student();

-- ---------------------------------------------------------------------------
-- 6. Student counts and the review of old profiles
-- ---------------------------------------------------------------------------
create or replace function public.student_account_ids()
returns table (account_id uuid)
language sql
stable
security definer
set search_path = ''
as $$
  select p.id from public.student_profiles p where p.status = 'active'
$$;
revoke all on function public.student_account_ids() from public, anon, authenticated;

-- Profiles waiting for a decision, with what an administrator needs to decide.
create function public.admin_profile_reviews()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  return jsonb_build_object('outcome', 'reviews', 'rows', coalesce((
    select jsonb_agg(jsonb_build_object(
             'account_id', p.id,
             'email', u.email,
             'name', concat_ws(' ', p.first_name, p.last_name),
             'status', p.status,
             'roles', (select coalesce(jsonb_agg(distinct g2.role), '[]'::jsonb) from public.role_grants g2
                        where g2.account_id = p.id and g2.status = 'active'),
             'registrations', (select count(*) from public.registrations r where r.student_id = p.id),
             'bookings', (select count(*) from public.bookings b where b.student_id = p.id),
             'created_at', p.created_at) order by p.created_at)
      from public.student_profiles p join auth.users u on u.id = p.id
     where p.status in ('review', 'retired')), '[]'::jsonb));
end;
$$;

-- 'student': the person is a student (active). 'not_student': kept but not a
-- student (retired). Nothing is deleted. Audited with a reason.
create function public.admin_resolve_profile_review(p_account uuid, p_decision text, p_reason text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  v_status text;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if p_decision not in ('student', 'not_student') then
    return jsonb_build_object('reason', 'invalid_decision');
  end if;
  if char_length(btrim(coalesce(p_reason, ''))) < 3 then
    return jsonb_build_object('reason', 'reason_required');
  end if;
  select p.status into v_status from public.student_profiles p where p.id = p_account for update;
  if v_status is null then return jsonb_build_object('reason', 'not_found'); end if;
  if v_status = 'active' then return jsonb_build_object('reason', 'not_under_review'); end if;
  update public.student_profiles p
     set status = case p_decision when 'student' then 'active' else 'retired' end,
         status_changed_at = now(), status_changed_by = auth.uid()
   where p.id = p_account;
  perform public.admin_audit('review_profile', 'student_profile', p_account::text, null, p_reason,
                             jsonb_build_object('from', v_status, 'decision', p_decision));
  return jsonb_build_object('outcome', 'saved');
end;
$$;

revoke all on function public.admin_profile_reviews() from public, anon;
revoke all on function public.admin_resolve_profile_review(uuid, text, text) from public, anon;
grant execute on function public.admin_profile_reviews() to authenticated;
grant execute on function public.admin_resolve_profile_review(uuid, text, text) to authenticated;

commit;
