-- Tests for 20261207000040_academic_reference_names.sql. Rolled back; ids and
-- emails start with "ar-". The names are placeholders for the test, not catalog
-- data. Look for the notice "academic reference tests passed".

begin;

create schema ar_test;
grant usage on schema ar_test to anon, authenticated;
create function ar_test.as_user(who text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('ar.' || who), 'role', 'authenticated', 'aal', 'aal2')::text, true);
end; $$;
create function ar_test.item(p_kind text, p_id text) returns jsonb language sql as $$
  select x from jsonb_array_elements(public.admin_catalog() -> p_kind) x where x ->> 'id' = p_id $$;
grant execute on all functions in schema ar_test to anon, authenticated;

do $$
declare
  names text[] := array['platform_owner', 'platform_staff', 'person'];
  ids uuid[] := array[gen_random_uuid(), gen_random_uuid(), gen_random_uuid()];
  i integer;
begin
  for i in 1..3 loop
    insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
    values (ids[i], '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            'ar-' || names[i] || '@example.test', now(), jsonb_build_object('full_name', 'Ar ' || names[i]));
    perform set_config('ar.' || names[i], ids[i]::text, true);
  end loop;
  insert into public.role_grants (account_id, role, admin_level) values
    (ids[1], 'thanawia_admin', 'owner'), (ids[2], 'thanawia_admin', 'staff');
end;
$$;

do $$
declare
  j jsonb;
  v_system text;
  v_other text;
  v_track text;
  v_kind text;
  -- "test" in Arabic letters, written as code points (finding 56).
  v_ar constant text := U&'\062A\062C\0631\0628\0629';
begin
  set local role authenticated;
  perform ar_test.as_user('platform_owner');

  -- 1. Arabic names are saved and read back for each kind.
  j := public.admin_save_catalog('system', null, jsonb_build_object('name', 'AR System', 'name_ar', v_ar));
  if j ->> 'outcome' <> 'saved' then raise exception 'system: %', j; end if;
  v_system := j ->> 'id';
  if ar_test.item('systems', v_system) ->> 'name_ar' <> v_ar then raise exception 'system name_ar'; end if;

  j := public.admin_save_catalog('track', null,
         jsonb_build_object('name', 'AR Track', 'system_id', v_system, 'name_ar', v_ar));
  v_track := j ->> 'id';
  if ar_test.item('tracks', v_track) ->> 'name_ar' <> v_ar then raise exception 'track name_ar: %', j; end if;

  j := public.admin_save_catalog('grade', null, jsonb_build_object('name', 'AR Grade', 'level', 91, 'name_ar', v_ar));
  if ar_test.item('grades', j ->> 'id') ->> 'name_ar' <> v_ar then raise exception 'grade name_ar: %', j; end if;

  j := public.admin_save_catalog('subject', null, jsonb_build_object('name', 'AR Subject', 'name_ar', v_ar));
  if ar_test.item('subjects', j ->> 'id') ->> 'name_ar' <> v_ar then raise exception 'subject name_ar: %', j; end if;

  -- 2. A rename that does not send the field keeps it; an empty one clears it.
  j := public.admin_save_catalog('system', v_system, jsonb_build_object('name', 'AR System 2'));
  if ar_test.item('systems', v_system) ->> 'name_ar' is distinct from v_ar then
    raise exception 'a rename lost the Arabic name';
  end if;
  j := public.admin_save_catalog('system', v_system, jsonb_build_object('name', 'AR System 2', 'name_ar', '  '));
  if ar_test.item('systems', v_system) ->> 'name_ar' is not null then raise exception 'not cleared'; end if;
  j := public.admin_save_catalog('system', v_system,
         jsonb_build_object('name', 'AR System 2', 'name_ar', repeat('x', 61)));
  if j ->> 'reason' is distinct from 'invalid_name' then raise exception 'long name: %', j; end if;

  -- 3. A track is offered only inside its own system.
  j := public.admin_save_catalog('system', null, jsonb_build_object('name', 'AR Other'));
  v_other := j ->> 'id';
  j := public.admin_save_catalog('track_option', null,
         jsonb_build_object('system_id', v_other, 'grade_id', 'secondary-2', 'track_id', v_track));
  if j ->> 'reason' is distinct from 'track_of_another_system' then raise exception 'wrong system: %', j; end if;
  j := public.admin_save_catalog('track_option', null,
         jsonb_build_object('system_id', v_system, 'grade_id', 'secondary-2', 'track_id', v_track));
  if j ->> 'outcome' <> 'saved' then raise exception 'own system: %', j; end if;

  -- 4. Everyone may read the names; only a platform owner may change them.
  reset role;
  set local role anon;
  if not exists (select 1 from public.academic_tracks where id = v_track and name_ar = v_ar) then
    raise exception 'a visitor cannot read the Arabic name';
  end if;
  reset role;
  set local role authenticated;
  foreach v_kind in array array['platform_staff', 'person'] loop
    perform ar_test.as_user(v_kind);
    j := public.admin_save_catalog('track', v_track, jsonb_build_object('name', 'Changed'));
    if j ->> 'outcome' = 'saved' then raise exception '% changed a name', v_kind; end if;
  end loop;
  reset role;
  if exists (select 1 from public.academic_tracks where id = v_track and name <> 'AR Track') then
    raise exception 'a name was changed';
  end if;
  raise notice 'academic reference tests passed';
end;
$$;

rollback;
