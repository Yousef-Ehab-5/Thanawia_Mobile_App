-- Tests for migration 54 (link platforms). Everything is invented, starts with
-- "lp-" and is rolled back.
-- Look for the notice "link platform tests passed".

begin;

create schema lp_test;
grant usage on schema lp_test to anon, authenticated;
create function lp_test.as_user(who text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', current_setting('lp.' || who), 'role', 'authenticated', 'aal', 'aal2')::text, true);
end; $$;
create function lp_test.expect(j jsonb, wanted text, label text) returns jsonb language plpgsql as $$
begin
  if wanted is distinct from coalesce(j ->> 'reason', j ->> 'outcome') then
    raise exception '%: wanted %, got %', label, wanted, j;
  end if;
  return j;
end; $$;
create function lp_test.link(p_kind text) returns jsonb language sql as $$
  select l from jsonb_array_elements(public.teacher_profile_extras('lp-t') -> 'extras' -> 'links') l
   where l ->> 'kind' = p_kind
$$;
grant execute on all functions in schema lp_test to anon, authenticated;

do $$
declare
  names text[] := array['admin', 'teacher'];
  v_id uuid;
  i integer;
begin
  for i in 1..2 loop
    v_id := gen_random_uuid();
    insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
    values (v_id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            'lp-' || names[i] || '@example.test', now(), '{"full_name":"LP Account"}');
    perform set_config('lp.' || names[i], v_id::text, true);
  end loop;
  insert into public.role_grants (account_id, role, admin_level)
  values (current_setting('lp.admin')::uuid, 'thanawia_admin', 'staff');
  insert into public.teachers (id, name, main_subject_id, status) values
    ('lp-t', 'LP Teacher', 'physics', 'published');
  insert into public.role_grants (account_id, role, teacher_id)
  values (current_setting('lp.teacher')::uuid, 'teacher', 'lp-t');
  -- A link saved before this migration: no platform.
  insert into public.teacher_links (teacher_id, kind, label, url, status)
  values ('lp-t', 'lms', 'Old platform', 'https://learn.lp-school.org/x', 'approved');
end;
$$;

do $$
declare
  j jsonb;
begin
  set local role authenticated;
  perform lp_test.as_user('teacher');
  -- An earlier dashboard (four values) still works and changes nothing here.
  perform lp_test.expect(public.teacher_save_link('lp-t', 'lms', 'Old platform', 'https://learn.lp-school.org/x'),
                         'saved', 'same link, four values');
  if lp_test.link('lms') ->> 'status' <> 'approved' or lp_test.link('lms') ->> 'platform' is not null then
    raise exception 'an unchanged link lost its approval: %', lp_test.link('lms');
  end if;
  -- Logos only for the provider's own address.
  perform lp_test.expect(public.teacher_save_link('lp-t', 'lms', 'GC', 'https://classroom.google.com.evil.org/c',
                         'google_classroom'), 'platform_mismatch', 'look-alike classroom');
  perform lp_test.expect(public.teacher_save_link('lp-t', 'lms', 'Zoom', 'https://notzoom.us/j/1', 'zoom'),
                         'platform_mismatch', 'look-alike zoom');
  perform lp_test.expect(public.teacher_save_link('lp-t', 'lms', 'Teams', 'https://example.org/t', 'microsoft_teams'),
                         'platform_mismatch', 'not teams');
  perform lp_test.expect(public.teacher_save_link('lp-t', 'lms', 'X', 'https://example.org/t', 'edmodo'),
                         'invalid_platform', 'unknown platform');
  perform lp_test.expect(public.teacher_save_link('lp-t', 'lms', 'Zoom room', 'https://us02web.zoom.us/j/1', 'zoom'),
                         'saved', 'zoom');
  if lp_test.link('lms') ->> 'platform' <> 'zoom' or lp_test.link('lms') ->> 'status' <> 'pending' then
    raise exception 'zoom: %', lp_test.link('lms');
  end if;
  -- The address moves elsewhere and nothing is said: the logo does not follow.
  perform lp_test.expect(public.teacher_save_link('lp-t', 'lms', 'Zoom room', 'https://learn.lp-school.org/y'),
                         'saved', 'moved');
  if lp_test.link('lms') ->> 'platform' is not null then raise exception 'logo followed: %', lp_test.link('lms'); end if;
  perform lp_test.expect(public.teacher_save_link('lp-t', 'lms', 'Our Moodle', 'https://moodle.lp-school.org',
                         'moodle'), 'saved', 'moodle on own server');
  -- A platform means nothing on other kinds.
  perform lp_test.expect(public.teacher_save_link('lp-t', 'website', null, 'https://lp-school.org', 'zoom'),
                         'saved', 'website');
  if lp_test.link('website') ->> 'platform' is not null then raise exception 'platform on a website'; end if;
  perform lp_test.expect(public.teacher_save_link('lp-t', 'telegram', null, 'https://example.org/chan'),
                         'invalid_link', 'telegram elsewhere');
  j := lp_test.expect(public.teacher_save_link('lp-t', 'telegram', null, 't.me/lpteacher'), 'saved', 'telegram');
  if j ->> 'url' <> 'https://t.me/lpteacher' then raise exception 'telegram url: %', j; end if;
  perform lp_test.expect(public.teacher_save_link('lp-t', 'whatsapp', null, '010 1234 5678'), 'saved', 'whatsapp');

  -- A change of platform alone waits for review again.
  perform lp_test.as_user('admin');
  perform lp_test.expect(public.admin_save_teacher_link('lp-t', 'lms', 'Our Moodle', 'https://moodle.lp-school.org',
                         'moodle'), 'saved', 'admin approves');
  perform lp_test.as_user('teacher');
  perform lp_test.expect(public.teacher_save_link('lp-t', 'lms', 'Our Moodle', 'https://moodle.lp-school.org',
                         'own_platform'), 'saved', 'platform only');
  if lp_test.link('lms') ->> 'status' <> 'pending' then raise exception 'not reviewed again'; end if;

  reset role;
  set local role anon;
  -- Visitors see the platform of approved links only.
  if (select count(*) from public.teacher_links l where l.teacher_id = 'lp-t') <> 0 then
    raise exception 'a pending link is public';
  end if;
  reset role;
  update public.teacher_links set status = 'approved' where teacher_id = 'lp-t';
  set local role anon;
  if (select count(l.platform) from public.teacher_links l where l.teacher_id = 'lp-t') <> 1 then
    raise exception 'the platform is not readable';
  end if;
  reset role;
  raise notice 'link platform tests passed';
end;
$$;

rollback;
