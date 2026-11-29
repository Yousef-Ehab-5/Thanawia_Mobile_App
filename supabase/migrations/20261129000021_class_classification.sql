-- Thanawia: education classification of classes (Phase 7A).
--
-- A class (offering) now names its education system, academic year and track
-- scope next to its subject and grades:
--   track_scope = 'none'   the chosen grades have no tracks in that system;
--               = 'all'    open to every track of the chosen grades;
--               = 'listed' only the tracks in track_ids.
-- Every combination is checked against the catalog tables (no rule is written
-- in code): the system, grades, subject and year must be active (the year not
-- ended); tracks are required exactly when a chosen grade has track options in
-- the system; a listed track must be an option of a chosen grade; the subject
-- must be on each listed track's subject list (a track with no list allows any
-- subject). See class_classification_problem().
--
-- Legacy classes keep system_id null ("unclassified"): nothing is guessed. They
-- stay as they are (a listed one stays listed and keeps matching every student)
-- until the center or an administrator classifies them; suggestions are hints
-- only. A class is listed again only with a valid classification.
--
-- The tracks are an array column (not a link table): editing them needs no row
-- deletion, and the write path validates every id against the catalog.

begin;

alter table public.offerings
  add column system_id text references public.education_systems (id),
  add column academic_year_id text references public.academic_years (id),
  add column track_scope text check (track_scope in ('none', 'all', 'listed')),
  add column track_ids text[] not null default '{}',
  add column classified_at timestamptz,
  -- No foreign key: deleting the classifier's account must not touch classes.
  add column classified_by uuid;

alter table public.offerings
  add constraint offerings_classification_whole check (
    (system_id is null and academic_year_id is null and track_scope is null and classified_at is null
     and cardinality(track_ids) = 0)
    or (system_id is not null and academic_year_id is not null and track_scope is not null
        and classified_at is not null
        and (track_scope = 'listed') = (cardinality(track_ids) > 0))
  );

create index offerings_system_idx on public.offerings (system_id);
create index offerings_track_ids_idx on public.offerings using gin (track_ids);

-- ---------------------------------------------------------------------------
-- Validation (data-driven)
-- ---------------------------------------------------------------------------
create function public.class_classification_problem(
  p_system_id text,
  p_grade_ids text[],
  p_track_scope text,
  p_track_ids text[],
  p_subject_id text,
  p_academic_year_id text
)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  today date := public.cairo_today(public.app_now());
  v_tracks text[] := coalesce(p_track_ids, '{}');
  v_grades text[] := coalesce(p_grade_ids, '{}');
begin
  if p_system_id is null
     or not exists (select 1 from public.education_systems s where s.id = p_system_id and s.active) then
    return 'invalid_system';
  end if;
  if cardinality(v_grades) = 0
     or exists (select 1 from unnest(v_grades) g(id)
                 where not exists (select 1 from public.grades x where x.id = g.id and x.active)) then
    return 'invalid_grades';
  end if;
  if p_subject_id is null
     or not exists (select 1 from public.subjects s where s.id = p_subject_id and s.active) then
    return 'invalid_subject';
  end if;
  if p_academic_year_id is null
     or not exists (select 1 from public.academic_years y
                     where y.id = p_academic_year_id and y.active and y.ends_on >= today) then
    return 'invalid_year';
  end if;

  if p_track_scope = 'none' then
    if cardinality(v_tracks) > 0 then return 'invalid_tracks'; end if;
    if exists (select 1 from public.track_options o join public.academic_tracks t on t.id = o.track_id
                where o.system_id = p_system_id and o.grade_id = any (v_grades) and o.active and t.active) then
      return 'tracks_required';
    end if;
  elsif p_track_scope = 'all' then
    if cardinality(v_tracks) > 0 then return 'invalid_tracks'; end if;
    if not exists (select 1 from public.track_options o join public.academic_tracks t on t.id = o.track_id
                    where o.system_id = p_system_id and o.grade_id = any (v_grades) and o.active and t.active) then
      return 'tracks_not_applicable';
    end if;
    if not exists (select 1 from public.track_options o join public.academic_tracks t on t.id = o.track_id
                    where o.system_id = p_system_id and o.grade_id = any (v_grades) and o.active and t.active
                      and (not exists (select 1 from public.track_subjects ts where ts.track_id = t.id)
                           or exists (select 1 from public.track_subjects ts
                                       where ts.track_id = t.id and ts.subject_id = p_subject_id and ts.active))) then
      return 'subject_not_in_tracks';
    end if;
  elsif p_track_scope = 'listed' then
    if cardinality(v_tracks) = 0
       or (select count(distinct x) from unnest(v_tracks) x) <> cardinality(v_tracks) then
      return 'invalid_tracks';
    end if;
    -- Each listed track: active, of this system, an option of a chosen grade.
    if exists (select 1 from unnest(v_tracks) x(id)
                where not exists (select 1 from public.track_options o join public.academic_tracks t on t.id = o.track_id
                                   where o.track_id = x.id and o.system_id = p_system_id
                                     and o.grade_id = any (v_grades) and o.active and t.active)) then
      return 'invalid_tracks';
    end if;
    -- Each chosen grade that has tracks gets at least one of them.
    if exists (select 1 from unnest(v_grades) g(id)
                where exists (select 1 from public.track_options o join public.academic_tracks t on t.id = o.track_id
                               where o.system_id = p_system_id and o.grade_id = g.id and o.active and t.active)
                  and not exists (select 1 from public.track_options o
                                   where o.system_id = p_system_id and o.grade_id = g.id and o.active
                                     and o.track_id = any (v_tracks))) then
      return 'tracks_missing_for_grade';
    end if;
    if exists (select 1 from unnest(v_tracks) x(id)
                where exists (select 1 from public.track_subjects ts where ts.track_id = x.id)
                  and not exists (select 1 from public.track_subjects ts
                                   where ts.track_id = x.id and ts.subject_id = p_subject_id and ts.active)) then
      return 'subject_not_in_tracks';
    end if;
  else
    return 'invalid_track_scope';
  end if;
  return null;
end;
$$;

-- A class's classification as shown in every application.
create function public.offering_classification(o public.offerings)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select case when o.system_id is null then jsonb_build_object('classified', false)
  else jsonb_build_object(
    'classified', true,
    'system_id', o.system_id,
    'system', (select s.name from public.education_systems s where s.id = o.system_id),
    'track_scope', o.track_scope,
    'tracks', coalesce((select jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name) order by t.name)
                          from public.academic_tracks t where t.id = any (o.track_ids)), '[]'::jsonb),
    'academic_year_id', o.academic_year_id,
    'academic_year', (select y.label from public.academic_years y where y.id = o.academic_year_id),
    'classified_at', o.classified_at)
  end
$$;

-- Hints for an unclassified class: for each active system, whether its grades
-- need a track there and which tracks fit its subject. Never applied by itself.
create function public.classification_suggestions(p_offering_id text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
      'system_id', s.id, 'system', s.name,
      'needs_tracks', exists (
        select 1 from public.track_options t join public.offering_grades g on g.grade_id = t.grade_id
         where g.offering_id = p_offering_id and t.system_id = s.id and t.active),
      'tracks', coalesce((
        select jsonb_agg(distinct jsonb_build_object('id', tr.id, 'name', tr.name))
          from public.track_options t
          join public.offering_grades g on g.grade_id = t.grade_id and g.offering_id = p_offering_id
          join public.academic_tracks tr on tr.id = t.track_id
          join public.offerings o on o.id = p_offering_id
         where t.system_id = s.id and t.active and tr.active
           and (not exists (select 1 from public.track_subjects ts where ts.track_id = tr.id)
                or exists (select 1 from public.track_subjects ts
                            where ts.track_id = tr.id and ts.subject_id = o.subject_id and ts.active))),
        '[]'::jsonb))
      order by s.name), '[]'::jsonb)
    from public.education_systems s where s.active
$$;

-- The choices a class form offers, all from the catalog tables: active
-- systems, grades, subjects, tracks (with their system), the grade-track
-- options, each track's subject list, and the academic years not ended.
create function public.class_catalog()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'outcome', 'catalog',
    'systems', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name) order by s.name)
                           from public.education_systems s where s.active), '[]'::jsonb),
    'grades', coalesce((select jsonb_agg(jsonb_build_object('id', g.id, 'name', g.name, 'level', g.level) order by g.level)
                          from public.grades g where g.active), '[]'::jsonb),
    'subjects', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name) order by s.curriculum_order)
                            from public.subjects s where s.active), '[]'::jsonb),
    'tracks', coalesce((select jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'system_id', t.system_id,
                                 'subjects', (select jsonb_agg(ts.subject_id order by ts.subject_id)
                                                from public.track_subjects ts where ts.track_id = t.id and ts.active),
                                 'has_subject_list', exists (select 1 from public.track_subjects ts where ts.track_id = t.id))
                                 order by t.system_id, t.name)
                          from public.academic_tracks t where t.active), '[]'::jsonb),
    'options', coalesce((select jsonb_agg(jsonb_build_object('system_id', o.system_id, 'grade_id', o.grade_id,
                                 'track_id', o.track_id) order by o.system_id, o.grade_id, o.track_id)
                           from public.track_options o join public.academic_tracks t on t.id = o.track_id
                          where o.active and t.active), '[]'::jsonb),
    'years', coalesce((select jsonb_agg(jsonb_build_object('id', y.id, 'label', y.label,
                               'starts_on', y.starts_on, 'ends_on', y.ends_on) order by y.starts_on)
                         from public.academic_years y
                        where y.active and y.ends_on >= public.cairo_today(public.app_now())), '[]'::jsonb))
$$;

-- ---------------------------------------------------------------------------
-- Saving a class with its classification, in one transaction
-- ---------------------------------------------------------------------------
create function public.center_save_class(
  p_center_id text,
  p_offering_id text,
  p_teacher_id text,
  p_branch_id text,
  p_subject_id text,
  p_group_label text,
  p_price_piasters integer,
  p_price_unit text,
  p_grade_ids text[],
  p_system_id text,
  p_track_scope text,
  p_track_ids text[],
  p_academic_year_id text,
  p_center_handles_inquiries boolean default false
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  problem text;
  saved jsonb;
  v_id text;
  v_before jsonb;
begin
  if auth.uid() is null or not public.is_center_member(p_center_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  problem := public.class_classification_problem(p_system_id, p_grade_ids, p_track_scope, p_track_ids,
                                                  p_subject_id, p_academic_year_id);
  if problem is not null then
    return jsonb_build_object('reason', problem);
  end if;
  if p_offering_id is not null then
    select public.offering_classification(o) into v_before from public.offerings o where o.id = p_offering_id;
  end if;
  saved := public.center_save_offering(p_center_id, p_offering_id, p_teacher_id, p_branch_id, p_subject_id,
                                       p_group_label, p_price_piasters, p_price_unit, p_grade_ids,
                                       p_center_handles_inquiries);
  if saved ->> 'outcome' is null then
    return saved;
  end if;
  v_id := saved ->> 'offering_id';
  update public.offerings o
     set system_id = p_system_id, academic_year_id = p_academic_year_id, track_scope = p_track_scope,
         track_ids = case when p_track_scope = 'listed' then
                       array(select distinct x from unnest(p_track_ids) x order by x) else '{}' end,
         classified_at = now(), classified_by = auth.uid(), updated_at = now()
   where o.id = v_id;
  perform public.audit(p_center_id, 'classify', 'offering', v_id,
                       jsonb_build_object('before', v_before,
                                          'after', (select public.offering_classification(o)
                                                      from public.offerings o where o.id = v_id)));
  return jsonb_build_object('outcome', 'saved', 'offering_id', v_id);
end;
$$;

-- The legacy review by an administrator: classifies an existing class with a
-- reason (its grades and subject stay the center's).
create function public.admin_classify_offering(
  p_offering_id text,
  p_system_id text,
  p_track_scope text,
  p_track_ids text[],
  p_academic_year_id text,
  p_reason text
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  o public.offerings;
  problem text;
  v_before jsonb;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if char_length(btrim(coalesce(p_reason, ''))) < 3 then
    return jsonb_build_object('reason', 'reason_required');
  end if;
  select * into o from public.offerings x where x.id = p_offering_id for update;
  if o.id is null then return jsonb_build_object('reason', 'not_found'); end if;
  problem := public.class_classification_problem(
    p_system_id, array(select og.grade_id from public.offering_grades og where og.offering_id = o.id),
    p_track_scope, p_track_ids, o.subject_id, p_academic_year_id);
  if problem is not null then return jsonb_build_object('reason', problem); end if;
  v_before := public.offering_classification(o);
  update public.offerings x
     set system_id = p_system_id, academic_year_id = p_academic_year_id, track_scope = p_track_scope,
         track_ids = case when p_track_scope = 'listed' then
                       array(select distinct y from unnest(p_track_ids) y order by y) else '{}' end,
         classified_at = now(), classified_by = auth.uid(), updated_at = now()
   where x.id = o.id;
  perform public.admin_audit('classify', 'offering', o.id, public.offering_center(o.id), p_reason,
                             jsonb_build_object('before', v_before,
                                                'after', (select public.offering_classification(x)
                                                            from public.offerings x where x.id = o.id)));
  return jsonb_build_object('outcome', 'saved');
end;
$$;

-- Inactive catalog items: also academic years and a class's tracks.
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
           when 'areas' then exists (select 1 from public.areas t where t.id = j ->> c.k and not t.active)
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

-- Publishing a class needs a valid classification.
create or replace function public.center_set_offering_status(p_offering_id text, p_status text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  center text := public.offering_center(p_offering_id);
  v_o public.offerings;
  problem text;
begin
  if auth.uid() is null or center is null or not public.is_center_member(center) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if p_status not in ('draft', 'published', 'unlisted') then
    return jsonb_build_object('reason', 'invalid_status');
  end if;
  if p_status = 'published' then
    if not exists (select 1 from public.offering_grades g where g.offering_id = p_offering_id) then
      return jsonb_build_object('reason', 'grades_missing');
    end if;
    if not exists (select 1 from public.schedule_slots s where s.offering_id = p_offering_id) then
      return jsonb_build_object('reason', 'times_missing');
    end if;
    if exists (select 1 from public.offerings o where o.id = p_offering_id and o.price_piasters is null) then
      return jsonb_build_object('reason', 'price_missing');
    end if;
    -- A class is listed only with a valid education classification (migration
    -- 21), checked again against today's catalog.
    select * into v_o from public.offerings x where x.id = p_offering_id;
    if v_o.system_id is null then
      return jsonb_build_object('reason', 'not_classified');
    end if;
    problem := public.class_classification_problem(
      v_o.system_id,
      array(select g.grade_id from public.offering_grades g where g.offering_id = p_offering_id),
      v_o.track_scope, v_o.track_ids, v_o.subject_id, v_o.academic_year_id);
    if problem is not null then
      return jsonb_build_object('reason', problem);
    end if;
  end if;
  begin
    update public.offerings o set status = p_status, updated_at = now() where o.id = p_offering_id;
  exception when others then
    return jsonb_build_object('reason', 'teacher_not_assigned');
  end;
  perform public.audit(center, 'set_status', 'offering', p_offering_id, jsonb_build_object('status', p_status));
  return jsonb_build_object('outcome', 'saved', 'status', p_status);
end;
$$;

-- The Teacher Dashboard shows each class's classification.
create or replace function public.teacher_classes(p_teacher_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  now_at timestamptz := public.app_now();
  today date := public.cairo_today(public.app_now());
  v jsonb;
begin
  if auth.uid() is null or not public.is_teacher_account(p_teacher_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  select coalesce(jsonb_agg(x.c order by x.center_name, x.title), '[]'::jsonb) into v
    from (
      select c.name as center_name, public.teacher_class_title(o) as title,
             jsonb_build_object(
               'offering_id', o.id,
               'title', public.teacher_class_title(o),
               'subject', s.name,
               'group_label', o.group_label,
               'status', o.status,
               'mode', case when o.branch_id is null then 'online' else 'in_person' end,
               'center_id', b.center_id,
               'center_name', c.name,
               'branch_id', o.branch_id,
               'branch_name', b.name,
               'area', a.name,
               'is_demo', o.is_demo,
               'price_piasters', o.price_piasters,
               'price_unit', o.price_unit,
               'bookings_enabled', coalesce(gs.bookings_enabled, false),
               'classification', public.offering_classification(o),
               'grades', coalesce((
                 select jsonb_agg(g.name order by g.level)
                   from public.offering_grades og join public.grades g on g.id = og.grade_id
                  where og.offering_id = o.id), '[]'::jsonb),
               'times', coalesce((
                 select jsonb_agg(jsonb_build_object('day', sl.day,
                          'start', to_char(sl.start_time, 'HH24:MI'), 'end', to_char(sl.end_time, 'HH24:MI'))
                          order by array_position(array['saturday', 'sunday', 'monday', 'tuesday',
                                                        'wednesday', 'thursday', 'friday'], sl.day), sl.start_time)
                   from public.schedule_slots sl where sl.offering_id = o.id), '[]'::jsonb),
               'periods', coalesce((
                 select jsonb_agg(jsonb_build_object(
                          'period_id', p.id, 'label', p.label, 'kind', p.kind,
                          'starts_on', p.starts_on, 'ends_on', p.ends_on, 'quota', p.quota,
                          'bookings_open', p.bookings_open,
                          'lectures', (select count(*) from public.period_sessions ps where ps.period_id = p.id),
                          'confirmed', (select count(*) from public.bookings bk
                                         where bk.period_id = p.id and bk.status = 'confirmed'),
                          'held', (select count(*) from public.bookings bk
                                    where bk.period_id = p.id and bk.status = 'pending' and now_at < bk.hold_ends_at),
                          'availability', av.code, 'seats_left', av.seats_left)
                          order by p.starts_on)
                   from public.booking_periods p
                   left join lateral public.period_availability(p.id) av on true
                  where p.offering_id = o.id and p.ends_on >= today - 31), '[]'::jsonb)
             ) as c
        from public.offerings o
        join public.subjects s on s.id = o.subject_id
        left join public.branches b on b.id = o.branch_id
        left join public.centers c on c.id = b.center_id
        left join public.areas a on a.id = b.area_id
        left join public.group_booking_settings gs on gs.offering_id = o.id
       where o.teacher_id = p_teacher_id
    ) x;
  return jsonb_build_object('outcome', 'classes', 'classes', v);
end;
$$;

-- The Admin Dashboard: classification, "unclassified" filter, suggestions.
create or replace function public.admin_classes(p_search text, p_center_id text, p_status text, p_offset integer, p_limit integer)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  now_at timestamptz := public.app_now();
  today date := public.cairo_today(public.app_now());
  v_total integer;
  v jsonb;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  with filtered as (
    select o.*, public.class_title(o) as title, c.id as center_id, c.name as center_name, b.name as branch_name,
           coalesce(gs.bookings_enabled, false) as bookings_enabled
      from public.offerings o
      left join public.branches b on b.id = o.branch_id
      left join public.centers c on c.id = b.center_id
      left join public.group_booking_settings gs on gs.offering_id = o.id
     where (p_center_id is null or c.id = p_center_id)
       and (coalesce(p_status, 'all') = 'all' or o.status = p_status
            or (p_status = 'unclassified' and o.system_id is null))
       and (btrim(coalesce(p_search, '')) = '' or (public.class_title(o) || ' ' || coalesce(c.name, ''))
                                                    ilike public.like_pattern(p_search))
  )
  select (select count(*) from filtered),
         coalesce((select jsonb_agg(jsonb_build_object('id', f.id, 'title', f.title, 'center_id', f.center_id,
             'center_name', f.center_name, 'branch', f.branch_name, 'status', f.status,
             'bookings_enabled', f.bookings_enabled, 'is_demo', f.is_demo,
             'subject_id', f.subject_id,
             'grades', coalesce((select jsonb_agg(jsonb_build_object('id', g.id, 'name', g.name) order by g.level)
                 from public.offering_grades og join public.grades g on g.id = og.grade_id
                where og.offering_id = f.id), '[]'::jsonb),
             'classification', (select public.offering_classification(x) from public.offerings x where x.id = f.id),
             'suggestions', case when f.system_id is null then public.classification_suggestions(f.id) end,
             'periods', coalesce((select jsonb_agg(jsonb_build_object('label', p.label, 'starts_on', p.starts_on,
                 'ends_on', p.ends_on, 'quota', p.quota,
                 'confirmed', (select count(*) from public.bookings bk where bk.period_id = p.id and bk.status = 'confirmed'),
                 'held', (select count(*) from public.bookings bk where bk.period_id = p.id and bk.status = 'pending'
                            and now_at < bk.hold_ends_at),
                 'seats_left', (select a.seats_left from public.period_availability(p.id) a)) order by p.starts_on)
               from public.booking_periods p where p.offering_id = f.id and p.ends_on >= today), '[]'::jsonb))
             order by f.center_name, f.title)
           from (select * from filtered order by center_name, title offset greatest(coalesce(p_offset, 0), 0)
                  limit public.page_limit(p_limit)) f), '[]'::jsonb)
    into v_total, v;
  return jsonb_build_object('outcome', 'page', 'total', v_total, 'rows', v);
end;
$$;

-- Catalog "used by" counts include classes.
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
    'systems', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name, 'active', s.active,
        'used', (select count(*) from public.student_profiles p where p.system_id = s.id)
              + (select count(*) from public.offerings o where o.system_id = s.id)) order by s.name)
      from public.education_systems s), '[]'::jsonb),
    'grades', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'name', x.name, 'level', x.level,
        'active', x.active,
        'used', (select count(*) from public.student_profiles p where p.grade_id = x.id)
              + (select count(*) from public.offering_grades og where og.grade_id = x.id)) order by x.level)
      from public.grades x), '[]'::jsonb),
    'tracks', coalesce((select jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'system_id', t.system_id,
        'active', t.active,
        'used', (select count(*) from public.student_profiles p where p.track_id = t.id)
              + (select count(*) from public.offerings o where t.id = any (o.track_ids))) order by t.system_id, t.name)
      from public.academic_tracks t), '[]'::jsonb),
    'track_options', coalesce((select jsonb_agg(jsonb_build_object('system_id', o.system_id, 'grade_id', o.grade_id,
        'track_id', o.track_id, 'active', o.active) order by o.system_id, o.grade_id, o.track_id)
      from public.track_options o), '[]'::jsonb),
    'subjects', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name,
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

-- ---------------------------------------------------------------------------
-- Privileges
-- ---------------------------------------------------------------------------
revoke all on function public.class_classification_problem(text, text[], text, text[], text, text) from public, anon, authenticated;
revoke all on function public.offering_classification(public.offerings) from public, anon, authenticated;
revoke all on function public.classification_suggestions(text) from public, anon, authenticated;
revoke all on function public.class_catalog() from public;
grant execute on function public.class_catalog() to anon, authenticated;
revoke all on function public.center_save_class(text, text, text, text, text, text, integer, text, text[], text, text, text[], text, boolean) from public, anon;
grant execute on function public.center_save_class(text, text, text, text, text, text, integer, text, text[], text, text, text[], text, boolean) to authenticated;
revoke all on function public.admin_classify_offering(text, text, text, text[], text, text) from public, anon;
grant execute on function public.admin_classify_offering(text, text, text, text[], text, text) to authenticated;

commit;
