-- Tests for 20261208000042_subject_icons.sql. Rolled back; ids and emails start
-- with "si-". The names are placeholders for the test, not catalog data. Look
-- for the notice "subject icon tests passed".

begin;

create schema si_test;
grant usage on schema si_test to anon, authenticated;
create function si_test.as_user(who text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('si.' || who), 'role', 'authenticated', 'aal', 'aal2')::text, true);
end; $$;
create function si_test.subject(p_id text) returns jsonb language sql as $$
  select x from jsonb_array_elements(public.admin_catalog() -> 'subjects') x where x ->> 'id' = p_id $$;
grant execute on all functions in schema si_test to anon, authenticated;

do $$
declare
  names text[] := array['platform_owner', 'platform_staff'];
  ids uuid[] := array[gen_random_uuid(), gen_random_uuid()];
  i integer;
begin
  for i in 1..2 loop
    insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
    values (ids[i], '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            'si-' || names[i] || '@example.test', now(), jsonb_build_object('full_name', 'Si ' || names[i]));
    perform set_config('si.' || names[i], ids[i]::text, true);
  end loop;
  insert into public.role_grants (account_id, role, admin_level) values
    (ids[1], 'thanawia_admin', 'owner'), (ids[2], 'thanawia_admin', 'staff');
end;
$$;

do $$
declare
  j jsonb;
  v_id text;
begin
  set local role authenticated;
  perform si_test.as_user('platform_owner');

  -- 1. A new subject keeps the chosen icon; without one it has none.
  j := public.admin_save_catalog('subject', null, jsonb_build_object('name', 'SI Subject', 'icon_key', 'history'));
  if j ->> 'outcome' <> 'saved' then raise exception 'create: %', j; end if;
  v_id := j ->> 'id';
  if si_test.subject(v_id) ->> 'icon_key' is distinct from 'history' then raise exception 'icon not saved'; end if;
  j := public.admin_save_catalog('subject', null, jsonb_build_object('name', 'SI Plain'));
  if not (si_test.subject(j ->> 'id') ? 'icon_key') then raise exception 'icon_key not returned'; end if;
  if si_test.subject(j ->> 'id') ->> 'icon_key' is not null then raise exception 'unexpected icon'; end if;

  -- 2. A rename that does not send the field keeps it; another replaces it; an
  --    empty one clears it.
  j := public.admin_save_catalog('subject', v_id, jsonb_build_object('name', 'SI Subject 2'));
  if si_test.subject(v_id) ->> 'icon_key' is distinct from 'history' then raise exception 'rename lost the icon'; end if;
  j := public.admin_save_catalog('subject', v_id, jsonb_build_object('name', 'SI Subject 2', 'icon_key', 'globe'));
  if si_test.subject(v_id) ->> 'icon_key' is distinct from 'globe' then raise exception 'not replaced: %', j; end if;
  j := public.admin_save_catalog('subject', v_id, jsonb_build_object('name', 'SI Subject 2', 'icon_key', ''));
  if si_test.subject(v_id) ->> 'icon_key' is not null then raise exception 'not cleared: %', j; end if;

  -- 3. Only a short plain key is accepted.
  j := public.admin_save_catalog('subject', v_id, jsonb_build_object('name', 'SI Subject 2', 'icon_key', 'No Good!'));
  if j ->> 'reason' is distinct from 'invalid_icon' then raise exception 'bad key: %', j; end if;
  j := public.admin_save_catalog('subject', v_id, jsonb_build_object('name', 'SI Subject 2', 'icon_key', repeat('a', 31)));
  if j ->> 'reason' is distinct from 'invalid_icon' then raise exception 'long key: %', j; end if;

  -- 4. Still an owner action only.
  perform si_test.as_user('platform_staff');
  j := public.admin_save_catalog('subject', v_id, jsonb_build_object('name', 'SI Subject 3', 'icon_key', 'atom'));
  if j ->> 'outcome' is not distinct from 'saved' then raise exception 'staff saved: %', j; end if;

  reset role;
  raise notice 'subject icon tests passed';
end;
$$;

rollback;
