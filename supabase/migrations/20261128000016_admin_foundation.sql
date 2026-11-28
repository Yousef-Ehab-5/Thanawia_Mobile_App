-- Thanawia: the foundation of the Admin Dashboard (Phase 6).
--
-- WHAT THIS CHANGES
-- * Administrator levels. An active `thanawia_admin` grant now carries an
--   `admin_level`: `owner` (platform owner: manages administrators, takes the
--   exceptional actions) or `staff` (runs routine operations). Grants are made
--   only through invitations (below) or, for the very first platform owner, by
--   the bootstrap script in supabase/dev/ (development) run in the SQL editor.
-- * Two-step verification. Every admin function (migration 17) refuses a
--   session that is not at assurance level `aal2` (Supabase Auth MFA, TOTP),
--   so a stolen password alone opens nothing. `admin_gate()` is the one check.
-- * No administrator bypass in the role checks. Until now is_center_member,
--   is_center_owner and is_teacher_account answered true for any administrator,
--   so an administrator could take any center's booking decisions. They now
--   answer only for the center's own members and the teacher's own account;
--   administrators act through the audited admin functions instead.
-- * Suspension. An account with a suspension in force (`account_suspensions`,
--   lifted ones kept as history) loses every role at once (the role checks
--   above exclude it); its Auth account is banned and its refresh tokens are
--   revoked, so it cannot sign in or refresh. An access token
--   already issued stays valid for the student's own calls until it expires
--   (at most one hour).
-- * The audit log is append-only: no update or delete, except that deleting an
--   account clears the actor (the existing rule of migration 4). It gains a
--   reason and an outcome.
-- * Centers and teachers gain a verification status (pending, verified,
--   rejected) and suspension fields. Existing rows are `pending`: nobody has
--   verified them.
-- * Catalog lists gain `active`. A deactivated item stays valid where it is
--   already used and is refused for new uses (sign-up, profile changes, new
--   classes, branches and grades of classes).
-- * Administrators (at aal2) may upload center and teacher photos.
-- * Role invitations for center owners, teachers and administrator staff, on
--   the design of staff invitations (migration 14): one-time 7-day codes,
--   stored hashed, for the invited confirmed email only, revocable, audited.
--   `accept_invitation(code)` accepts a staff or a role invitation;
--   accept_staff_invitation keeps working as before.

begin;

-- ---------------------------------------------------------------------------
-- Administrator levels, suspension, the role checks
-- ---------------------------------------------------------------------------
alter table public.role_grants
  add column admin_level text check (admin_level is null or admin_level in ('owner', 'staff'));
alter table public.role_grants
  add constraint role_grants_admin_level check ((role = 'thanawia_admin') = (admin_level is not null));

create table public.account_suspensions (
  id uuid primary key default gen_random_uuid(),
  account_id uuid not null references auth.users (id) on delete cascade,
  suspended_at timestamptz not null default now(),
  -- Who suspended and who lifted it (kept even if those accounts are deleted).
  suspended_by uuid,
  reason text not null check (char_length(btrim(reason)) between 3 and 500),
  lifted_at timestamptz,
  lifted_by uuid,
  lift_reason text check (lift_reason is null or char_length(lift_reason) <= 500)
);
-- One suspension in force per account; lifted ones stay as history.
create unique index account_suspensions_one_active on public.account_suspensions (account_id)
  where lifted_at is null;
alter table public.account_suspensions enable row level security;
revoke all on public.account_suspensions from public, anon, authenticated;

create function public.is_suspended(p_account uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.account_suspensions s
                  where s.account_id = p_account and s.lifted_at is null)
$$;
revoke all on function public.is_suspended(uuid) from public, anon, authenticated;

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.role_grants g
     where g.account_id = auth.uid() and g.status = 'active' and g.role = 'thanawia_admin'
  ) and not public.is_suspended(auth.uid())
$$;

create function public.is_platform_owner()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.role_grants g
     where g.account_id = auth.uid() and g.status = 'active' and g.role = 'thanawia_admin'
       and g.admin_level = 'owner'
  ) and not public.is_suspended(auth.uid())
$$;

create or replace function public.is_center_member(p_center_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.role_grants g
     where g.account_id = auth.uid() and g.status = 'active'
       and g.role in ('center_owner', 'center_staff') and g.center_id = p_center_id
  ) and not public.is_suspended(auth.uid())
$$;

create or replace function public.is_center_owner(p_center_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.role_grants g
     where g.account_id = auth.uid() and g.status = 'active'
       and g.role = 'center_owner' and g.center_id = p_center_id
  ) and not public.is_suspended(auth.uid())
$$;

create or replace function public.is_teacher_account(p_teacher_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.role_grants g
     where g.account_id = auth.uid() and g.status = 'active'
       and g.role = 'teacher' and g.teacher_id = p_teacher_id
  ) and not public.is_suspended(auth.uid())
$$;

-- The one check of every admin function: null when allowed, else the reason.
-- Every admin function needs two-step verification (aal2); some are for
-- platform owners only.
create function public.admin_gate(p_owner_only boolean default false)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not public.is_admin() then
    return 'not_found';
  end if;
  if coalesce(auth.jwt() ->> 'aal', 'aal1') <> 'aal2' then
    return 'mfa_required';
  end if;
  if p_owner_only and not public.is_platform_owner() then
    return 'owner_only';
  end if;
  return null;
end;
$$;
revoke all on function public.is_platform_owner() from public, anon;
revoke all on function public.admin_gate(boolean) from public, anon, authenticated;
grant execute on function public.is_platform_owner() to authenticated;

-- ---------------------------------------------------------------------------
-- The audit log: append-only, with a reason and an outcome
-- ---------------------------------------------------------------------------
alter table public.audit_log add column reason text check (reason is null or char_length(reason) <= 500);
alter table public.audit_log add column outcome text not null default 'done'
  check (outcome in ('done', 'refused'));

create function public.audit_log_append_only()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  -- Deleting an account clears the actor (on delete set null); nothing else.
  if tg_op = 'UPDATE' and old.actor is not null and new.actor is null
     and (new.id, new.at, new.center_id, new.action, new.entity, new.entity_id, new.details, new.reason, new.outcome)
         is not distinct from
         (old.id, old.at, old.center_id, old.action, old.entity, old.entity_id, old.details, old.reason, old.outcome) then
    return new;
  end if;
  raise exception 'the audit log is append-only' using errcode = '42501';
end;
$$;
create trigger audit_log_append_only
  before update or delete on public.audit_log
  for each row execute function public.audit_log_append_only();
revoke all on function public.audit_log_append_only() from public, anon, authenticated;

-- Writes an administrator's entry (never a password, token or code).
create function public.admin_audit(p_action text, p_entity text, p_entity_id text, p_center_id text,
                                   p_reason text, p_details jsonb)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.audit_log (actor, center_id, action, entity, entity_id, details, reason)
  values (auth.uid(), p_center_id, p_action, p_entity, p_entity_id,
          coalesce(p_details, '{}'::jsonb) || jsonb_build_object('by_admin', true),
          nullif(btrim(coalesce(p_reason, '')), ''))
$$;
revoke all on function public.admin_audit(text, text, text, text, text, jsonb) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Verification and suspension of centers and teachers
-- ---------------------------------------------------------------------------
alter table public.centers
  add column verification_status text not null default 'pending'
    check (verification_status in ('pending', 'verified', 'rejected')),
  add column verification_note text check (verification_note is null or char_length(verification_note) <= 500),
  add column verified_at timestamptz,
  add column verified_by uuid,
  add column suspended_at timestamptz,
  add column suspension_reason text check (suspension_reason is null or char_length(suspension_reason) <= 500),
  add column status_before_suspension text
    check (status_before_suspension is null or status_before_suspension in ('draft', 'published', 'unlisted'));
alter table public.teachers
  add column verification_status text not null default 'pending'
    check (verification_status in ('pending', 'verified', 'rejected')),
  add column verification_note text check (verification_note is null or char_length(verification_note) <= 500),
  add column verified_at timestamptz,
  add column verified_by uuid,
  add column suspended_at timestamptz,
  add column suspension_reason text check (suspension_reason is null or char_length(suspension_reason) <= 500),
  add column status_before_suspension text
    check (status_before_suspension is null or status_before_suspension in ('draft', 'published', 'unlisted'));

-- ---------------------------------------------------------------------------
-- Catalog lists: deactivate instead of delete
-- ---------------------------------------------------------------------------
alter table public.areas add column active boolean not null default true;
alter table public.education_systems add column active boolean not null default true;
alter table public.grades add column active boolean not null default true;
alter table public.academic_tracks add column active boolean not null default true;
alter table public.track_options add column active boolean not null default true;
alter table public.subjects add column active boolean not null default true;
alter table public.track_subjects add column active boolean not null default true;
alter table public.academic_years add column active boolean not null default true;

-- A deactivated item stays valid where it is used; new uses are refused.
create function public.refuse_inactive_choices()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  j jsonb := to_jsonb(new);
  o jsonb := case when tg_op = 'UPDATE' then to_jsonb(old) else '{}'::jsonb end;
  bad text;
begin
  select c.k into bad
    from (values ('area_id', 'areas'), ('system_id', 'education_systems'), ('grade_id', 'grades'),
                 ('track_id', 'academic_tracks'), ('subject_id', 'subjects')) as c(k, tbl)
   where j ? c.k and j ->> c.k is not null and (j ->> c.k) is distinct from (o ->> c.k)
     and case c.tbl
           when 'areas' then exists (select 1 from public.areas t where t.id = j ->> c.k and not t.active)
           when 'education_systems' then exists (select 1 from public.education_systems t where t.id = j ->> c.k and not t.active)
           when 'grades' then exists (select 1 from public.grades t where t.id = j ->> c.k and not t.active)
           when 'academic_tracks' then exists (select 1 from public.academic_tracks t where t.id = j ->> c.k and not t.active)
           else exists (select 1 from public.subjects t where t.id = j ->> c.k and not t.active)
         end
   limit 1;
  if bad is not null then
    raise exception '% is no longer offered', bad using errcode = '23514';
  end if;
  return new;
end;
$$;
revoke all on function public.refuse_inactive_choices() from public, anon, authenticated;
create trigger student_profiles_active_choices before insert or update on public.student_profiles
  for each row execute function public.refuse_inactive_choices();
create trigger offerings_active_choices before insert or update on public.offerings
  for each row execute function public.refuse_inactive_choices();
create trigger offering_grades_active_choices before insert or update on public.offering_grades
  for each row execute function public.refuse_inactive_choices();
create trigger branches_active_choices before insert or update on public.branches
  for each row execute function public.refuse_inactive_choices();

-- ---------------------------------------------------------------------------
-- Photos uploaded by administrators (two-step verified)
-- ---------------------------------------------------------------------------
create policy "administrators upload center and teacher photos" on storage.objects
  for insert to authenticated
  with check (
    bucket_id in ('center-photos', 'teacher-photos')
    and public.is_admin() and coalesce(auth.jwt() ->> 'aal', 'aal1') = 'aal2'
  );

-- ---------------------------------------------------------------------------
-- Role invitations: center owners, teachers, administrator staff
-- ---------------------------------------------------------------------------
create table public.role_invitations (
  id uuid primary key default gen_random_uuid(),
  role text not null check (role in ('center_owner', 'teacher', 'thanawia_admin')),
  center_id text references public.centers (id) on delete cascade,
  teacher_id text references public.teachers (id) on delete cascade,
  email text not null check (email = lower(btrim(email)) and email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$'
                             and length(email) <= 254),
  code_hash text not null unique,
  status text not null default 'pending' check (status in ('pending', 'accepted', 'revoked')),
  invited_by uuid references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null,
  accepted_by uuid references auth.users (id) on delete cascade,
  accepted_at timestamptz,
  revoked_at timestamptz,
  check (expires_at > created_at),
  constraint role_invitations_scope check (
    (role = 'center_owner' and center_id is not null and teacher_id is null)
    or (role = 'teacher' and teacher_id is not null and center_id is null)
    or (role = 'thanawia_admin' and center_id is null and teacher_id is null)
  )
);
create unique index role_invitations_one_pending on public.role_invitations
  (role, coalesce(center_id, ''), coalesce(teacher_id, ''), email) where status = 'pending';
alter table public.role_invitations enable row level security;
revoke all on public.role_invitations from public, anon, authenticated;

-- Accepts a staff invitation (migration 14) or a role invitation. Every code
-- that cannot be used gets the same answer, so a code reveals nothing.
create function public.accept_invitation(p_code text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_me uuid := auth.uid();
  v_email text;
  v_hash text := public.invitation_code_hash(p_code);
  v_staff public.staff_invitations%rowtype;
  v_inv public.role_invitations%rowtype;
  v_grant uuid;
  v_name text;
begin
  if v_me is null then
    return jsonb_build_object('reason', 'not_signed_in');
  end if;
  select lower(u.email) into v_email from auth.users u
   where u.id = v_me and u.email_confirmed_at is not null;
  if v_email is null or public.is_suspended(v_me) then
    return jsonb_build_object('reason', 'invalid_code');
  end if;

  select * into v_staff from public.staff_invitations i where i.code_hash = v_hash for update;
  if v_staff.id is not null then
    if v_staff.email <> v_email or v_staff.status <> 'pending' or v_staff.expires_at <= public.app_now() then
      return jsonb_build_object('reason', 'invalid_code');
    end if;
    update public.staff_invitations i
       set status = 'accepted', accepted_by = v_me, accepted_at = public.app_now()
     where i.id = v_staff.id;
    select c.name into v_name from public.centers c where c.id = v_staff.center_id;
    if exists (select 1 from public.role_grants g
                where g.account_id = v_me and g.center_id = v_staff.center_id and g.status = 'active'
                  and g.role in ('center_owner', 'center_staff')) then
      return jsonb_build_object('outcome', 'already_member', 'role', 'center_staff',
                                'center_id', v_staff.center_id, 'center_name', v_name);
    end if;
    insert into public.role_grants (account_id, role, center_id, granted_by)
    values (v_me, 'center_staff', v_staff.center_id, v_staff.invited_by)
    returning id into v_grant;
    perform public.audit(v_staff.center_id, 'accept', 'staff_invitation', v_staff.id::text,
                         jsonb_build_object('grant_id', v_grant));
    return jsonb_build_object('outcome', 'joined', 'role', 'center_staff',
                              'center_id', v_staff.center_id, 'center_name', v_name);
  end if;

  select * into v_inv from public.role_invitations i where i.code_hash = v_hash for update;
  if v_inv.id is null or v_inv.email <> v_email or v_inv.status <> 'pending'
     or v_inv.expires_at <= public.app_now() then
    return jsonb_build_object('reason', 'invalid_code');
  end if;

  if v_inv.role = 'teacher' then
    select t.name into v_name from public.teachers t where t.id = v_inv.teacher_id;
    -- One teacher record, one account: refused if another account holds it, or
    -- if this account is already another teacher.
    if exists (select 1 from public.role_grants g where g.role = 'teacher' and g.status = 'active'
                  and g.teacher_id = v_inv.teacher_id and g.account_id <> v_me)
       or exists (select 1 from public.role_grants g where g.role = 'teacher' and g.status = 'active'
                     and g.account_id = v_me and g.teacher_id <> v_inv.teacher_id) then
      return jsonb_build_object('reason', 'teacher_already_linked');
    end if;
  elsif v_inv.role = 'center_owner' then
    select c.name into v_name from public.centers c where c.id = v_inv.center_id;
  end if;

  update public.role_invitations i
     set status = 'accepted', accepted_by = v_me, accepted_at = public.app_now()
   where i.id = v_inv.id;

  if exists (select 1 from public.role_grants g
              where g.account_id = v_me and g.role = v_inv.role and g.status = 'active'
                and g.center_id is not distinct from v_inv.center_id
                and g.teacher_id is not distinct from v_inv.teacher_id) then
    return jsonb_build_object('outcome', 'already_member', 'role', v_inv.role,
                              'center_id', v_inv.center_id, 'teacher_id', v_inv.teacher_id,
                              'center_name', v_name, 'teacher_name', v_name);
  end if;
  insert into public.role_grants (account_id, role, center_id, teacher_id, admin_level, granted_by)
  values (v_me, v_inv.role, v_inv.center_id, v_inv.teacher_id,
          case when v_inv.role = 'thanawia_admin' then 'staff' end, v_inv.invited_by)
  returning id into v_grant;
  if v_inv.role = 'teacher' then
    update public.teachers t set account_id = v_me, updated_at = now()
     where t.id = v_inv.teacher_id and (t.account_id is null or t.account_id = v_me);
  end if;
  perform public.audit(v_inv.center_id, 'accept', 'role_invitation', v_inv.id::text,
                       jsonb_build_object('grant_id', v_grant, 'role', v_inv.role,
                                          'teacher_id', v_inv.teacher_id));
  return jsonb_build_object('outcome', 'joined', 'role', v_inv.role,
                            'center_id', v_inv.center_id, 'teacher_id', v_inv.teacher_id,
                            'center_name', v_name, 'teacher_name', v_name);
end;
$$;

-- The Center Dashboard's call keeps working, now for owner invitations too.
create or replace function public.accept_staff_invitation(p_code text)
returns jsonb
language sql
volatile
security definer
set search_path = ''
as $$
  select public.accept_invitation(p_code)
$$;

revoke all on function public.accept_invitation(text) from public, anon;
grant execute on function public.accept_invitation(text) to authenticated;

commit;
