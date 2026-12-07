-- Academic reference data: Arabic names, and a track only in its own system.
--
-- 1. education_systems, grades, academic_tracks and subjects get an optional
--    Arabic name, entered by a platform owner in the Admin Dashboard. Nothing is
--    translated or filled in here.
-- 2. admin_catalog() returns it and admin_save_catalog() saves it (only when the
--    caller sends the field).
-- 3. admin_save_catalog() refuses to link a track to a grade of another
--    education system (it could be done before).
--
-- No row is changed or deleted. Function bodies are those of migrations 17 and
-- 21 with only these differences.

begin;

alter table public.education_systems
  add column name_ar text check (name_ar is null or char_length(btrim(name_ar)) between 1 and 60);
alter table public.grades
  add column name_ar text check (name_ar is null or char_length(btrim(name_ar)) between 1 and 60);
alter table public.academic_tracks
  add column name_ar text check (name_ar is null or char_length(btrim(name_ar)) between 1 and 60);
alter table public.subjects
  add column name_ar text check (name_ar is null or char_length(btrim(name_ar)) between 1 and 60);

create or replace function public.admin_catalog()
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
  return jsonb_build_object(
    'outcome', 'catalog',
    'areas', coalesce((select jsonb_agg(jsonb_build_object('id', a.id, 'name', a.name, 'governorate', a.governorate,
        'sort_order', a.sort_order, 'active', a.active,
        'used', (select count(*) from public.student_profiles p where p.area_id = a.id)
              + (select count(*) from public.branches b where b.area_id = a.id)) order by a.sort_order)
      from public.areas a), '[]'::jsonb),
    'systems', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name, 'name_ar', s.name_ar, 'active', s.active,
        'used', (select count(*) from public.student_profiles p where p.system_id = s.id)
              + (select count(*) from public.offerings o where o.system_id = s.id)) order by s.name)
      from public.education_systems s), '[]'::jsonb),
    'grades', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'name', x.name, 'name_ar', x.name_ar, 'level', x.level,
        'active', x.active,
        'used', (select count(*) from public.student_profiles p where p.grade_id = x.id)
              + (select count(*) from public.offering_grades og where og.grade_id = x.id)) order by x.level)
      from public.grades x), '[]'::jsonb),
    'tracks', coalesce((select jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'name_ar', t.name_ar, 'system_id', t.system_id,
        'active', t.active,
        'used', (select count(*) from public.student_profiles p where p.track_id = t.id)
              + (select count(*) from public.offerings o where t.id = any (o.track_ids))) order by t.system_id, t.name)
      from public.academic_tracks t), '[]'::jsonb),
    'track_options', coalesce((select jsonb_agg(jsonb_build_object('system_id', o.system_id, 'grade_id', o.grade_id,
        'track_id', o.track_id, 'active', o.active) order by o.system_id, o.grade_id, o.track_id)
      from public.track_options o), '[]'::jsonb),
    'subjects', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name, 'name_ar', s.name_ar,
        'curriculum_order', s.curriculum_order, 'active', s.active,
        'used', (select count(*) from public.offerings o where o.subject_id = s.id)
              + (select count(*) from public.teachers t where t.main_subject_id = s.id)) order by s.curriculum_order)
      from public.subjects s), '[]'::jsonb),
    'track_subjects', coalesce((select jsonb_agg(jsonb_build_object('track_id', x.track_id, 'subject_id', x.subject_id,
        'active', x.active) order by x.track_id, x.subject_id)
      from public.track_subjects x), '[]'::jsonb),
    'years', coalesce((select jsonb_agg(jsonb_build_object('id', y.id, 'label', y.label, 'starts_on', y.starts_on,
        'ends_on', y.ends_on, 'active', y.active,
        'used', (select count(*) from public.registrations r where r.academic_year_id = y.id)
              + (select count(*) from public.offerings o where o.academic_year_id = y.id)) order by y.starts_on)
      from public.academic_years y), '[]'::jsonb));
end;
$$;

create or replace function public.admin_save_catalog(p_kind text, p_id text, p_data jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate(true);
  v_name text := btrim(coalesce(p_data ->> 'name', p_data ->> 'label', ''));
  v_id text := p_id;
  v_new boolean := p_id is null;
  -- Sent only when the administrator's page has the field; empty clears it.
  v_has_ar boolean := coalesce(p_data ? 'name_ar', false);
  v_ar text := nullif(btrim(coalesce(p_data ->> 'name_ar', '')), '');
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if v_ar is not null and char_length(v_ar) > 60 then
    return jsonb_build_object('reason', 'invalid_name');
  end if;
  if p_kind not in ('track_option', 'track_subject') and char_length(v_name) not between 1 and 60 then
    return jsonb_build_object('reason', 'invalid_name');
  end if;
  if v_new and p_kind not in ('track_option', 'track_subject') then
    v_id := trim(both '-' from regexp_replace(lower(v_name), '[^a-z0-9]+', '-', 'g'));
    if v_id = '' then v_id := 'item'; end if;
    v_id := v_id || '-' || substr(md5(gen_random_uuid()::text), 1, 6);
  end if;
  begin
    case p_kind
      when 'area' then
        if v_new then
          insert into public.areas (id, name, governorate, sort_order)
          values (v_id, v_name, coalesce(nullif(btrim(p_data ->> 'governorate'), ''), 'Cairo'),
                  coalesce((p_data ->> 'sort_order')::int, (select coalesce(max(sort_order), 0) + 1 from public.areas)));
        else
          update public.areas set name = v_name,
                 governorate = coalesce(nullif(btrim(p_data ->> 'governorate'), ''), governorate) where id = v_id;
        end if;
      when 'system' then
        if v_new then insert into public.education_systems (id, name, name_ar) values (v_id, v_name, v_ar);
        else update public.education_systems set name = v_name,
               name_ar = case when v_has_ar then v_ar else name_ar end where id = v_id; end if;
      when 'grade' then
        if v_new then
          insert into public.grades (id, name, level, name_ar)
          values (v_id, v_name, (p_data ->> 'level')::int, v_ar);
        else update public.grades set name = v_name,
               name_ar = case when v_has_ar then v_ar else name_ar end where id = v_id; end if;
      when 'track' then
        if v_new then
          insert into public.academic_tracks (id, system_id, name, name_ar)
          values (v_id, p_data ->> 'system_id', v_name, v_ar);
        else update public.academic_tracks set name = v_name,
               name_ar = case when v_has_ar then v_ar else name_ar end where id = v_id; end if;
      when 'subject' then
        if v_new then
          insert into public.subjects (id, name, name_ar, curriculum_order)
          values (v_id, v_name, v_ar, coalesce((p_data ->> 'curriculum_order')::int,
                                         (select coalesce(max(curriculum_order), 0) + 1 from public.subjects)));
        else update public.subjects set name = v_name,
               name_ar = case when v_has_ar then v_ar else name_ar end where id = v_id; end if;
      when 'year' then
        if v_new then
          insert into public.academic_years (id, label, starts_on, ends_on)
          values (v_id, v_name, (p_data ->> 'starts_on')::date, (p_data ->> 'ends_on')::date);
        else update public.academic_years set label = v_name where id = v_id; end if;
      when 'track_option' then
        if not exists (select 1 from public.academic_tracks t
                        where t.id = p_data ->> 'track_id' and t.system_id = p_data ->> 'system_id') then
          return jsonb_build_object('reason', 'track_of_another_system');
        end if;
        insert into public.track_options (system_id, grade_id, track_id)
        values (p_data ->> 'system_id', p_data ->> 'grade_id', p_data ->> 'track_id')
        on conflict (system_id, grade_id, track_id) do update set active = true;
        v_id := concat_ws('|', p_data ->> 'system_id', p_data ->> 'grade_id', p_data ->> 'track_id');
      when 'track_subject' then
        insert into public.track_subjects (track_id, subject_id)
        values (p_data ->> 'track_id', p_data ->> 'subject_id')
        on conflict (track_id, subject_id) do update set active = true;
        v_id := concat_ws('|', p_data ->> 'track_id', p_data ->> 'subject_id');
      else
        return jsonb_build_object('reason', 'invalid_kind');
    end case;
  exception when others then
    return jsonb_build_object('reason', 'invalid_values');
  end;
  if not found and not v_new and p_kind not in ('track_option', 'track_subject') then
    return jsonb_build_object('reason', 'not_found');
  end if;
  perform public.admin_audit(case when v_new then 'create' else 'update' end, 'catalog_' || p_kind, v_id,
                             null, null, p_data);
  return jsonb_build_object('outcome', 'saved', 'id', v_id);
end;
$$;

commit;
