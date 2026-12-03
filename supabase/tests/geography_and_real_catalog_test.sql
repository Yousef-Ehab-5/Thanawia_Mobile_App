-- Tests for 20261203000037_geography.sql and 20261203000038_real_catalog_mode.sql.
-- Rolled back; ids start with "gr-". Look for the notice
-- "geography and real catalog tests passed".

begin;

create schema gr_test;
grant usage on schema gr_test to anon, authenticated;
create function gr_test.call(stmt text) returns jsonb language plpgsql as $$
declare j jsonb; begin execute stmt into j; return j; end; $$;
create function gr_test.state_of(stmt text) returns text language plpgsql as $$
begin execute stmt; return '00000'; exception when others then return sqlstate; end; $$;
create function gr_test.count_of(stmt text) returns bigint language plpgsql as $$
declare n bigint; begin execute stmt into n; return n; end; $$;
create function gr_test.as_user(who text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('gr.' || who), 'role', 'authenticated', 'aal', 'aal2')::text, true);
end; $$;
-- A request that asks for the real catalog (or not).
create function gr_test.real(on_ boolean) returns void language plpgsql as $$
begin
  perform set_config('request.headers',
    case when on_ then '{"x-thanawia-catalog":"real"}' else '{}' end, true);
end; $$;
grant execute on all functions in schema gr_test to anon, authenticated;

do $$
declare
  names text[] := array['owner', 'staff', 'student', 'plain'];
  ids uuid[] := array[gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid()];
  born text := (current_date - interval '16 years')::date::text;
  i integer;
begin
  for i in 1..4 loop
    insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
    values (ids[i], '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            'gr-' || names[i] || '@example.test', now(),
            jsonb_build_object('first_name', 'Gr', 'second_name', 'Test', 'last_name', initcap(names[i]),
              'date_of_birth', born, 'area_id', 'ain-shams', 'system_id', 'thanaweya-amma',
              'grade_id', 'secondary-3', 'track_id', 'ta-science'));
    perform set_config('gr.' || names[i], ids[i]::text, true);
  end loop;
  insert into public.role_grants (account_id, role, admin_level) values
    (ids[1], 'thanawia_admin', 'owner'), (ids[2], 'thanawia_admin', 'staff');
  -- One fictional and one real published center, each with a branch, so the
  -- real-catalog rules have something to hide and something to keep.
  insert into public.centers (id, name, status, is_demo, verification_status) values
    ('gr-demo', 'GR Fictional Center', 'published', true, 'verified'),
    ('gr-real', 'GR Real Center', 'published', false, 'verified');
  insert into public.branches (id, center_id, name, area_id, status, verified_on, is_demo) values
    ('gr-demo-1', 'gr-demo', 'Demo branch', 'shoubra', 'published', current_date, true),
    ('gr-real-1', 'gr-real', 'Real branch', 'shoubra', 'published', current_date, false);
  insert into public.teachers (id, name, main_subject_id, status, is_demo) values
    ('gr-dt', 'GR Fictional Teacher', 'physics', 'published', true),
    ('gr-rt', 'GR Real Teacher', 'physics', 'published', false);
end;
$$;

do $$
declare
  j jsonb;
  s text;
  n bigint;
  v_cairo_areas bigint;
begin
  -- ---------------------------------------------------------------- existing data
  assert (select count(*) from public.governorates) >= 2, 'the existing governorates were created';
  assert (select governorate_id from public.areas where id = 'shoubra') = 'cairo', 'Shoubra is in Cairo';
  assert (select governorate from public.areas where id = 'shoubra-el-kheima') = 'Qalyubia',
    'the governorate text column still follows';
  assert (select name_ar from public.areas where id = 'ain-shams') is not null, 'Arabic names were filled';
  assert (select count(*) from public.student_profiles where area_id = 'ain-shams') >= 1, 'existing profiles keep their area';

  -- ---------------------------------------------------------------- permissions
  perform gr_test.as_user('plain');
  set local role authenticated;
  assert gr_test.call($q$select public.admin_geography()$q$) ->> 'reason' = 'not_found', 'not an administrator';
  reset role;
  perform gr_test.as_user('staff');
  set local role authenticated;
  assert gr_test.call($q$select public.admin_geography()$q$) ->> 'outcome' = 'geography', 'staff administrators read';
  assert gr_test.call($q$select public.admin_save_area(null, '{"name":"Staff Area","governorate_id":"cairo"}'::jsonb)$q$) ->> 'reason'
    = 'owner_only', 'only a platform owner writes';
  reset role;

  perform gr_test.as_user('owner');
  set local role authenticated;
  j := gr_test.call($q$select public.admin_geography()$q$);
  assert jsonb_array_length(j -> 'countries') >= 1 and jsonb_array_length(j -> 'areas') >= 3, 'geography lists everything';
  assert (select (a ->> 'branches')::int from jsonb_array_elements(j -> 'areas') a where a ->> 'id' = 'shoubra') >= 2,
    'usage counts include branches';
  assert (select (a ->> 'students')::int from jsonb_array_elements(j -> 'areas') a where a ->> 'id' = 'ain-shams') >= 1,
    'usage counts include students';

  -- ---------------------------------------------------------------- governorates
  j := gr_test.call($q$select public.admin_save_governorate(null, '{"name":"Giza","name_ar":"gr-ar-placeholder"}'::jsonb)$q$);
  assert j ->> 'outcome' = 'saved' and j ->> 'id' = 'giza', 'a governorate is added with a clean id: ' || j::text;
  assert gr_test.call($q$select public.admin_save_governorate(null, '{"name":" GIZA "}'::jsonb)$q$) ->> 'reason'
    = 'duplicate_name', 'a duplicate governorate (case and spaces) is refused';
  assert gr_test.call($q$select public.admin_save_governorate(null, '{"name":"Atlantis","latitude":"30"}'::jsonb)$q$) ->> 'reason'
    = 'invalid_coordinates', 'one coordinate alone is refused';
  assert gr_test.call($q$select public.admin_save_governorate(null, '{"name":"Atlantis","latitude":"95","longitude":"31"}'::jsonb)$q$) ->> 'reason'
    = 'invalid_coordinates', 'out of range is refused';
  assert gr_test.call($q$select public.admin_save_governorate(null, '{"name":"Atlantis","latitude":"abc","longitude":"31"}'::jsonb)$q$) ->> 'reason'
    = 'invalid_number', 'text is not a number';

  -- ---------------------------------------------------------------- areas
  j := gr_test.call($q$select public.admin_save_area(null, '{"name":"Dokki","name_ar":"gr-dokki-ar","governorate_id":"giza","latitude":"30.038","longitude":"31.211"}'::jsonb)$q$);
  assert j ->> 'outcome' = 'saved' and j ->> 'id' = 'dokki', 'an area is added: ' || j::text;
  assert (select governorate from public.areas where id = 'dokki') = 'Giza', 'the governorate text follows';
  assert gr_test.call($q$select public.admin_save_area(null, '{"name":"  DOKKI","governorate_id":"giza"}'::jsonb)$q$) ->> 'reason'
    = 'duplicate_name', 'a duplicate area in the same governorate is refused';
  assert gr_test.call($q$select public.admin_save_area(null, '{"name":"Other","name_ar":"gr-dokki-ar","governorate_id":"giza"}'::jsonb)$q$) ->> 'reason'
    = 'duplicate_name', 'a duplicate Arabic name is refused';
  assert gr_test.call($q$select public.admin_save_area(null, '{"name":"Dokki","governorate_id":"cairo"}'::jsonb)$q$) ->> 'outcome'
    = 'saved', 'the same name in another governorate is allowed';
  assert gr_test.call($q$select public.admin_save_area(null, '{"name":"Nowhere","governorate_id":"nope"}'::jsonb)$q$) ->> 'reason'
    = 'unknown_governorate', 'unknown governorate';
  j := gr_test.call($q$select public.admin_find_similar_areas('giza', 'Dokki Square', null, null)$q$);
  assert jsonb_array_length(j -> 'areas') >= 1, 'a similar name is reported before saving';
  j := gr_test.call($q$select public.admin_find_similar_areas('giza', 'dokki', null, null)$q$);
  assert (select bool_or((a ->> 'exact')::boolean) from jsonb_array_elements(j -> 'areas') a), 'an exact duplicate is flagged';

  -- Editing keeps the id and the relationships.
  j := gr_test.call($q$select public.admin_save_area('shoubra', '{"name":"Shoubra","name_ar":"gr-shoubra-ar","sort_order":"1"}'::jsonb)$q$);
  assert j ->> 'outcome' = 'saved', 'an area is edited: ' || j::text;
  assert (select count(*) from public.branches where area_id = 'shoubra') >= 2, 'its branches are untouched';
  assert gr_test.call($q$select public.admin_save_area('shoubra', '{"name":"Shoubra","governorate_id":"giza"}'::jsonb)$q$) ->> 'reason'
    = 'in_use', 'a used area cannot change governorate';
  reset role;

  -- ---------------------------------------------------------------- inactive places
  perform gr_test.as_user('owner');
  set local role authenticated;
  assert gr_test.call($q$select public.admin_set_geo_active('area', 'dokki', false, 'testing')$q$) ->> 'outcome' = 'saved', 'deactivate an area';
  reset role;
  s := gr_test.state_of($q$insert into public.branches (id, center_id, name, area_id, status, verified_on)
                           values ('gr-bad', 'gr-real', 'Bad', 'dokki', 'draft', current_date)$q$);
  assert s = '23514', 'a new branch cannot use an inactive area: ' || s;
  update public.areas set active = true where id = 'dokki';
  insert into public.branches (id, center_id, name, area_id, status, verified_on)
  values ('gr-giza-1', 'gr-real', 'Giza branch', 'dokki', 'draft', current_date);
  update public.areas set active = false where id = 'dokki';
  update public.branches set name = 'Giza branch renamed' where id = 'gr-giza-1';  -- unchanged area: still allowed
  assert (select name from public.branches where id = 'gr-giza-1') = 'Giza branch renamed', 'an existing branch keeps working';
  update public.areas set active = true where id = 'dokki';

  perform gr_test.as_user('owner');
  set local role authenticated;
  assert gr_test.call($q$select public.admin_set_geo_active('governorate', 'giza', false, 'testing')$q$) ->> 'outcome' = 'saved', 'deactivate a governorate';
  reset role;
  s := gr_test.state_of($q$insert into public.branches (id, center_id, name, area_id, status, verified_on)
                           values ('gr-bad2', 'gr-real', 'Bad', 'dokki', 'draft', current_date)$q$);
  assert s = '23514', 'an area of an inactive governorate is not selectable: ' || s;
  update public.governorates set active = true where id = 'giza';

  update public.areas set active = false where id = 'shoubra-el-kheima';
  s := gr_test.state_of($q$update public.student_profiles set area_id = 'shoubra-el-kheima'
                           where id = current_setting('gr.student')::uuid$q$);
  assert s = '23514', 'a student cannot newly choose an inactive area: ' || s;
  update public.areas set active = true where id = 'shoubra-el-kheima';

  -- ---------------------------------------------------------------- deletion
  perform gr_test.as_user('owner');
  set local role authenticated;
  assert gr_test.call($q$select public.admin_delete_geo('area', 'shoubra', 'mistake')$q$) ->> 'reason' = 'in_use', 'a used area cannot be deleted';
  assert gr_test.call($q$select public.admin_delete_geo('area', 'ain-shams', 'mistake')$q$) ->> 'reason' = 'in_use', 'an area with students cannot be deleted';
  assert gr_test.call($q$select public.admin_delete_geo('governorate', 'giza', 'mistake')$q$) ->> 'reason' = 'in_use', 'a governorate with areas cannot be deleted';
  assert gr_test.call($q$select public.admin_delete_geo('area', 'dokki', '')$q$) ->> 'reason' = 'reason_required', 'a reason is required';
  reset role;
  delete from public.branches where id = 'gr-giza-1';
  perform gr_test.as_user('owner');
  set local role authenticated;
  assert (select count(*) from public.areas where governorate_id = 'cairo' and name = 'Dokki') = 1;
  select id into s from public.areas where governorate_id = 'cairo' and name = 'Dokki';
  assert gr_test.call(format($q$select public.admin_delete_geo('area', %L, 'added by mistake')$q$, s)) ->> 'outcome' = 'saved',
    'an unused area is deleted';
  assert gr_test.call($q$select public.admin_delete_geo('area', 'dokki', 'added by mistake')$q$) ->> 'outcome' = 'saved',
    'the other unused area is deleted';
  assert gr_test.call($q$select public.admin_delete_geo('governorate', 'giza', 'added by mistake')$q$) ->> 'outcome' = 'saved',
    'an empty governorate is deleted';
  reset role;
  assert (select count(*) from public.audit_log where action in ('area_added', 'governorate_added', 'geo_deleted', 'geo_deactivated')) >= 5,
    'every change is audited';

  -- The older catalog function still adds an area through the governorate name.
  perform gr_test.as_user('owner');
  set local role authenticated;
  j := gr_test.call($q$select public.admin_save_catalog('area', null, '{"name":"Old Path","governorate":"Cairo"}'::jsonb)$q$);
  assert j ->> 'outcome' is not null and j ->> 'reason' is null, 'the older catalog path still works: ' || j::text;
  reset role;

  -- ---------------------------------------------------------------- public reading
  set local role anon;
  assert (select count(*) from public.areas where name_ar is not null) >= 3, 'anonymous visitors read the Arabic names';
  assert (select count(*) from public.governorates) >= 2, 'and the governorates';
  s := gr_test.state_of($q$insert into public.areas (id, name, governorate_id, sort_order) values ('gr-x', 'X', 'cairo', 9)$q$);
  assert s = '42501', 'no client can write areas: ' || s;
  reset role;

  -- ================================================================ real catalog
  assert (select count(*) from pg_policies where schemaname = 'public' and policyname = 'real_catalog_hides_fictional')
       = (select count(*) from information_schema.columns c
           join information_schema.tables t on t.table_schema = c.table_schema and t.table_name = c.table_name
          where c.table_schema = 'public' and c.column_name = 'is_demo' and t.table_type = 'BASE TABLE'),
    'every table with is_demo has the real-catalog policy';

  perform gr_test.real(false);
  set local role anon;
  assert (select count(*) from public.centers where is_demo) >= 1, 'the testing configuration sees fictional centers';
  reset role;

  perform gr_test.real(true);
  set local role anon;
  assert (select count(*) from public.centers where is_demo) = 0, 'real mode hides fictional centers';
  assert (select count(*) from public.centers where id = 'gr-real') = 1, 'real mode keeps real centers';
  assert (select count(*) from public.branches where is_demo) = 0, 'branches';
  assert (select count(*) from public.teachers where is_demo) = 0, 'teachers';
  assert (select count(*) from public.teachers where id = 'gr-rt') = 1, 'real teachers stay';
  assert (select count(*) from public.offerings where is_demo) = 0, 'classes';
  assert (select count(*) from public.group_booking_settings where is_demo) = 0, 'booking settings';
  assert (select count(*) from public.booking_periods p where exists (select 1 from public.offerings o where o.id = p.offering_id and o.is_demo)) = 0,
    'booking periods follow their class';
  reset role;

  -- A header that says anything else changes nothing.
  perform set_config('request.headers', '{"x-thanawia-catalog":"everything"}', true);
  set local role anon;
  assert (select count(*) from public.centers where is_demo) >= 1, 'only the value "real" hides';
  reset role;
  perform set_config('request.headers', 'not json', true);
  set local role anon;
  assert (select count(*) from public.centers where is_demo) >= 1, 'a malformed header is ignored';
  reset role;

  -- Administrator counts and lists.
  perform gr_test.as_user('owner');
  perform gr_test.real(false);
  set local role authenticated;
  j := gr_test.call($q$select public.admin_overview()$q$);
  n := (j -> 'metrics' ->> 'centers')::bigint;
  assert n >= 2, 'testing configuration counts every center';
  assert (gr_test.call($q$select public.admin_centers(null, 'all', 0, 50)$q$) ->> 'total')::int >= 2, 'testing list';
  reset role;

  perform gr_test.real(true);
  set local role authenticated;
  j := gr_test.call($q$select public.admin_overview()$q$);
  assert (j -> 'metrics' ->> 'centers')::bigint = (select count(*) from public.centers where not is_demo),
    'real mode counts only real centers';
  assert (j -> 'metrics' ->> 'teachers')::bigint = (select count(*) from public.teachers where not is_demo), 'teachers';
  assert (j -> 'metrics' ->> 'branches')::bigint = (select count(*) from public.branches where not is_demo), 'branches';
  assert (gr_test.call($q$select public.admin_centers(null, 'all', 0, 50)$q$) ->> 'total')::int = (select count(*) from public.centers where not is_demo),
    'the center list';
  assert not exists (select 1 from jsonb_array_elements(gr_test.call($q$select public.admin_centers(null, 'all', 0, 50)$q$) -> 'rows') r
                      where (r ->> 'is_demo')::boolean), 'no fictional row in the list';
  assert (gr_test.call($q$select public.admin_teachers(null, 'all', 0, 50)$q$) ->> 'total')::int = (select count(*) from public.teachers where not is_demo),
    'the teacher list';
  assert not exists (select 1 from jsonb_array_elements(gr_test.call($q$select public.admin_branches(null, null, 0, 50)$q$) -> 'rows') r
                      where (r ->> 'is_demo')::boolean), 'branches list';
  assert not exists (select 1 from jsonb_array_elements(gr_test.call($q$select public.admin_classes(null, null, 'all', 0, 50)$q$) -> 'rows') r
                      where (r ->> 'is_demo')::boolean), 'classes list';
  assert gr_test.call($q$select public.admin_registrations(null, 'all', null, 0, 50)$q$) ->> 'outcome' = 'page', 'registrations list runs';
  assert gr_test.call($q$select public.admin_bookings(null, 'all', null, 0, 50)$q$) ->> 'outcome' = 'page', 'bookings list runs';
  assert gr_test.call($q$select public.admin_report(current_date - 30, current_date, null, null)$q$) ->> 'outcome' is not null, 'report runs';
  reset role;
  perform gr_test.real(false);

  raise notice 'geography and real catalog tests passed';
end
$$;

rollback;
