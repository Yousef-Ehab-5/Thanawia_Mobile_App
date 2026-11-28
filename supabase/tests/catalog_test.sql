-- Tests for 20261125000005_education_catalog.sql. Run in the Supabase SQL editor
-- (or on the local test database) AFTER that migration. Everything is rolled back
-- at the end and uses ids starting "ct-", so it never disturbs real or seed rows.
-- Look for the notice "catalog tests passed".
--
-- It checks: who can see what (anon, a signed-in student, a center owner of each
-- center, a teacher, an administrator), that centers are isolated from each other,
-- that nobody can write through the API, the integrity rules, and who may upload
-- photographs.

begin;

create schema ct_test;
grant usage on schema ct_test to anon, authenticated;

-- The SQLSTATE a statement fails with as the CURRENT role ('00000' = it worked).
create function ct_test.state_of(stmt text) returns text
language plpgsql as $$
begin
  execute stmt;
  return '00000';
exception when others then
  return sqlstate;
end;
$$;

-- How many rows a "select count(*) ..." returns as the CURRENT role.
create function ct_test.count_of(stmt text) returns bigint
language plpgsql as $$
declare n bigint;
begin
  execute stmt into n;
  return n;
end;
$$;
grant execute on function ct_test.state_of(text), ct_test.count_of(text) to anon, authenticated;

do $$
declare
  born text := (current_date - interval '16 years')::date::text;
  u_student uuid := gen_random_uuid();
  u_owner_a uuid := gen_random_uuid();
  u_owner_b uuid := gen_random_uuid();
  u_teacher uuid := gen_random_uuid();
  u_admin uuid := gen_random_uuid();
  meta jsonb;
begin
  meta := jsonb_build_object('first_name', 'Test', 'second_name', 'Account', 'last_name', 'Person',
    'date_of_birth', born, 'area_id', 'shoubra', 'system_id', 'thanaweya-amma',
    'grade_id', 'secondary-3', 'track_id', 'ta-science');
  insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data) values
    (u_student, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'ct-student@example.test', meta),
    (u_owner_a, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'ct-owner-a@example.test', meta),
    (u_owner_b, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'ct-owner-b@example.test', meta),
    (u_teacher, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'ct-teacher@example.test', meta),
    (u_admin, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'ct-admin@example.test', meta);

  -- Centers: A and B published; Draft not published; Unlisted hidden again.
  insert into public.centers (id, name, status) values
    ('ct-center-a', 'CT Center A', 'published'),
    ('ct-center-b', 'CT Center B', 'published'),
    ('ct-center-draft', 'CT Center Draft', 'draft'),
    ('ct-center-unlisted', 'CT Center Unlisted', 'unlisted');
  insert into public.branches (id, center_id, name, area_id, status, verified_on) values
    ('ct-branch-a1', 'ct-center-a', 'A1', 'shoubra', 'published', current_date),
    ('ct-branch-a2', 'ct-center-a', 'A2 (draft)', 'shoubra', 'draft', null),
    ('ct-branch-b1', 'ct-center-b', 'B1', 'ain-shams', 'published', current_date),
    ('ct-branch-b2', 'ct-center-b', 'B2 (draft)', 'ain-shams', 'draft', null),
    ('ct-branch-of-draft', 'ct-center-draft', 'Branch of a draft center', 'shoubra', 'published', current_date);

  -- Teachers: one published, one draft (the draft teacher has an account).
  insert into public.teachers (id, name, main_subject_id, status, account_id) values
    ('ct-teacher-pub', 'CT Teacher Published', 'physics', 'published', null),
    ('ct-teacher-draft', 'CT Teacher Draft', 'math', 'draft', u_teacher);

  -- Assignments: the published teacher works at A and B (two centers); the draft
  -- teacher is only pending at A.
  insert into public.teacher_center_affiliations (teacher_id, center_id, status) values
    ('ct-teacher-pub', 'ct-center-a', 'active'),
    ('ct-teacher-pub', 'ct-center-b', 'active'),
    ('ct-teacher-draft', 'ct-center-a', 'pending');

  insert into public.offerings (id, teacher_id, branch_id, subject_id, status, verified_on,
                                price_piasters, price_unit, price_verified_on) values
    ('ct-off-1', 'ct-teacher-pub', 'ct-branch-a1', 'physics', 'published', current_date, 20000, 'per_session', current_date),
    ('ct-off-online', 'ct-teacher-pub', null, 'physics', 'published', current_date, null, null, null),
    ('ct-off-b1', 'ct-teacher-pub', 'ct-branch-b1', 'physics', 'published', current_date, null, null, null),
    ('ct-off-draft', 'ct-teacher-pub', 'ct-branch-a1', 'physics', 'draft', current_date, null, null, null),
    ('ct-off-of-draft-teacher', 'ct-teacher-draft', null, 'math', 'published', current_date, null, null, null);
  insert into public.offering_grades (offering_id, grade_id) values
    ('ct-off-1', 'secondary-3'), ('ct-off-online', 'secondary-3');
  insert into public.schedule_slots (offering_id, day, start_time, end_time) values
    ('ct-off-1', 'saturday', '18:00', '19:30');

  -- A real (non-demo) contact for the published teacher.
  insert into public.contact_channels (teacher_id, kind, phone_number, verified_on)
  values ('ct-teacher-pub', 'call', '+201000000001', current_date);

  -- Role grants.
  insert into public.role_grants (account_id, role, center_id) values
    (u_owner_a, 'center_owner', 'ct-center-a'),
    (u_owner_b, 'center_owner', 'ct-center-b');
  insert into public.role_grants (account_id, role, teacher_id) values
    (u_teacher, 'teacher', 'ct-teacher-draft');
  insert into public.role_grants (account_id, role, admin_level) values (u_admin, 'thanawia_admin', 'staff');

  perform set_config('ct.student', u_student::text, true);
  perform set_config('ct.owner_a', u_owner_a::text, true);
  perform set_config('ct.owner_b', u_owner_b::text, true);
  perform set_config('ct.teacher', u_teacher::text, true);
  perform set_config('ct.admin', u_admin::text, true);
end;
$$;

-- ---------------------------------------------------------------------------
-- The integrity rules (as the database owner)
-- ---------------------------------------------------------------------------
do $$
begin
  -- A price is complete or absent.
  if ct_test.state_of($q$insert into public.offerings (id, teacher_id, subject_id, price_piasters)
      values ('ct-bad-1', 'ct-teacher-pub', 'physics', 100)$q$) <> '23514' then
    raise exception 'an incomplete price was accepted';
  end if;
  -- Online offerings have no center to handle inquiries.
  if ct_test.state_of($q$insert into public.offerings (id, teacher_id, subject_id, center_handles_inquiries)
      values ('ct-bad-2', 'ct-teacher-pub', 'physics', true)$q$) <> '23514' then
    raise exception 'an online offering with center inquiries was accepted';
  end if;
  -- A published in-person offering needs an ACTIVE assignment to that center.
  if ct_test.state_of($q$insert into public.offerings (id, teacher_id, branch_id, subject_id, status)
      values ('ct-bad-3', 'ct-teacher-draft', 'ct-branch-a1', 'math', 'published')$q$) <> '23514' then
    raise exception 'an offering without an active assignment was accepted';
  end if;
  -- ... but a draft one is fine (the teacher is only pending there).
  if ct_test.state_of($q$insert into public.offerings (id, teacher_id, branch_id, subject_id, status)
      values ('ct-ok-1', 'ct-teacher-draft', 'ct-branch-a1', 'math', 'draft')$q$) <> '00000' then
    raise exception 'a draft offering was refused';
  end if;
  -- A slot must end after it starts, and needs a verified offering.
  if ct_test.state_of($q$insert into public.schedule_slots (offering_id, day, start_time, end_time)
      values ('ct-off-1', 'monday', '19:00', '18:00')$q$) <> '23514' then
    raise exception 'a slot ending before it starts was accepted';
  end if;
  if ct_test.state_of($q$insert into public.schedule_slots (offering_id, day, start_time, end_time)
      values ('ct-ok-1', 'monday', '18:00', '19:00')$q$) <> '23514' then
    raise exception 'a slot on an unverified offering was accepted';
  end if;
  -- Unknown day.
  if ct_test.state_of($q$insert into public.schedule_slots (offering_id, day, start_time, end_time)
      values ('ct-off-1', 'someday', '18:00', '19:00')$q$) <> '23514' then
    raise exception 'an unknown day was accepted';
  end if;
  -- Demo listings never carry contact numbers; numbers must be international.
  insert into public.teachers (id, name, main_subject_id, status, is_demo)
    values ('ct-teacher-demo', 'CT Demo Teacher', 'physics', 'published', true);
  if ct_test.state_of($q$insert into public.contact_channels (teacher_id, kind, phone_number, verified_on)
      values ('ct-teacher-demo', 'call', '+201000000002', current_date)$q$) <> '23514' then
    raise exception 'a contact for a demo teacher was accepted';
  end if;
  if ct_test.state_of($q$insert into public.contact_channels (teacher_id, kind, phone_number, verified_on)
      values ('ct-teacher-pub', 'whatsapp', '01000000003', current_date)$q$) <> '23514' then
    raise exception 'a local-format phone number was accepted';
  end if;
  -- A contact belongs to exactly one owner.
  if ct_test.state_of($q$insert into public.contact_channels (teacher_id, center_id, kind, phone_number, verified_on)
      values ('ct-teacher-pub', 'ct-center-a', 'whatsapp', '+201000000004', current_date)$q$) <> '23514' then
    raise exception 'a contact with two owners was accepted';
  end if;
  -- A role grant matches its scope.
  if ct_test.state_of($q$insert into public.role_grants (account_id, role)
      values (current_setting('ct.student')::uuid, 'center_owner')$q$) <> '23514' then
    raise exception 'a center role without a center was accepted';
  end if;
end;
$$;

-- ---------------------------------------------------------------------------
-- Anonymous visitor: published records only
-- ---------------------------------------------------------------------------
do $$
begin
  perform set_config('request.jwt.claims', '', true);
  set local role anon;

  if ct_test.count_of($q$select count(*) from public.centers where id like 'ct-%'$q$) <> 2 then
    raise exception 'anon should see exactly the 2 published centers';
  end if;
  if ct_test.count_of($q$select count(*) from public.branches where id like 'ct-%'$q$) <> 2 then
    raise exception 'anon should see only published branches of published centers (a1, b1)';
  end if;
  if ct_test.count_of($q$select count(*) from public.teachers where id like 'ct-%' and not is_demo$q$) <> 1
     or ct_test.count_of($q$select count(*) from public.teachers where id = 'ct-teacher-demo'$q$) <> 1 then
    raise exception 'anon should see the published teachers only';
  end if;
  if ct_test.count_of($q$select count(*) from public.offerings where id like 'ct-off%'$q$) <> 3 then
    raise exception 'anon should see 3 offerings (a1, online, b1): not the draft, not the draft teacher''s';
  end if;
  if ct_test.count_of($q$select count(*) from public.schedule_slots s
      where s.offering_id like 'ct-%'$q$) <> 1 then
    raise exception 'anon should see the slot of the visible offering';
  end if;
  if ct_test.count_of($q$select count(*) from public.offering_grades where offering_id like 'ct-%'$q$) <> 2 then
    raise exception 'anon should see the grades of the visible offerings';
  end if;
  if ct_test.count_of($q$select count(*) from public.contact_channels where teacher_id = 'ct-teacher-pub'$q$) <> 1 then
    raise exception 'anon should see the real teacher''s contact';
  end if;
  if ct_test.count_of($q$select count(*) from public.teacher_center_affiliations where teacher_id like 'ct-%'$q$) <> 2 then
    raise exception 'anon should see the 2 active assignments of the published teacher';
  end if;
  if ct_test.count_of($q$select count(*) from public.subjects$q$) < 6
     or ct_test.count_of($q$select count(*) from public.track_subjects$q$) < 20 then
    raise exception 'reference data is not readable';
  end if;
  -- No access to role grants, and no writes anywhere.
  if ct_test.state_of($q$select 1 from public.role_grants$q$) <> '42501' then
    raise exception 'anon can read role_grants';
  end if;
  if ct_test.state_of($q$insert into public.centers (id, name) values ('ct-hack', 'Hack')$q$) <> '42501' then
    raise exception 'anon can insert a center';
  end if;
  if ct_test.state_of($q$update public.teachers set name = 'x' where id = 'ct-teacher-pub'$q$) <> '42501' then
    raise exception 'anon can update a teacher';
  end if;
  reset role;
end;
$$;

-- ---------------------------------------------------------------------------
-- A signed-in student: the same as anon, and no writes either
-- ---------------------------------------------------------------------------
do $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('ct.student'), 'role', 'authenticated')::text, true);
  set local role authenticated;
  if ct_test.count_of($q$select count(*) from public.centers where id like 'ct-%'$q$) <> 2 then
    raise exception 'a student should see exactly the 2 published centers';
  end if;
  if ct_test.count_of($q$select count(*) from public.role_grants$q$) <> 0 then
    raise exception 'a student sees role grants';
  end if;
  if ct_test.state_of($q$insert into public.centers (id, name) values ('ct-hack', 'Hack')$q$) <> '42501' then
    raise exception 'a student can insert a center';
  end if;
  if ct_test.state_of($q$insert into public.role_grants (account_id, role)
      values (current_setting('ct.student')::uuid, 'thanawia_admin')$q$) <> '42501' then
    raise exception 'a student can grant themselves a role';
  end if;
  reset role;
end;
$$;

-- ---------------------------------------------------------------------------
-- Center owners: their own center only (centers are isolated)
-- ---------------------------------------------------------------------------
do $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('ct.owner_a'), 'role', 'authenticated')::text, true);
  set local role authenticated;
  -- Owner A sees own draft branch a2 but not B's draft branch b2, nor other
  -- centers' unpublished centers.
  if ct_test.count_of($q$select count(*) from public.branches where id = 'ct-branch-a2'$q$) <> 1 then
    raise exception 'owner A cannot see own draft branch';
  end if;
  if ct_test.count_of($q$select count(*) from public.branches where id = 'ct-branch-b2'$q$) <> 0 then
    raise exception 'owner A sees center B''s draft branch';
  end if;
  if ct_test.count_of($q$select count(*) from public.centers where id in ('ct-center-draft', 'ct-center-unlisted')$q$) <> 0 then
    raise exception 'owner A sees unpublished centers of others';
  end if;
  if ct_test.count_of($q$select count(*) from public.offerings where id = 'ct-off-draft'$q$) <> 1 then
    raise exception 'owner A cannot see the draft offering at own branch';
  end if;
  if ct_test.count_of($q$select count(*) from public.role_grants$q$) <> 1 then
    raise exception 'owner A should see only own grant';
  end if;
  -- Photographs: own center folder only.
  if ct_test.state_of($q$insert into storage.objects (bucket_id, name) values ('center-photos', 'ct-center-a/cover.jpg')$q$) <> '00000' then
    raise exception 'owner A cannot upload to own center folder';
  end if;
  if ct_test.state_of($q$insert into storage.objects (bucket_id, name) values ('center-photos', 'ct-center-b/cover.jpg')$q$) <> '42501' then
    raise exception 'owner A uploaded into center B''s folder';
  end if;
  if ct_test.state_of($q$insert into storage.objects (bucket_id, name) values ('teacher-photos', 'ct-teacher-pub/p.jpg')$q$) <> '42501' then
    raise exception 'a center owner uploaded a teacher photo';
  end if;
  reset role;

  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('ct.owner_b'), 'role', 'authenticated')::text, true);
  set local role authenticated;
  if ct_test.count_of($q$select count(*) from public.branches where id = 'ct-branch-b2'$q$) <> 1 then
    raise exception 'owner B cannot see own draft branch';
  end if;
  if ct_test.count_of($q$select count(*) from public.branches where id = 'ct-branch-a2'$q$) <> 0 then
    raise exception 'owner B sees center A''s draft branch';
  end if;
  reset role;
end;
$$;

-- ---------------------------------------------------------------------------
-- A teacher: their own record, nothing of centers' drafts
-- ---------------------------------------------------------------------------
do $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('ct.teacher'), 'role', 'authenticated')::text, true);
  set local role authenticated;
  if ct_test.count_of($q$select count(*) from public.teachers where id = 'ct-teacher-draft'$q$) <> 1 then
    raise exception 'a teacher cannot see their own (draft) record';
  end if;
  if ct_test.count_of($q$select count(*) from public.offerings where id = 'ct-off-of-draft-teacher'$q$) <> 1 then
    raise exception 'a teacher cannot see their own offering';
  end if;
  if ct_test.count_of($q$select count(*) from public.branches where id = 'ct-branch-a2'$q$) <> 0 then
    raise exception 'a teacher sees a center''s draft branch';
  end if;
  if ct_test.state_of($q$insert into storage.objects (bucket_id, name) values ('teacher-photos', 'ct-teacher-draft/p.jpg')$q$) <> '00000' then
    raise exception 'a teacher cannot upload their own photo';
  end if;
  if ct_test.state_of($q$insert into storage.objects (bucket_id, name) values ('teacher-photos', 'ct-teacher-pub/p.jpg')$q$) <> '42501' then
    raise exception 'a teacher uploaded another teacher''s photo';
  end if;
  reset role;
end;
$$;

-- ---------------------------------------------------------------------------
-- An administrator reads the tables like the public (migration 16: no
-- administrator bypass; the audited admin functions show the rest). The
-- buckets exist and are public.
-- ---------------------------------------------------------------------------
do $$
declare
  public_count bigint;
begin
  set local role anon;
  perform set_config('request.jwt.claims', '', true);
  public_count := ct_test.count_of($q$select count(*) from public.centers where id like 'ct-%'$q$);
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('ct.admin'), 'role', 'authenticated')::text, true);
  set local role authenticated;
  if ct_test.count_of($q$select count(*) from public.centers where id like 'ct-%'$q$) <> public_count then
    raise exception 'an administrator reads more than the public through the tables';
  end if;
  reset role;

  if (select count(*) from storage.buckets
       where id in ('teacher-photos', 'center-photos') and public) <> 2 then
    raise exception 'the photo buckets are missing or not public';
  end if;

  raise notice 'catalog tests passed';
end;
$$;

rollback;
