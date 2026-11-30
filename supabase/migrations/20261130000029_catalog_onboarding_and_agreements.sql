-- Thanawia: real catalog onboarding, center agreements and the booking
-- safety gate, real/demo separation (pre-launch refinement, 30 Nov 2026).
--
-- CATALOG FIELDS
-- * centers: name_ar, logo_path (center-photos bucket, the center's folder),
--   business_email, website. teachers: name_ar. branches: latitude,
--   longitude, address_verified_on (set only by an administrator; cleared
--   when the address, area or position changes).
-- * teacher_subjects: the subjects Thanawia approved for a teacher (the main
--   subject is always one). Systems and grades are NOT stored per teacher:
--   they come from the teacher's classified classes (migration 21), where the
--   catalog already validates them.
-- * normalize_search_text(): lower case, Arabic letters unified (alef forms,
--   ta marbuta, alef maqsura), diacritics and tatweel removed, common titles
--   dropped; used to find a teacher who already exists before creating
--   another one (admin_find_similar_teachers).
--
-- CENTER AGREEMENTS AND THE BOOKING GATE
-- * center_agreements: the written agreement between a center and Thanawia,
--   recorded only by a platform owner (aal2) who holds the signed document,
--   with reference, signing date, effective dates, who recorded it, and
--   revocation with a reason. Audited. Nothing is recorded automatically.
-- * platform_flags.real_bookings_enabled: the overall production booking
--   gate, false, with NO function to change it (an owner decision taken
--   later in the SQL editor of the production project). An agreement alone
--   never opens real bookings.
-- * A real (non-demo) class takes bookings only if its center is verified,
--   not suspended, has an agreement in effect today, AND the platform gate is
--   open. Checked when bookings are switched on, when a booking is requested
--   and when one is confirmed. Demo classes keep working as before.
-- * center_booking_eligibility(center): what the Center Dashboard shows before
--   the owner tries to open bookings (each reason in words).
--
-- REAL AND DEMO NEVER MIX
-- * A class's teacher, branch and center, a branch's center, and an
--   assignment's teacher and center must all be demo or all be real.
-- * is_demo never changes after creation (centers, teachers, branches,
--   classes): real data cannot be re-labelled demo to pass the gate.
--
-- Non-destructive. Existing data checked before applying: no mixed records,
-- no real class open for bookings, no real booking.

begin;

-- ---------------------------------------------------------------------------
-- 1. Catalog fields
-- ---------------------------------------------------------------------------
alter table public.centers
  add column name_ar text check (name_ar is null or char_length(btrim(name_ar)) between 1 and 120),
  add column logo_path text,
  add column business_email text check (business_email is null
    or (business_email = lower(btrim(business_email)) and business_email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$')),
  add column website text check (website is null or website ~ '^https://[^\s]+$');
alter table public.teachers
  add column name_ar text check (name_ar is null or char_length(btrim(name_ar)) between 1 and 120);
alter table public.branches
  add column latitude numeric(9, 6) check (latitude is null or latitude between -90 and 90),
  add column longitude numeric(9, 6) check (longitude is null or longitude between -180 and 180),
  add column address_verified_on date,
  add constraint branches_position_whole check ((latitude is null) = (longitude is null));

create table public.teacher_subjects (
  teacher_id text not null references public.teachers (id) on delete cascade,
  subject_id text not null references public.subjects (id),
  primary key (teacher_id, subject_id)
);
create index teacher_subjects_subject on public.teacher_subjects (subject_id);
alter table public.teacher_subjects enable row level security;
revoke all on public.teacher_subjects from anon, authenticated;
grant select on public.teacher_subjects to anon, authenticated;
create policy "subjects of visible teachers are public" on public.teacher_subjects
  for select to anon, authenticated
  using (exists (select 1 from public.teachers t where t.id = teacher_id));
insert into public.teacher_subjects (teacher_id, subject_id)
select t.id, t.main_subject_id from public.teachers t
on conflict do nothing;

-- A changed address is no longer a verified address.
create function public.branch_address_verification()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if (new.address, new.area_id, new.latitude, new.longitude)
       is distinct from (old.address, old.area_id, old.latitude, old.longitude)
     and new.address_verified_on is not distinct from old.address_verified_on then
    new.address_verified_on := null;
  end if;
  return new;
end;
$$;
revoke all on function public.branch_address_verification() from public, anon, authenticated;
create trigger branches_address_verification before update on public.branches
  for each row execute function public.branch_address_verification();

create function public.normalize_search_text(p_text text)
returns text
language sql
immutable
set search_path = ''
as $$
  select btrim(regexp_replace(regexp_replace(
           translate(
             regexp_replace(lower(coalesce(p_text, '')), '[ً-ْـ]', '', 'g'),
             'أإآٱةى', 'ااااهي'),
           '^(mr|mrs|ms|miss|dr|prof|mister|أ|ا|استاذ|استاذه|مستر|مس|د|دكتور)[ ./]+', ''),
         '[\s./,-]+', ' ', 'g'))
$$;
grant execute on function public.normalize_search_text(text) to anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2. Real and demo never mix; the label never changes
-- ---------------------------------------------------------------------------
create function public.keep_demo_label()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.is_demo is distinct from old.is_demo then
    raise exception 'is_demo never changes after creation' using errcode = '23514';
  end if;
  return new;
end;
$$;
revoke all on function public.keep_demo_label() from public, anon, authenticated;
create trigger centers_keep_demo_label before update on public.centers
  for each row execute function public.keep_demo_label();
create trigger teachers_keep_demo_label before update on public.teachers
  for each row execute function public.keep_demo_label();
create trigger branches_keep_demo_label before update on public.branches
  for each row execute function public.keep_demo_label();
create trigger offerings_keep_demo_label before update on public.offerings
  for each row execute function public.keep_demo_label();

create function public.refuse_demo_mix()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_mixed boolean;
begin
  if tg_table_name = 'branches' then
    select c.is_demo <> new.is_demo into v_mixed from public.centers c where c.id = new.center_id;
  elsif tg_table_name = 'offerings' then
    select (t.is_demo <> new.is_demo)
           or coalesce((select c.is_demo <> new.is_demo from public.branches b
                          join public.centers c on c.id = b.center_id where b.id = new.branch_id), false)
      into v_mixed
      from public.teachers t where t.id = new.teacher_id;
  else
    select t.is_demo <> c.is_demo into v_mixed
      from public.teachers t, public.centers c where t.id = new.teacher_id and c.id = new.center_id;
  end if;
  if coalesce(v_mixed, false) then
    raise exception 'demo and real records cannot be combined' using errcode = '23514';
  end if;
  return new;
end;
$$;
revoke all on function public.refuse_demo_mix() from public, anon, authenticated;
create trigger branches_refuse_demo_mix before insert or update of center_id on public.branches
  for each row execute function public.refuse_demo_mix();
create trigger offerings_refuse_demo_mix before insert or update of teacher_id, branch_id on public.offerings
  for each row execute function public.refuse_demo_mix();
create trigger affiliations_refuse_demo_mix before insert or update of teacher_id, center_id
  on public.teacher_center_affiliations
  for each row execute function public.refuse_demo_mix();

-- ---------------------------------------------------------------------------
-- 3. Agreements and the platform gate
-- ---------------------------------------------------------------------------
create table public.center_agreements (
  id uuid primary key default gen_random_uuid(),
  center_id text not null references public.centers (id) on delete cascade,
  reference text not null check (char_length(btrim(reference)) between 2 and 100),
  signed_on date not null,
  effective_from date not null,
  effective_until date,
  status text not null default 'active' check (status in ('active', 'revoked')),
  recorded_by uuid not null,
  recorded_at timestamptz not null default now(),
  revoked_by uuid,
  revoked_at timestamptz,
  revoke_reason text check (revoke_reason is null or char_length(btrim(revoke_reason)) between 3 and 500),
  check (effective_from >= signed_on),
  check (effective_until is null or effective_until >= effective_from),
  check ((status = 'revoked') = (revoked_at is not null))
);
create unique index center_agreements_one_active on public.center_agreements (center_id)
  where status = 'active';
alter table public.center_agreements enable row level security;
-- No policy, no client privilege: read through the functions below.
revoke all on public.center_agreements from public, anon, authenticated;

create table public.platform_flags (
  id boolean primary key default true check (id),
  real_bookings_enabled boolean not null default false,
  changed_at timestamptz not null default now(),
  note text
);
insert into public.platform_flags (id, real_bookings_enabled, note)
values (true, false, 'Real bookings stay closed until the owner opens them on the production project.');
alter table public.platform_flags enable row level security;
revoke all on public.platform_flags from public, anon, authenticated;

-- Why a center's real classes cannot take bookings today (empty: they can).
-- Demo centers: never blocked by this (fictional, labelled, no real money).
create function public.booking_block_reasons(p_center_id text)
returns text[]
language sql
stable
security definer
set search_path = ''
as $$
  select case when c.is_demo then array[]::text[] else array_remove(array[
    case when c.verification_status <> 'verified' then 'center_not_verified' end,
    case when c.suspended_at is not null then 'center_suspended' end,
    case when not exists (select 1 from public.center_agreements a
                           where a.center_id = c.id and a.status = 'active'
                             and a.effective_from <= public.cairo_today(public.app_now())
                             and (a.effective_until is null or a.effective_until >= public.cairo_today(public.app_now())))
         then 'no_agreement_in_effect' end,
    case when not coalesce((select f.real_bookings_enabled from public.platform_flags f), false)
         then 'real_bookings_not_open' end], null) end
    from public.centers c where c.id = p_center_id
$$;
revoke all on function public.booking_block_reasons(text) from public, anon, authenticated;

-- Switching bookings on for a real class needs every condition; the active
-- agreement's reference is copied onto the class (the previous rule that a
-- real class names an agreement is kept).
create or replace function public.validate_group_booking_settings()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_demo boolean;
  v_center text;
  v_reasons text[];
begin
  select o.is_demo, public.offering_center(o.id) into v_demo, v_center
    from public.offerings o where o.id = new.offering_id;
  if new.bookings_enabled and not coalesce(v_demo, false) then
    v_reasons := coalesce(public.booking_block_reasons(v_center), array['no_center']);
    if cardinality(v_reasons) > 0 then
      raise exception 'a real group can take bookings only with a written center agreement (%)',
        array_to_string(v_reasons, ', ') using errcode = '23514';
    end if;
    select a.reference into new.agreement_reference from public.center_agreements a
     where a.center_id = v_center and a.status = 'active';
  end if;
  if new.bookings_enabled and not coalesce(v_demo, false)
     and nullif(btrim(coalesce(new.agreement_reference, '')), '') is null then
    raise exception 'a real group can take bookings only with a written center agreement'
      using errcode = '23514';
  end if;
  return new;
end;
$$;

-- Requests and confirmations in real classes are checked again at that moment
-- (an agreement can end, the gate can close).
create function public.refuse_unauthorized_real_booking()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_demo boolean;
  v_center text;
begin
  if tg_op = 'UPDATE' and not (new.status = 'confirmed' and old.status is distinct from 'confirmed') then
    return new;
  end if;
  select o.is_demo, public.offering_center(o.id) into v_demo, v_center
    from public.booking_periods p join public.offerings o on o.id = p.offering_id
   where p.id = new.period_id;
  if not coalesce(v_demo, false) and cardinality(coalesce(public.booking_block_reasons(v_center), array['no_center'])) > 0 then
    raise exception 'bookings for this class are not authorized' using errcode = '23514';
  end if;
  return new;
end;
$$;
revoke all on function public.refuse_unauthorized_real_booking() from public, anon, authenticated;
create trigger bookings_refuse_unauthorized_real before insert or update of status on public.bookings
  for each row execute function public.refuse_unauthorized_real_booking();

-- For the Center Dashboard (members of the center).
create function public.center_booking_eligibility(p_center_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_reasons text[];
  v_demo boolean;
  a public.center_agreements;
begin
  if auth.uid() is null or not public.is_center_member(p_center_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  select c.is_demo into v_demo from public.centers c where c.id = p_center_id;
  v_reasons := public.booking_block_reasons(p_center_id);
  select * into a from public.center_agreements x where x.center_id = p_center_id and x.status = 'active';
  return jsonb_build_object('outcome', 'eligibility', 'demo', v_demo,
                            'eligible', cardinality(v_reasons) = 0, 'reasons', to_jsonb(v_reasons),
                            'agreement', case when a.id is null then null else jsonb_build_object(
                              'reference', a.reference, 'signed_on', a.signed_on,
                              'effective_from', a.effective_from, 'effective_until', a.effective_until) end);
end;
$$;

-- Administrators: the agreements of a center, its eligibility, its business
-- details and its branches' positions and address checks.
create function public.admin_center_agreements(p_center_id text)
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
  if not exists (select 1 from public.centers c where c.id = p_center_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  return jsonb_build_object('outcome', 'agreements',
    'demo', (select c.is_demo from public.centers c where c.id = p_center_id),
    'reasons', to_jsonb(public.booking_block_reasons(p_center_id)),
    'real_bookings_open', coalesce((select f.real_bookings_enabled from public.platform_flags f), false),
    'details', (select jsonb_build_object('name_ar', c.name_ar, 'business_email', c.business_email,
                                          'website', c.website, 'logo_path', c.logo_path)
                  from public.centers c where c.id = p_center_id),
    'branches', coalesce((select jsonb_agg(jsonb_build_object(
        'id', b.id, 'name', b.name, 'address', b.address, 'latitude', b.latitude,
        'longitude', b.longitude, 'address_verified_on', b.address_verified_on) order by b.sort_order, b.name)
      from public.branches b where b.center_id = p_center_id), '[]'::jsonb),
    'rows', coalesce((select jsonb_agg(jsonb_build_object(
        'id', a.id, 'reference', a.reference, 'signed_on', a.signed_on,
        'effective_from', a.effective_from, 'effective_until', a.effective_until,
        'status', case when a.status = 'active' and a.effective_until < public.cairo_today(public.app_now())
                       then 'expired' else a.status end,
        'recorded_by', (select u.email from auth.users u where u.id = a.recorded_by),
        'recorded_at', a.recorded_at,
        'revoked_by', (select u.email from auth.users u where u.id = a.revoked_by),
        'revoked_at', a.revoked_at, 'revoke_reason', a.revoke_reason) order by a.recorded_at desc)
      from public.center_agreements a where a.center_id = p_center_id), '[]'::jsonb));
end;
$$;

-- A platform owner records a signed agreement they hold. Audited, with the
-- owner's statement as the reason.
create function public.admin_record_agreement(
  p_center_id text, p_reference text, p_signed_on date, p_effective_from date,
  p_effective_until date, p_reason text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate(true);
  v_demo boolean;
  v_id uuid;
  v_today date := public.cairo_today(public.app_now());
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if char_length(btrim(coalesce(p_reason, ''))) < 10 then
    return jsonb_build_object('reason', 'reason_required');
  end if;
  select c.is_demo into v_demo from public.centers c where c.id = p_center_id for update;
  if v_demo is null then return jsonb_build_object('reason', 'not_found'); end if;
  if v_demo then return jsonb_build_object('reason', 'demo_center'); end if;
  if char_length(btrim(coalesce(p_reference, ''))) not between 2 and 100
     or p_signed_on is null or p_signed_on > v_today
     or p_effective_from is null or p_effective_from < p_signed_on
     or (p_effective_until is not null and p_effective_until < p_effective_from) then
    return jsonb_build_object('reason', 'invalid_agreement');
  end if;
  if exists (select 1 from public.center_agreements a where a.center_id = p_center_id and a.status = 'active') then
    return jsonb_build_object('reason', 'agreement_exists');
  end if;
  insert into public.center_agreements (center_id, reference, signed_on, effective_from, effective_until, recorded_by)
  values (p_center_id, btrim(p_reference), p_signed_on, p_effective_from, p_effective_until, auth.uid())
  returning id into v_id;
  perform public.admin_audit('record_agreement', 'center_agreement', v_id::text, p_center_id, p_reason,
                             jsonb_build_object('reference', btrim(p_reference), 'signed_on', p_signed_on,
                                                'effective_from', p_effective_from, 'effective_until', p_effective_until));
  return jsonb_build_object('outcome', 'saved', 'agreement_id', v_id);
end;
$$;

-- Revoking also closes bookings of the center's real classes (requests and
-- confirmations were refused anyway; the switch now says so too).
create function public.admin_revoke_agreement(p_agreement_id uuid, p_reason text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate(true);
  a public.center_agreements;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if char_length(btrim(coalesce(p_reason, ''))) < 10 then
    return jsonb_build_object('reason', 'reason_required');
  end if;
  select * into a from public.center_agreements x where x.id = p_agreement_id for update;
  if a.id is null then return jsonb_build_object('reason', 'not_found'); end if;
  if a.status <> 'active' then return jsonb_build_object('reason', 'not_active'); end if;
  update public.center_agreements x
     set status = 'revoked', revoked_by = auth.uid(), revoked_at = now(), revoke_reason = btrim(p_reason)
   where x.id = a.id;
  update public.group_booking_settings s set bookings_enabled = false
   where s.bookings_enabled
     and s.offering_id in (select o.id from public.offerings o
                            where not o.is_demo and public.offering_center(o.id) = a.center_id);
  perform public.admin_audit('revoke_agreement', 'center_agreement', a.id::text, a.center_id, p_reason,
                             jsonb_build_object('reference', a.reference));
  return jsonb_build_object('outcome', 'revoked');
end;
$$;

-- ---------------------------------------------------------------------------
-- 4. Catalog editing
-- ---------------------------------------------------------------------------
-- Administrators: a center's Arabic name and business contacts.
create function public.admin_save_center_details(p_center_id text, p_name_ar text, p_business_email text, p_website text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  v_before jsonb;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  select jsonb_build_object('name_ar', c.name_ar, 'business_email', c.business_email, 'website', c.website)
    into v_before from public.centers c where c.id = p_center_id for update;
  if v_before is null then return jsonb_build_object('reason', 'not_found'); end if;
  begin
    update public.centers c
       set name_ar = nullif(btrim(coalesce(p_name_ar, '')), ''),
           business_email = nullif(lower(btrim(coalesce(p_business_email, ''))), ''),
           website = nullif(btrim(coalesce(p_website, '')), ''),
           updated_at = now()
     where c.id = p_center_id;
  exception when check_violation then
    return jsonb_build_object('reason', 'invalid_details');
  end;
  perform public.admin_audit('update', 'center', p_center_id, p_center_id, null,
                             jsonb_build_object('before', v_before));
  return jsonb_build_object('outcome', 'saved');
end;
$$;

-- Center owners: the same details and their logo.
create function public.center_save_details(p_center_id text, p_name_ar text, p_business_email text,
                                           p_website text, p_logo_path text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_logo text := nullif(btrim(coalesce(p_logo_path, '')), '');
begin
  if auth.uid() is null or not public.is_center_owner(p_center_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if v_logo is not null and (split_part(v_logo, '/', 1) <> p_center_id or v_logo like '%..%'
       or not exists (select 1 from storage.objects o where o.bucket_id = 'center-photos' and o.name = v_logo)) then
    return jsonb_build_object('reason', 'invalid_photo');
  end if;
  begin
    update public.centers c
       set name_ar = nullif(btrim(coalesce(p_name_ar, '')), ''),
           business_email = nullif(lower(btrim(coalesce(p_business_email, ''))), ''),
           website = nullif(btrim(coalesce(p_website, '')), ''),
           logo_path = v_logo, updated_at = now()
     where c.id = p_center_id;
  exception when check_violation then
    return jsonb_build_object('reason', 'invalid_details');
  end;
  perform public.audit(p_center_id, 'update', 'center_details', p_center_id,
                       jsonb_build_object('logo', v_logo is not null));
  return jsonb_build_object('outcome', 'saved');
end;
$$;

-- Center owners: a branch's position on the map (clears its verification).
create function public.center_save_branch_location(p_branch_id text, p_latitude numeric, p_longitude numeric)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_center text;
begin
  select b.center_id into v_center from public.branches b where b.id = p_branch_id;
  if auth.uid() is null or v_center is null or not public.is_center_owner(v_center) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if (p_latitude is null) <> (p_longitude is null)
     or p_latitude not between -90 and 90 or p_longitude not between -180 and 180 then
    return jsonb_build_object('reason', 'invalid_location');
  end if;
  update public.branches b set latitude = p_latitude, longitude = p_longitude, updated_at = now()
   where b.id = p_branch_id;
  perform public.audit(v_center, 'update', 'branch_location', p_branch_id,
                       jsonb_build_object('located', p_latitude is not null));
  return jsonb_build_object('outcome', 'saved');
end;
$$;

-- Administrators: a branch's address checked on site or with the center.
create function public.admin_verify_branch_address(p_branch_id text, p_reason text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  v_center text;
  v_address text;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if char_length(btrim(coalesce(p_reason, ''))) < 3 then
    return jsonb_build_object('reason', 'reason_required');
  end if;
  select b.center_id, b.address into v_center, v_address from public.branches b where b.id = p_branch_id for update;
  if v_center is null then return jsonb_build_object('reason', 'not_found'); end if;
  if v_address is null then return jsonb_build_object('reason', 'no_address'); end if;
  update public.branches b set address_verified_on = public.cairo_today(public.app_now()), updated_at = now()
   where b.id = p_branch_id;
  perform public.admin_audit('verify_address', 'branch', p_branch_id, v_center, p_reason, '{}'::jsonb);
  return jsonb_build_object('outcome', 'saved');
end;
$$;

-- Administrators: a teacher's Arabic name and approved subjects.
create function public.admin_save_teacher_details(p_teacher_id text, p_name_ar text, p_subject_ids text[])
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  v_main text;
  v_subjects text[];
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  select t.main_subject_id into v_main from public.teachers t where t.id = p_teacher_id for update;
  if v_main is null then return jsonb_build_object('reason', 'not_found'); end if;
  select array_agg(distinct x) into v_subjects from unnest(coalesce(p_subject_ids, '{}') || v_main) x;
  if exists (select 1 from unnest(v_subjects) x
              where not exists (select 1 from public.subjects s where s.id = x and s.active)
                and x <> v_main) then
    return jsonb_build_object('reason', 'invalid_subject');
  end if;
  begin
    update public.teachers t set name_ar = nullif(btrim(coalesce(p_name_ar, '')), ''), updated_at = now()
     where t.id = p_teacher_id;
  exception when check_violation then
    return jsonb_build_object('reason', 'invalid_details');
  end;
  delete from public.teacher_subjects s where s.teacher_id = p_teacher_id and not (s.subject_id = any (v_subjects));
  insert into public.teacher_subjects (teacher_id, subject_id)
  select p_teacher_id, x from unnest(v_subjects) x on conflict do nothing;
  perform public.admin_audit('update', 'teacher', p_teacher_id, null, null,
                             jsonb_build_object('subjects', to_jsonb(v_subjects)));
  return jsonb_build_object('outcome', 'saved');
end;
$$;

-- Administrators: a teacher's Arabic name and approved subjects.
create function public.admin_teacher_details(p_teacher_id text)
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
  if not exists (select 1 from public.teachers t where t.id = p_teacher_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  return jsonb_build_object('outcome', 'details',
    'name_ar', (select t.name_ar from public.teachers t where t.id = p_teacher_id),
    'subject_ids', coalesce((select jsonb_agg(s.subject_id order by s.subject_id)
                               from public.teacher_subjects s where s.teacher_id = p_teacher_id), '[]'::jsonb));
end;
$$;

-- Administrators: teachers that may be the same person, before creating one.
create function public.admin_find_similar_teachers(p_name text, p_name_ar text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  v_en text := public.normalize_search_text(p_name);
  v_ar text := public.normalize_search_text(p_name_ar);
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  return jsonb_build_object('outcome', 'similar', 'rows', coalesce((
    select jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'name_ar', t.name_ar,
                                        'subject_id', t.main_subject_id, 'is_demo', t.is_demo,
                                        'status', t.status) order by t.name)
      from public.teachers t
     where (v_en <> '' and (public.normalize_search_text(t.name) = v_en
                            or public.normalize_search_text(t.name) like v_en || ' %'
                            or v_en like public.normalize_search_text(t.name) || ' %'))
        or (v_ar <> '' and public.normalize_search_text(t.name_ar) = v_ar)), '[]'::jsonb));
end;
$$;

-- ---------------------------------------------------------------------------
-- 5. Privileges
-- ---------------------------------------------------------------------------
revoke all on function public.center_booking_eligibility(text) from public, anon;
revoke all on function public.admin_center_agreements(text) from public, anon;
revoke all on function public.admin_record_agreement(text, text, date, date, date, text) from public, anon;
revoke all on function public.admin_revoke_agreement(uuid, text) from public, anon;
revoke all on function public.admin_save_center_details(text, text, text, text) from public, anon;
revoke all on function public.center_save_details(text, text, text, text, text) from public, anon;
revoke all on function public.center_save_branch_location(text, numeric, numeric) from public, anon;
revoke all on function public.admin_verify_branch_address(text, text) from public, anon;
revoke all on function public.admin_save_teacher_details(text, text, text[]) from public, anon;
revoke all on function public.admin_find_similar_teachers(text, text) from public, anon;
revoke all on function public.admin_teacher_details(text) from public, anon;
grant execute on function public.center_booking_eligibility(text) to authenticated;
grant execute on function public.admin_center_agreements(text) to authenticated;
grant execute on function public.admin_record_agreement(text, text, date, date, date, text) to authenticated;
grant execute on function public.admin_revoke_agreement(uuid, text) to authenticated;
grant execute on function public.admin_save_center_details(text, text, text, text) to authenticated;
grant execute on function public.center_save_details(text, text, text, text, text) to authenticated;
grant execute on function public.center_save_branch_location(text, numeric, numeric) to authenticated;
grant execute on function public.admin_verify_branch_address(text, text) to authenticated;
grant execute on function public.admin_save_teacher_details(text, text, text[]) to authenticated;
grant execute on function public.admin_find_similar_teachers(text, text) to authenticated;
grant execute on function public.admin_teacher_details(text) to authenticated;

commit;
