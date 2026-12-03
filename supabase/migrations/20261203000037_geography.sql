-- Geography management (Country -> Governorate -> Area), 3 Dec 2026.
--
-- WHY
-- Areas were three rows in the first migration and a constant list inside the
-- student app. The owner will add real regions, so geography becomes managed
-- data: an administrator adds governorates and areas (English and Arabic names,
-- order, optional coordinates), activates or deactivates them, and every
-- application reads the list from the database, so a new area reaches the apps
-- without a release.
--
-- WHAT
--   * countries (Egypt) and governorates, with Arabic names, order, active flag
--     and optional coordinates; areas gain an Arabic name, a parent governorate,
--     and optional coordinates. Every existing area keeps its id and every
--     existing reference (student profiles, branches) is untouched.
--   * areas.governorate (text) stays and is kept in step with the governorate
--     row by a trigger, so every existing query and function keeps working.
--   * a duplicate area name in one governorate (English or Arabic, ignoring case,
--     Arabic diacritics and letter variants) is refused by a unique index.
--   * an inactive area, or an area of an inactive governorate or country, cannot
--     be chosen for new records (the existing trigger is extended); records that
--     already use it keep working.
--   * administrator functions: read with usage counts, find similar names, save
--     governorate, save area, activate or deactivate, delete only when unused.
--     Writes are for platform owners (like the rest of the catalog), audited.
--   * nothing in this file is destructive; there is no way to delete an area or
--     governorate that anything refers to.
-- Arabic text is written as hexadecimal UTF-8 and decoded here, so the file is
-- plain ASCII (finding 56).

begin;

-- ---------------------------------------------------------------------------
-- Place-name normalization (case, Arabic diacritics and letter variants)
-- ---------------------------------------------------------------------------
create function public.normalize_place_name(p_text text)
returns text
language sql
immutable
set search_path = ''
as $$
  select btrim(regexp_replace(
           translate(
             regexp_replace(lower(coalesce(p_text, '')),
                            '[' || chr(1611) || '-' || chr(1618) || chr(1600) || ']', '', 'g'),
             chr(1571) || chr(1573) || chr(1570) || chr(1649) || chr(1577) || chr(1609),
             chr(1575) || chr(1575) || chr(1575) || chr(1575) || chr(1607) || chr(1610)),
           '[^[:alnum:]]+', ' ', 'g'))
$$;
revoke all on function public.normalize_place_name(text) from public, anon, authenticated;
grant execute on function public.normalize_place_name(text) to anon, authenticated;

-- ---------------------------------------------------------------------------
-- Countries and governorates
-- ---------------------------------------------------------------------------
create table public.countries (
  id text primary key check (id ~ '^[a-z0-9-]{2,40}$'),
  name text not null check (char_length(btrim(name)) between 1 and 60),
  name_ar text check (name_ar is null or char_length(btrim(name_ar)) between 1 and 60),
  sort_order integer not null default 1,
  active boolean not null default true
);

create table public.governorates (
  id text primary key check (id ~ '^[a-z0-9-]{2,60}$'),
  country_id text not null references public.countries (id),
  name text not null check (char_length(btrim(name)) between 1 and 60),
  name_ar text check (name_ar is null or char_length(btrim(name_ar)) between 1 and 60),
  sort_order integer not null default 1,
  active boolean not null default true,
  latitude double precision check (latitude is null or latitude between -90 and 90),
  longitude double precision check (longitude is null or longitude between -180 and 180),
  check ((latitude is null) = (longitude is null))
);
create index governorates_country_idx on public.governorates (country_id);
create unique index governorates_unique_name on public.governorates
  (country_id, public.normalize_place_name(name));
create unique index governorates_unique_name_ar on public.governorates
  (country_id, public.normalize_place_name(name_ar)) where name_ar is not null;

insert into public.countries (id, name, name_ar, sort_order)
values ('egypt', 'Egypt', convert_from(decode('d985d8b5d8b1', 'hex'), 'UTF8'), 1);

-- One governorate for every governorate name the existing areas carry.
insert into public.governorates (id, country_id, name, name_ar, sort_order)
select lower(regexp_replace(g.governorate, '[^A-Za-z0-9]+', '-', 'g')), 'egypt', g.governorate,
       case g.governorate when 'Cairo' then convert_from(decode('d8a7d984d982d8a7d987d8b1d8a9', 'hex'), 'UTF8') when 'Qalyubia' then convert_from(decode('d8a7d984d982d984d98ad988d8a8d98ad8a9', 'hex'), 'UTF8') end,
       row_number() over (order by min(g.sort_order))
  from public.areas g
 group by g.governorate;

-- ---------------------------------------------------------------------------
-- Areas: Arabic name, parent governorate, coordinates
-- ---------------------------------------------------------------------------
alter table public.areas
  add column name_ar text check (name_ar is null or char_length(btrim(name_ar)) between 1 and 60),
  add column governorate_id text references public.governorates (id),
  add column governorate_ar text,
  add column latitude double precision check (latitude is null or latitude between -90 and 90),
  add column longitude double precision check (longitude is null or longitude between -180 and 180),
  add check ((latitude is null) = (longitude is null)),
  add check (char_length(btrim(name)) between 1 and 60);

update public.areas a set governorate_id = g.id
  from public.governorates g where g.name = a.governorate;
update public.areas set name_ar = convert_from(decode('d8b4d8a8d8b1d8a7', 'hex'), 'UTF8') where id = 'shoubra' and name_ar is null;
update public.areas set name_ar = convert_from(decode('d8b4d8a8d8b1d8a720d8a7d984d8aed98ad985d8a9', 'hex'), 'UTF8') where id = 'shoubra-el-kheima' and name_ar is null;
update public.areas set name_ar = convert_from(decode('d8b9d98ad98620d8b4d985d8b3', 'hex'), 'UTF8') where id = 'ain-shams' and name_ar is null;
alter table public.areas alter column governorate_id set not null;
create index areas_governorate_idx on public.areas (governorate_id);
create unique index areas_unique_name on public.areas
  (governorate_id, public.normalize_place_name(name));
create unique index areas_unique_name_ar on public.areas
  (governorate_id, public.normalize_place_name(name_ar)) where name_ar is not null;

-- The text columns follow the governorate row (clients and older functions read them).
create function public.areas_follow_governorate()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  g public.governorates;
begin
  if new.governorate_id is null and nullif(btrim(coalesce(new.governorate, '')), '') is not null then
    select * into g from public.governorates x where lower(x.name) = lower(btrim(new.governorate)) limit 1;
    if not found then
      raise exception 'unknown governorate %', new.governorate using errcode = '23503';
    end if;
    new.governorate_id := g.id;
  else
    select * into g from public.governorates x where x.id = new.governorate_id;
    if not found then
      raise exception 'unknown governorate' using errcode = '23503';
    end if;
  end if;
  new.governorate := g.name;
  new.governorate_ar := g.name_ar;
  return new;
end
$$;
revoke all on function public.areas_follow_governorate() from public, anon, authenticated;
create trigger areas_follow_governorate before insert or update on public.areas
  for each row execute function public.areas_follow_governorate();

-- Renaming a governorate re-labels its areas.
create function public.governorates_relabel_areas()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (new.name, new.name_ar) is distinct from (old.name, old.name_ar) then
    update public.areas set governorate_id = governorate_id where governorate_id = new.id;
  end if;
  return new;
end
$$;
revoke all on function public.governorates_relabel_areas() from public, anon, authenticated;
create trigger governorates_relabel_areas after update on public.governorates
  for each row execute function public.governorates_relabel_areas();

update public.areas set governorate_id = governorate_id;  -- fills governorate_ar for the rows that exist

-- Public reading (like the other reference lists); no client write.
alter table public.countries enable row level security;
alter table public.governorates enable row level security;
create policy "reference lists are public" on public.countries
  for select to anon, authenticated using (true);
create policy "reference lists are public" on public.governorates
  for select to anon, authenticated using (true);
revoke all on public.countries, public.governorates from public, anon, authenticated;
grant select on public.countries, public.governorates to anon, authenticated;

-- ---------------------------------------------------------------------------
-- An inactive area (or governorate or country) cannot be chosen for new records
-- ---------------------------------------------------------------------------
create or replace function public.refuse_inactive_choices()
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
           when 'areas' then exists (select 1 from public.areas t
                                       join public.governorates g on g.id = t.governorate_id
                                       join public.countries y on y.id = g.country_id
                                      where t.id = j ->> c.k and not (t.active and g.active and y.active))
           when 'education_systems' then exists (select 1 from public.education_systems t where t.id = j ->> c.k and not t.active)
           when 'grades' then exists (select 1 from public.grades t where t.id = j ->> c.k and not t.active)
           when 'academic_tracks' then exists (select 1 from public.academic_tracks t where t.id = j ->> c.k and not t.active)
           else exists (select 1 from public.subjects t where t.id = j ->> c.k and not t.active)
         end
   limit 1;
  if bad is null and j ? 'academic_year_id' and j ->> 'academic_year_id' is not null
     and (j ->> 'academic_year_id') is distinct from (o ->> 'academic_year_id')
     and exists (select 1 from public.academic_years y where y.id = j ->> 'academic_year_id' and not y.active) then
    bad := 'academic_year_id';
  end if;
  if bad is null and j ? 'track_ids' and (j -> 'track_ids') is distinct from (o -> 'track_ids')
     and exists (select 1 from jsonb_array_elements_text(j -> 'track_ids') x(id)
                   join public.academic_tracks t on t.id = x.id
                  where not t.active and not coalesce(o -> 'track_ids', '[]'::jsonb) ? x.id) then
    bad := 'track_ids';
  end if;
  if bad is not null then
    raise exception '% is no longer offered', bad using errcode = '23514';
  end if;
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- Administrator functions
-- ---------------------------------------------------------------------------

-- Everything the Geography page shows, with how much each place is used.
create function public.admin_geography()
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
    'outcome', 'geography',
    'countries', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'name_ar', c.name_ar,
        'active', c.active, 'sort_order', c.sort_order) order by c.sort_order, c.name)
      from public.countries c), '[]'::jsonb),
    'governorates', coalesce((select jsonb_agg(jsonb_build_object('id', v.id, 'country_id', v.country_id,
        'name', v.name, 'name_ar', v.name_ar, 'active', v.active, 'sort_order', v.sort_order,
        'latitude', v.latitude, 'longitude', v.longitude,
        'areas', (select count(*) from public.areas a where a.governorate_id = v.id),
        'areas_active', (select count(*) from public.areas a where a.governorate_id = v.id and a.active),
        'centers', (select count(distinct b.center_id) from public.branches b
                      join public.areas a on a.id = b.area_id where a.governorate_id = v.id),
        'students', (select count(*) from public.student_profiles p
                       join public.areas a on a.id = p.area_id where a.governorate_id = v.id))
        order by v.sort_order, v.name)
      from public.governorates v), '[]'::jsonb),
    'areas', coalesce((select jsonb_agg(jsonb_build_object('id', a.id, 'governorate_id', a.governorate_id,
        'name', a.name, 'name_ar', a.name_ar, 'active', a.active, 'sort_order', a.sort_order,
        'latitude', a.latitude, 'longitude', a.longitude,
        'branches', (select count(*) from public.branches b where b.area_id = a.id),
        'centers', (select count(distinct b.center_id) from public.branches b where b.area_id = a.id),
        'centers_listed', (select count(distinct b.center_id) from public.branches b
                             join public.centers c on c.id = b.center_id
                            where b.area_id = a.id and b.status = 'published' and c.status = 'published'),
        'teachers', (select count(distinct o.teacher_id) from public.offerings o
                       join public.branches b on b.id = o.branch_id where b.area_id = a.id),
        'students', (select count(*) from public.student_profiles p where p.area_id = a.id))
        order by a.sort_order, a.name)
      from public.areas a), '[]'::jsonb));
end;
$$;
revoke all on function public.admin_geography() from public, anon, authenticated;
grant execute on function public.admin_geography() to authenticated;

-- Places with the same or a similar name, for the form to warn about before saving.
create function public.admin_find_similar_areas(p_governorate_id text, p_name text, p_name_ar text, p_exclude_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  n text := public.normalize_place_name(p_name);
  na text := public.normalize_place_name(p_name_ar);
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  return jsonb_build_object('outcome', 'similar', 'areas', coalesce((
    select jsonb_agg(jsonb_build_object('id', a.id, 'name', a.name, 'name_ar', a.name_ar,
             'governorate', a.governorate, 'same_governorate', a.governorate_id = p_governorate_id,
             'exact', (n <> '' and public.normalize_place_name(a.name) = n)
                   or (na <> '' and public.normalize_place_name(a.name_ar) = na))
           order by a.governorate_id = p_governorate_id desc, a.name)
      from public.areas a
     where a.id is distinct from p_exclude_id
       and ((n <> '' and (public.normalize_place_name(a.name) = n
              or (char_length(n) >= 4 and (public.normalize_place_name(a.name) like '%' || n || '%'
                                           or n like '%' || public.normalize_place_name(a.name) || '%'))))
         or (na <> '' and (public.normalize_place_name(a.name_ar) = na
              or (char_length(na) >= 3 and (public.normalize_place_name(a.name_ar) like '%' || na || '%'
                                            or na like '%' || public.normalize_place_name(a.name_ar) || '%')))))
  ), '[]'::jsonb));
end;
$$;
revoke all on function public.admin_find_similar_areas(text, text, text, text) from public, anon, authenticated;
grant execute on function public.admin_find_similar_areas(text, text, text, text) to authenticated;

create function public.admin_save_governorate(p_id text, p_data jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate(true);
  v_new boolean := p_id is null;
  v_id text := p_id;
  v_name text := btrim(coalesce(p_data ->> 'name', ''));
  v_ar text := nullif(btrim(coalesce(p_data ->> 'name_ar', '')), '');
  v_country text := coalesce(nullif(btrim(coalesce(p_data ->> 'country_id', '')), ''), 'egypt');
  v_lat double precision;
  v_lng double precision;
  v_sort integer;
  v_base text;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if char_length(v_name) not between 1 and 60 then return jsonb_build_object('reason', 'invalid_name'); end if;
  if v_ar is not null and char_length(v_ar) > 60 then return jsonb_build_object('reason', 'invalid_name'); end if;
  if not exists (select 1 from public.countries c where c.id = v_country) then
    return jsonb_build_object('reason', 'unknown_country');
  end if;
  begin
    v_lat := nullif(btrim(coalesce(p_data ->> 'latitude', '')), '')::double precision;
    v_lng := nullif(btrim(coalesce(p_data ->> 'longitude', '')), '')::double precision;
    v_sort := nullif(btrim(coalesce(p_data ->> 'sort_order', '')), '')::integer;
  exception when others then
    return jsonb_build_object('reason', 'invalid_number');
  end;
  if (v_lat is null) <> (v_lng is null) or v_lat not between -90 and 90 or v_lng not between -180 and 180 then
    return jsonb_build_object('reason', 'invalid_coordinates');
  end if;
  if not v_new and not exists (select 1 from public.governorates x where x.id = v_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if exists (select 1 from public.governorates x
              where x.country_id = v_country and x.id is distinct from v_id
                and (public.normalize_place_name(x.name) = public.normalize_place_name(v_name)
                     or (v_ar is not null and public.normalize_place_name(x.name_ar) = public.normalize_place_name(v_ar)))) then
    return jsonb_build_object('reason', 'duplicate_name');
  end if;
  if v_new then
    v_base := trim(both '-' from regexp_replace(lower(v_name), '[^a-z0-9]+', '-', 'g'));
    if char_length(v_base) < 2 then v_base := 'governorate'; end if;
    v_id := v_base;
    if exists (select 1 from public.governorates x where x.id = v_id) then
      v_id := v_base || '-' || substr(md5(gen_random_uuid()::text), 1, 6);
    end if;
    insert into public.governorates (id, country_id, name, name_ar, sort_order, latitude, longitude)
    values (v_id, v_country, v_name, v_ar,
            coalesce(v_sort, (select coalesce(max(x.sort_order), 0) + 1 from public.governorates x)), v_lat, v_lng);
  else
    update public.governorates set name = v_name, name_ar = v_ar, country_id = v_country,
           sort_order = coalesce(v_sort, sort_order), latitude = v_lat, longitude = v_lng
     where id = v_id;
  end if;
  perform public.admin_audit(case when v_new then 'governorate_added' else 'governorate_edited' end,
                             'governorate', v_id, null, null,
                             jsonb_build_object('name', v_name, 'name_ar', v_ar));
  return jsonb_build_object('outcome', 'saved', 'id', v_id);
exception when unique_violation then
  return jsonb_build_object('reason', 'duplicate_name');
end;
$$;
revoke all on function public.admin_save_governorate(text, jsonb) from public, anon, authenticated;
grant execute on function public.admin_save_governorate(text, jsonb) to authenticated;

create function public.admin_save_area(p_id text, p_data jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate(true);
  v_new boolean := p_id is null;
  v_id text := p_id;
  v_name text := btrim(coalesce(p_data ->> 'name', ''));
  v_ar text := nullif(btrim(coalesce(p_data ->> 'name_ar', '')), '');
  v_gov text := nullif(btrim(coalesce(p_data ->> 'governorate_id', '')), '');
  v_lat double precision;
  v_lng double precision;
  v_sort integer;
  v_base text;
  v_old public.areas;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if char_length(v_name) not between 1 and 60 then return jsonb_build_object('reason', 'invalid_name'); end if;
  if v_ar is not null and char_length(v_ar) > 60 then return jsonb_build_object('reason', 'invalid_name'); end if;
  begin
    v_lat := nullif(btrim(coalesce(p_data ->> 'latitude', '')), '')::double precision;
    v_lng := nullif(btrim(coalesce(p_data ->> 'longitude', '')), '')::double precision;
    v_sort := nullif(btrim(coalesce(p_data ->> 'sort_order', '')), '')::integer;
  exception when others then
    return jsonb_build_object('reason', 'invalid_number');
  end;
  if (v_lat is null) <> (v_lng is null) or v_lat not between -90 and 90 or v_lng not between -180 and 180 then
    return jsonb_build_object('reason', 'invalid_coordinates');
  end if;
  if not v_new then
    select * into v_old from public.areas a where a.id = v_id;
    if not found then return jsonb_build_object('reason', 'not_found'); end if;
    v_gov := coalesce(v_gov, v_old.governorate_id);
  end if;
  if v_gov is null or not exists (select 1 from public.governorates x where x.id = v_gov) then
    return jsonb_build_object('reason', 'unknown_governorate');
  end if;
  if v_new and exists (select 1 from public.governorates x
                         join public.countries c on c.id = x.country_id
                        where x.id = v_gov and not (x.active and c.active)) then
    return jsonb_build_object('reason', 'governorate_inactive');
  end if;
  -- An area that people or branches already use keeps its governorate.
  if not v_new and v_gov is distinct from v_old.governorate_id
     and (exists (select 1 from public.branches b where b.area_id = v_id)
          or exists (select 1 from public.student_profiles p where p.area_id = v_id)) then
    return jsonb_build_object('reason', 'in_use');
  end if;
  if exists (select 1 from public.areas x
              where x.governorate_id = v_gov and x.id is distinct from v_id
                and (public.normalize_place_name(x.name) = public.normalize_place_name(v_name)
                     or (v_ar is not null and public.normalize_place_name(x.name_ar) = public.normalize_place_name(v_ar)))) then
    return jsonb_build_object('reason', 'duplicate_name');
  end if;
  if v_new then
    v_base := trim(both '-' from regexp_replace(lower(v_name), '[^a-z0-9]+', '-', 'g'));
    if char_length(v_base) < 2 then v_base := 'area'; end if;
    v_id := v_base;
    if exists (select 1 from public.areas x where x.id = v_id) then
      v_id := v_base || '-' || substr(md5(gen_random_uuid()::text), 1, 6);
    end if;
    insert into public.areas (id, name, name_ar, governorate_id, sort_order, latitude, longitude)
    values (v_id, v_name, v_ar, v_gov,
            coalesce(v_sort, (select coalesce(max(x.sort_order), 0) + 1 from public.areas x)), v_lat, v_lng);
  else
    update public.areas set name = v_name, name_ar = v_ar, governorate_id = v_gov,
           sort_order = coalesce(v_sort, sort_order), latitude = v_lat, longitude = v_lng
     where id = v_id;
  end if;
  perform public.admin_audit(case when v_new then 'area_added' else 'area_edited' end, 'area', v_id, null, null,
                             jsonb_build_object('name', v_name, 'name_ar', v_ar, 'governorate_id', v_gov));
  return jsonb_build_object('outcome', 'saved', 'id', v_id);
exception when unique_violation then
  return jsonb_build_object('reason', 'duplicate_name');
end;
$$;
revoke all on function public.admin_save_area(text, jsonb) from public, anon, authenticated;
grant execute on function public.admin_save_area(text, jsonb) to authenticated;

create function public.admin_set_geo_active(p_kind text, p_id text, p_active boolean, p_reason text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate(true);
  n integer;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if p_kind not in ('country', 'governorate', 'area') or p_active is null then
    return jsonb_build_object('reason', 'invalid_kind');
  end if;
  if p_kind = 'country' then
    update public.countries set active = p_active where id = p_id;
  elsif p_kind = 'governorate' then
    update public.governorates set active = p_active where id = p_id;
  else
    update public.areas set active = p_active where id = p_id;
  end if;
  get diagnostics n = row_count;
  if n = 0 then return jsonb_build_object('reason', 'not_found'); end if;
  perform public.admin_audit(case when p_active then 'geo_activated' else 'geo_deactivated' end,
                             p_kind, p_id, null, p_reason, '{}'::jsonb);
  return jsonb_build_object('outcome', 'saved');
end;
$$;
revoke all on function public.admin_set_geo_active(text, text, boolean, text) from public, anon, authenticated;
grant execute on function public.admin_set_geo_active(text, text, boolean, text) to authenticated;

-- Removing a place that was added by mistake: only when nothing refers to it.
create function public.admin_delete_geo(p_kind text, p_id text, p_reason text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate(true);
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if char_length(btrim(coalesce(p_reason, ''))) < 3 then return jsonb_build_object('reason', 'reason_required'); end if;
  if p_kind = 'area' then
    if not exists (select 1 from public.areas where id = p_id) then return jsonb_build_object('reason', 'not_found'); end if;
    if exists (select 1 from public.branches where area_id = p_id)
       or exists (select 1 from public.student_profiles where area_id = p_id) then
      return jsonb_build_object('reason', 'in_use');
    end if;
    delete from public.areas where id = p_id;
  elsif p_kind = 'governorate' then
    if not exists (select 1 from public.governorates where id = p_id) then return jsonb_build_object('reason', 'not_found'); end if;
    if exists (select 1 from public.areas where governorate_id = p_id) then
      return jsonb_build_object('reason', 'in_use');
    end if;
    delete from public.governorates where id = p_id;
  else
    return jsonb_build_object('reason', 'invalid_kind');
  end if;
  perform public.admin_audit('geo_deleted', p_kind, p_id, null, p_reason, '{}'::jsonb);
  return jsonb_build_object('outcome', 'saved');
end;
$$;
revoke all on function public.admin_delete_geo(text, text, text) from public, anon, authenticated;
grant execute on function public.admin_delete_geo(text, text, text) to authenticated;

-- The older catalog functions keep working for areas through the governorate name
-- (the trigger resolves it); the Geography page is the way to manage them.

commit;
