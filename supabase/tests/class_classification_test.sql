-- Tests for 20261129000021_class_classification.sql. Everything is rolled
-- back; ids start with "cc-". Look for the notice "class classification tests
-- passed".

begin;

create schema cc_test;
grant usage on schema cc_test to anon, authenticated;
create function cc_test.call(stmt text) returns jsonb language plpgsql as $$
declare j jsonb; begin execute stmt into j; return j; end; $$;
create function cc_test.state_of(stmt text) returns text language plpgsql as $$
begin execute stmt; return '00000'; exception when others then return sqlstate; end; $$;
create function cc_test.as_user(who text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('cc.' || who), 'role', 'authenticated', 'aal', 'aal2')::text, true);
end; $$;
-- The classification check for one class shape (system, grades, scope, tracks, subject).
create function cc_test.problem(sys text, grades text[], scope text, tracks text[], subj text)
returns text language sql as $$
  select public.class_classification_problem(sys, grades, scope, tracks, subj, current_setting('cc.year'))
$$;
grant execute on all functions in schema cc_test to anon, authenticated;

do $$
declare
  names text[] := array['owner_a', 'owner_b', 'teacher', 'admin', 'student'];
  ids uuid[] := array[gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid()];
  born text := (current_date - interval '16 years')::date::text;
  i integer;
begin
  for i in 1..5 loop
    insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
    values (ids[i], '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            'cc-' || names[i] || '@example.test', now(),
            jsonb_build_object('first_name', 'Cc', 'second_name', 'Test', 'last_name', initcap(names[i]),
              'date_of_birth', born, 'area_id', 'shoubra', 'system_id', 'thanaweya-amma',
              'grade_id', 'secondary-3', 'track_id', 'ta-science'));
    perform set_config('cc.' || names[i], ids[i]::text, true);
  end loop;
  insert into public.academic_years (id, label, starts_on, ends_on)
  values ('cc-past', 'Past', '2000-09-01', '2001-08-31');
  perform set_config('cc.year', (select y.id from public.academic_years y
                                  where current_date between y.starts_on and y.ends_on), true);
  insert into public.centers (id, name, status, is_demo) values
    ('cc-a', 'CC A', 'published', true), ('cc-b', 'CC B', 'published', true);
  insert into public.branches (id, center_id, name, area_id, status, verified_on, is_demo) values
    ('cc-a-1', 'cc-a', 'A one', 'shoubra', 'published', current_date, true);
  insert into public.teachers (id, name, main_subject_id, status, is_demo, account_id) values
    ('cc-t', 'CC Teacher', 'physics', 'published', true, ids[3]);
  insert into public.teacher_center_affiliations (teacher_id, center_id, status) values ('cc-t', 'cc-a', 'active');
  insert into public.role_grants (account_id, role, center_id) values
    (ids[1], 'center_owner', 'cc-a'), (ids[2], 'center_owner', 'cc-b');
  insert into public.role_grants (account_id, role, teacher_id) values (ids[3], 'teacher', 'cc-t');
  insert into public.role_grants (account_id, role, admin_level) values (ids[4], 'thanawia_admin', 'staff');
  -- A legacy class, listed before classification existed.
  insert into public.offerings (id, teacher_id, branch_id, subject_id, status, verified_on, is_demo,
                                price_piasters, price_unit, price_verified_on)
  values ('cc-legacy', 'cc-t', 'cc-a-1', 'physics', 'published', current_date, true, 10000, 'per_session', current_date);
  insert into public.offering_grades values ('cc-legacy', 'secondary-3');
end;
$$;

do $$
declare
  j jsonb;
  new_id text;
begin
  -- The rules come from the catalog tables.
  if cc_test.problem('no-such-system', array['secondary-3'], 'all', '{}', 'physics') <> 'invalid_system'
     or cc_test.problem('thanaweya-amma', '{}', 'none', '{}', 'physics') <> 'invalid_grades'
     or cc_test.problem('thanaweya-amma', array['secondary-3'], 'all', '{}', 'no-subject') <> 'invalid_subject'
     or public.class_classification_problem('thanaweya-amma', array['secondary-1'], 'none', '{}', 'physics', 'cc-past') <> 'invalid_year'
     or cc_test.problem('thanaweya-amma', array['secondary-3'], 'none', '{}', 'physics') <> 'tracks_required'
     or cc_test.problem('thanaweya-amma', array['secondary-1'], 'all', '{}', 'physics') <> 'tracks_not_applicable'
     or cc_test.problem('thanaweya-amma', array['secondary-3'], 'listed', array['eb-business'], 'math') <> 'invalid_tracks'
     or cc_test.problem('thanaweya-amma', array['secondary-3'], 'listed', array['ta-scientific'], 'physics') <> 'invalid_tracks'
     or cc_test.problem('thanaweya-amma', array['secondary-2', 'secondary-3'], 'listed', array['ta-science'], 'physics') <> 'tracks_missing_for_grade'
     or cc_test.problem('thanaweya-amma', array['secondary-3'], 'listed', array['ta-mathematics'], 'biology') <> 'subject_not_in_tracks'
     or cc_test.problem('thanaweya-amma', array['secondary-3'], 'listed', array['ta-science', 'ta-science'], 'physics') <> 'invalid_tracks'
     or cc_test.problem('thanaweya-amma', array['secondary-3'], 'other', '{}', 'physics') <> 'invalid_track_scope' then
    raise exception 'a wrong combination was accepted';
  end if;
  if cc_test.problem('thanaweya-amma', array['secondary-1'], 'none', '{}', 'biology') is not null
     or cc_test.problem('thanaweya-amma', array['secondary-3'], 'all', '{}', 'biology') is not null
     or cc_test.problem('thanaweya-amma', array['secondary-3'], 'listed', array['ta-science', 'ta-mathematics'], 'physics') is not null
     -- Scientific (Secondary 2) has no subject list: any subject.
     or cc_test.problem('thanaweya-amma', array['secondary-2'], 'listed', array['ta-scientific'], 'biology') is not null
     or cc_test.problem('egyptian-baccalaureate', array['secondary-3'], 'listed', array['eb-business'], 'math') is not null then
    raise exception 'a valid combination was refused';
  end if;

  -- Anyone reads the choices (catalog only, years not ended).
  set local role anon;
  j := public.class_catalog();
  if j ->> 'outcome' <> 'catalog' or jsonb_array_length(j -> 'systems') < 2
     or (j -> 'years') @> '[{"id": "cc-past"}]'
     or not (j -> 'years') @> jsonb_build_array(jsonb_build_object('id', current_setting('cc.year'))) then
    raise exception 'class catalog: %', j;
  end if;
  reset role;

  -- Saving with a classification: members only, one transaction.
  set local role authenticated;
  perform cc_test.as_user('owner_b');
  j := cc_test.call($q$select public.center_save_class('cc-a', null, 'cc-t', 'cc-a-1', 'physics', 'G', 20000,
         'per_session', array['secondary-3'], 'thanaweya-amma', 'listed', array['ta-science'], current_setting('cc.year'))$q$);
  if j ->> 'reason' <> 'not_found' then raise exception 'another center saved: %', j; end if;
  perform cc_test.as_user('owner_a');
  j := cc_test.call($q$select public.center_save_class('cc-a', null, 'cc-t', 'cc-a-1', 'physics', 'G', 20000,
         'per_session', array['secondary-3'], 'thanaweya-amma', 'none', '{}', current_setting('cc.year'))$q$);
  if j ->> 'reason' <> 'tracks_required' then raise exception 'invalid saved: %', j; end if;
  reset role;
  if exists (select 1 from public.offerings where group_label = 'G' and teacher_id = 'cc-t') then
    raise exception 'a refused class was half saved';
  end if;
  set local role authenticated;
  perform cc_test.as_user('owner_a');
  j := cc_test.call($q$select public.center_save_class('cc-a', null, 'cc-t', 'cc-a-1', 'physics', 'G', 20000,
         'per_session', array['secondary-3'], 'thanaweya-amma', 'listed', array['ta-science', 'ta-mathematics'], current_setting('cc.year'))$q$);
  if j ->> 'outcome' <> 'saved' then raise exception 'save: %', j; end if;
  new_id := j ->> 'offering_id';
  perform set_config('cc.new', new_id, true);
  j := cc_test.call(format($q$select public.center_set_slots(%L, '[{"day":"sunday","start":"10:00","end":"11:00"}]')$q$, new_id));
  j := cc_test.call(format('select public.center_set_offering_status(%L, %L)', new_id, 'published'));
  if j ->> 'outcome' <> 'saved' then raise exception 'publish classified: %', j; end if;

  -- The legacy class stays listed and unclassified; a draft made the old way
  -- cannot be listed until it is classified.
  j := cc_test.call($q$select public.center_save_offering('cc-a', null, 'cc-t', 'cc-a-1', 'physics', 'Old way', 20000,
         'per_session', array['secondary-3'])$q$);
  perform set_config('cc.old', j ->> 'offering_id', true);
  j := cc_test.call(format($q$select public.center_set_slots(%L, '[{"day":"monday","start":"10:00","end":"11:00"}]')$q$, current_setting('cc.old')));
  j := cc_test.call(format('select public.center_set_offering_status(%L, %L)', current_setting('cc.old'), 'published'));
  if j ->> 'reason' <> 'not_classified' then raise exception 'unclassified listed: %', j; end if;
  reset role;
  if (select status from public.offerings where id = 'cc-legacy') <> 'published'
     or (select system_id from public.offerings where id = 'cc-legacy') is not null then
    raise exception 'legacy class changed';
  end if;

  -- The public reads the classification of listed classes.
  set local role anon;
  if (select system_id || '|' || track_scope || '|' || array_to_string(track_ids, ',') || '|' || academic_year_id
        from public.offerings where id = current_setting('cc.new'))
     <> 'thanaweya-amma|listed|ta-mathematics,ta-science|' || current_setting('cc.year') then
    raise exception 'public read of the classification';
  end if;
  reset role;

  -- The teacher sees it; the administrator reviews legacy classes.
  set local role authenticated;
  perform cc_test.as_user('teacher');
  j := cc_test.call($q$select public.teacher_classes('cc-t')$q$);
  if not (j -> 'classes') @> jsonb_build_array(jsonb_build_object('offering_id', current_setting('cc.new'),
            'classification', jsonb_build_object('classified', true, 'system_id', 'thanaweya-amma')))
     or not (j -> 'classes') @> '[{"offering_id": "cc-legacy", "classification": {"classified": false}}]' then
    raise exception 'teacher classes: %', j;
  end if;
  perform cc_test.as_user('admin');
  j := cc_test.call($q$select public.admin_classes('CC Teacher', null, 'unclassified', 0, 50)$q$);
  if not (j -> 'rows') @> '[{"id": "cc-legacy"}]' or (j -> 'rows') @> jsonb_build_array(jsonb_build_object('id', current_setting('cc.new')))
     or not (j -> 'rows' -> 0 -> 'suggestions') @> '[{"system_id": "thanaweya-amma", "needs_tracks": true}]' then
    raise exception 'admin unclassified list: %', j;
  end if;
  j := cc_test.call($q$select public.admin_classify_offering('cc-legacy', 'thanaweya-amma', 'listed', array['ta-science'], current_setting('cc.year'), '')$q$);
  if j ->> 'reason' <> 'reason_required' then raise exception 'classify without reason: %', j; end if;
  j := cc_test.call($q$select public.admin_classify_offering('cc-legacy', 'thanaweya-amma', 'listed', array['ta-literary'], current_setting('cc.year'), 'Checked with the center')$q$);
  if j ->> 'reason' <> 'subject_not_in_tracks' then raise exception 'invalid admin classification: %', j; end if;
  j := cc_test.call($q$select public.admin_classify_offering('cc-legacy', 'thanaweya-amma', 'listed', array['ta-science'], current_setting('cc.year'), 'Checked with the center')$q$);
  if j ->> 'outcome' <> 'saved' then raise exception 'admin classify: %', j; end if;
  perform cc_test.as_user('owner_a');
  j := cc_test.call($q$select public.admin_classify_offering('cc-legacy', 'thanaweya-amma', 'all', '{}', current_setting('cc.year'), 'x y z')$q$);
  if j ->> 'reason' <> 'not_found' then raise exception 'a center used the admin review: %', j; end if;
  reset role;
  if not exists (select 1 from public.audit_log where action = 'classify' and entity_id = 'cc-legacy'
                   and reason = 'Checked with the center')
     or not exists (select 1 from public.audit_log where action = 'classify' and entity_id = current_setting('cc.new')) then
    raise exception 'classification not audited';
  end if;

  -- Turned-off catalog items: refused for new choices, kept on old ones.
  update public.academic_tracks set active = false where id = 'ta-mathematics';
  set local role authenticated;
  perform cc_test.as_user('owner_a');
  j := cc_test.call($q$select public.center_save_class('cc-a', null, 'cc-t', 'cc-a-1', 'physics', 'H', 20000,
         'per_session', array['secondary-3'], 'thanaweya-amma', 'listed', array['ta-mathematics'], current_setting('cc.year'))$q$);
  if j ->> 'reason' <> 'invalid_tracks' then raise exception 'inactive track chosen: %', j; end if;
  reset role;
  if cc_test.state_of(format($q$update public.offerings set track_ids = array['ta-mathematics'] where id = %L$q$, 'cc-legacy')) <> '23514' then
    raise exception 'inactive track written directly';
  end if;
  update public.offerings set group_label = 'Still fine' where id = current_setting('cc.new');
  update public.academic_tracks set active = true where id = 'ta-mathematics';

  -- Clients never write the classification directly.
  set local role authenticated;
  perform cc_test.as_user('owner_a');
  if cc_test.state_of(format($q$update public.offerings set system_id = null where id = %L$q$, current_setting('cc.new'))) <> '42501' then
    raise exception 'a client wrote the classification';
  end if;
  reset role;
  raise notice 'class classification tests passed';
end;
$$;

rollback;
