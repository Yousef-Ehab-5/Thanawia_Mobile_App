-- What visitors and accounts without a role can read and call (after migration 49).
-- Rolled back; changes nothing. A new column or function that widens the public
-- surface should fail here until it is reviewed.
begin;

do $$
declare
  hidden constant jsonb := jsonb_build_object(
    'teachers', array['account_id', 'verification_note', 'verified_by', 'suspension_reason',
                      'status_before_suspension', 'archived_by', 'archive_reason'],
    'centers', array['verification_note', 'verified_by', 'suspension_reason', 'status_before_suspension'],
    'offerings', array['classified_by'],
    'teacher_center_affiliations', array['requested_by', 'decided_by'],
    'group_booking_settings', array['agreement_reference']);
  private constant text[] := array[
    'class_private', 'class_proposals', 'class_booking_authorizations', 'class_booking_events',
    'center_registration_authorizations', 'teacher_agreements', 'review_authorship'];
  t text;
  c text;
  role_name text;
  names text;
begin
  foreach role_name in array array['anon', 'authenticated'] loop
    for t in select jsonb_object_keys(hidden) loop
      for c in select jsonb_array_elements_text(hidden -> t) loop
        if has_column_privilege(role_name, 'public.' || t, c, 'select') then
          raise exception '% can read %.%', role_name, t, c;
        end if;
      end loop;
    end loop;
    foreach t in array private loop
      if has_any_column_privilege(role_name, 'public.' || t, 'select') then
        raise exception '% can read the private table %', role_name, t;
      end if;
    end loop;
    -- Writes go through functions only.
    select string_agg(k.relname, ', ') into names
      from pg_class k join pg_namespace n on n.oid = k.relnamespace
     where n.nspname = 'public' and k.relkind in ('r', 'v', 'm')
       and has_table_privilege(role_name, k.oid, 'insert, update, delete, truncate');
    if names is not null then raise exception '% can write: %', role_name, names; end if;
  end loop;

  select string_agg(p.proname, ', ' order by p.proname) into names
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.prosecdef and p.prorettype <> 'trigger'::regtype
     and has_function_privilege('anon', p.oid, 'execute');
  if names is distinct from 'class_booking_states, group_availability, registration_policy_visible' then
    raise exception 'privileged functions a visitor can call: %', names;
  end if;
  raise notice 'public exposure: columns, writes and visitor functions are as reviewed';
end;
$$;

-- A signed-in account with no role gets nothing from any administrator, center
-- or teacher function.
insert into auth.users (id, email)
  values ('00000000-0000-4000-8000-00000000beef', 'exposure-probe@example.test');
select set_config('request.jwt.claims',
  '{"sub":"00000000-0000-4000-8000-00000000beef","role":"authenticated","aal":"aal2"}', true);
set local role authenticated;

do $$
declare
  f record;
  answer jsonb;
  checked integer := 0;
begin
  for f in
    select p.proname,
           coalesce((select string_agg('null::' || format_type(a.t, null), ', ' order by a.o)
                       from unnest(p.proargtypes::oid[]) with ordinality a(t, o)), '') as args
      from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.prosecdef and p.prorettype <> 'trigger'::regtype
       and p.proname ~ '^(admin|center|teacher)_'
       and has_function_privilege('authenticated', p.oid, 'execute')
  loop
    answer := null;
    begin
      execute format('select to_jsonb(x) from public.%I(%s) x limit 1', f.proname, f.args) into answer;
    exception when insufficient_privilege then
      answer := null;
    end;
    if answer is not null
       and coalesce(answer ->> 'reason', '') <> 'not_found'
       and answer <> '{"is_admin": false}'::jsonb then
      raise exception '% answered an account without a role: %', f.proname, left(answer::text, 200);
    end if;
    checked := checked + 1;
  end loop;
  if checked < 100 then raise exception 'only % functions checked', checked; end if;
  raise notice 'public exposure: % role functions refused an account without a role', checked;
end;
$$;

rollback;
