-- Teacher independence: who hosts a class is separate from how it is taught.
--
--   hosting:  center (a branch)  |  private_group  |  online (independent)
--   delivery: in_person | online | hybrid
--
-- * offerings keeps its rows and meaning: a class with a branch is a center
--   class; an independent class has no branch (no dummy center or branch).
--   The new facts live in class_details; a class without a row is exactly what
--   it was before. No existing row is changed.
-- * class_private holds the venue address, the join link and the payment
--   instructions: the owner and a CONFIRMED student only, never public.
-- * Center classes: a teacher proposes (active affiliation only); center
--   members approve, which saves through the center's own functions.
-- * Independent classes: a verified teacher drafts and submits; an
--   administrator approves before students see it; a material change returns
--   it to draft. The teacher decides its booking requests.
-- * No QR ticket and no attendance for a class without a center, or for an
--   online class: nothing pretends an online lecture was attended in person.
begin;

create table public.class_details (
  offering_id text primary key references public.offerings (id) on delete cascade,
  hosting text not null check (hosting in ('center', 'private_group', 'online')),
  delivery_mode text not null check (delivery_mode in ('in_person', 'online', 'hybrid')),
  title text check (title is null or char_length(btrim(title)) between 3 and 120),
  description text check (description is null or char_length(btrim(description)) between 1 and 1200),
  starts_on date,
  ends_on date,
  capacity integer check (capacity is null or capacity between 1 and 1000),
  group_name text check (group_name is null or char_length(btrim(group_name)) between 2 and 80),
  area_id text references public.areas (id),
  online_platform text check (online_platform is null or char_length(btrim(online_platform)) between 2 and 60),
  -- Independent classes only (center classes: 'not_required').
  review_status text not null default 'not_required'
    check (review_status in ('not_required', 'draft', 'submitted', 'approved', 'changes_requested')),
  review_note text check (review_note is null or char_length(review_note) <= 500),
  submitted_at timestamptz,
  reviewed_by uuid references auth.users (id) on delete set null,
  reviewed_at timestamptz,
  updated_at timestamptz not null default now(),
  constraint class_details_dates check (starts_on is null or ends_on is null or ends_on >= starts_on),
  constraint class_details_online_hosting check (hosting <> 'online' or delivery_mode = 'online'),
  constraint class_details_review check ((hosting = 'center') = (review_status = 'not_required'))
);
create index class_details_area_idx on public.class_details (area_id);
create index class_details_review_idx on public.class_details (review_status) where review_status = 'submitted';
create trigger class_details_refuse_inactive before insert or update on public.class_details
  for each row execute function public.refuse_inactive_choices();

create table public.class_private (
  offering_id text primary key references public.offerings (id) on delete cascade,
  venue_address text check (venue_address is null or char_length(btrim(venue_address)) between 3 and 300),
  join_url text check (join_url is null or char_length(join_url) <= 300),
  payment_instructions text
    check (payment_instructions is null or char_length(btrim(payment_instructions)) between 3 and 600),
  updated_at timestamptz not null default now()
);

alter table public.class_details enable row level security;
alter table public.class_private enable row level security;
revoke all on public.class_details, public.class_private from public, anon, authenticated;
grant select (offering_id, hosting, delivery_mode, title, description, starts_on, ends_on, capacity,
              group_name, area_id, online_platform) on public.class_details to anon, authenticated;
-- Visible exactly when the class is (the offerings policies decide).
create policy "details follow the class" on public.class_details
  for select to anon, authenticated
  using (exists (select 1 from public.offerings o where o.id = offering_id));

alter table public.offerings drop constraint offerings_price_unit_check;
alter table public.offerings add constraint offerings_price_unit_check
  check (price_unit is null or price_unit in ('per_session', 'per_month', 'per_course'));

-- A class without a branch that has details is independent; its hosting and
-- the branch never disagree, and it is listed only after review.
create function public.check_class_hosting()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  o public.offerings%rowtype;
  d public.class_details%rowtype;
  v_offering text := case when tg_table_name = 'offerings' then to_jsonb(new) ->> 'id'
                          else to_jsonb(new) ->> 'offering_id' end;
begin
  select * into o from public.offerings x where x.id = v_offering;
  select * into d from public.class_details x where x.offering_id = v_offering;
  if o.id is null or d.offering_id is null then return null; end if;
  if (d.hosting = 'center') <> (o.branch_id is not null) then
    raise exception 'a center class has a branch and an independent class has none' using errcode = '23514';
  end if;
  if d.hosting <> 'center' and o.status = 'published' and d.review_status <> 'approved' then
    raise exception 'an independent class is listed only after review' using errcode = '23514';
  end if;
  return null;
end;
$$;
revoke all on function public.check_class_hosting() from public, anon, authenticated;
create constraint trigger offerings_check_hosting after insert or update on public.offerings
  deferrable initially deferred for each row execute function public.check_class_hosting();
create constraint trigger class_details_check_hosting after insert or update on public.class_details
  deferrable initially deferred for each row execute function public.check_class_hosting();

create function public.owns_independent_class(p_offering_id text)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select o.teacher_id from public.offerings o
    join public.class_details d on d.offering_id = o.id and d.hosting <> 'center'
   where o.id = p_offering_id and auth.uid() is not null and public.is_teacher_account(o.teacher_id)
$$;
revoke all on function public.owns_independent_class(text) from public, anon, authenticated;

-- Why a teacher may not run independent classes today (null: they may).
create function public.teacher_independence_problem(p_teacher_id text)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select case
    when t.archived_at is not null then 'teacher_archived'
    when t.suspended_at is not null then 'teacher_suspended'
    when t.verification_status <> 'verified' and not t.is_demo then 'teacher_not_verified'
  end from public.teachers t where t.id = p_teacher_id
$$;
revoke all on function public.teacher_independence_problem(text) from public, anon, authenticated;

create function public.is_https_link(p_url text)
returns boolean
language sql
immutable
set search_path = ''
as $$ select public.normalize_teacher_link('website', p_url) is not null $$;

-- Replaces a class's weekly times after checking them against each other and
-- the teacher's other classes. Returns the problem, or null.
create function public.apply_class_times(p_offering_id text, p_slots jsonb)
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_teacher text;
begin
  if jsonb_typeof(p_slots) is distinct from 'array' or jsonb_array_length(p_slots) not between 1 and 14 then
    return 'times_missing';
  end if;
  begin
    perform 1 from jsonb_array_elements(p_slots) s
      where s ->> 'day' not in ('saturday', 'sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday')
         or (s ->> 'start')::time is null or (s ->> 'end')::time is null
         or (s ->> 'end')::time <= (s ->> 'start')::time;
    if found then return 'invalid_times'; end if;
  exception when others then
    return 'invalid_times';
  end;
  if exists (
    select 1 from jsonb_array_elements(p_slots) with ordinality a(s, n)
      join jsonb_array_elements(p_slots) with ordinality b(s, n)
        on a.n < b.n and a.s ->> 'day' = b.s ->> 'day'
       and (a.s ->> 'start')::time < (b.s ->> 'end')::time and (b.s ->> 'start')::time < (a.s ->> 'end')::time) then
    return 'times_overlap';
  end if;
  select o.teacher_id into v_teacher from public.offerings o where o.id = p_offering_id;
  if exists (
    select 1 from jsonb_array_elements(p_slots) n(s)
      join public.schedule_slots x on x.day = n.s ->> 'day'
       and x.start_time < (n.s ->> 'end')::time and (n.s ->> 'start')::time < x.end_time
      join public.offerings o on o.id = x.offering_id
     where o.teacher_id = v_teacher and o.id <> p_offering_id and o.status in ('draft', 'published')) then
    return 'teacher_busy';
  end if;
  delete from public.schedule_slots s where s.offering_id = p_offering_id;
  insert into public.schedule_slots (offering_id, day, start_time, end_time)
  select p_offering_id, s ->> 'day', (s ->> 'start')::time, (s ->> 'end')::time
    from jsonb_array_elements(p_slots) s;
  return null;
end;
$$;
revoke all on function public.apply_class_times(text, jsonb) from public, anon, authenticated;

-- What a student decides on: a change here sends a listed class back to review.
create function public.class_material(p_offering_id text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'subject', o.subject_id, 'price', o.price_piasters, 'unit', o.price_unit, 'system', o.system_id,
    'scope', o.track_scope, 'tracks', o.track_ids, 'year', o.academic_year_id,
    'grades', (select jsonb_agg(g.grade_id order by g.grade_id) from public.offering_grades g where g.offering_id = o.id),
    'times', (select jsonb_agg(jsonb_build_array(s.day, s.start_time, s.end_time) order by s.day, s.start_time)
                from public.schedule_slots s where s.offering_id = o.id),
    'hosting', d.hosting, 'delivery', d.delivery_mode, 'title', d.title, 'description', d.description,
    'group', d.group_name, 'area', d.area_id, 'platform', d.online_platform,
    'starts', d.starts_on, 'ends', d.ends_on,
    'venue', p.venue_address, 'join', p.join_url, 'payment', p.payment_instructions)
    from public.offerings o
    join public.class_details d on d.offering_id = o.id
    left join public.class_private p on p.offering_id = o.id
   where o.id = p_offering_id
$$;
revoke all on function public.class_material(text) from public, anon, authenticated;

create function public.teacher_save_class(p_teacher_id text, p_offering_id text, p_data jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  today date := public.cairo_today(public.app_now());
  v_hosting text := p_data ->> 'hosting';
  v_delivery text := p_data ->> 'delivery_mode';
  v_title text := btrim(coalesce(p_data ->> 'title', ''));
  v_description text := nullif(btrim(coalesce(p_data ->> 'description', '')), '');
  v_subject text := p_data ->> 'subject_id';
  v_system text := p_data ->> 'system_id';
  v_scope text := p_data ->> 'track_scope';
  v_year text := p_data ->> 'academic_year_id';
  v_grades text[];
  v_tracks text[];
  v_price integer;
  v_unit text := p_data ->> 'price_unit';
  v_capacity integer;
  v_starts date;
  v_ends date;
  v_group text := nullif(btrim(coalesce(p_data ->> 'group_name', '')), '');
  v_area text := nullif(btrim(coalesce(p_data ->> 'area_id', '')), '');
  v_venue text := nullif(btrim(coalesce(p_data ->> 'venue_address', '')), '');
  v_platform text := nullif(btrim(coalesce(p_data ->> 'online_platform', '')), '');
  v_join text := nullif(btrim(coalesce(p_data ->> 'join_url', '')), '');
  v_payment text := nullif(btrim(coalesce(p_data ->> 'payment_instructions', '')), '');
  v_in_person boolean;
  v_online boolean;
  v_demo boolean;
  v_problem text;
  v_id text := p_offering_id;
  v_before jsonb;
  v_changed boolean;
begin
  if auth.uid() is null or not public.is_teacher_account(p_teacher_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  v_problem := public.teacher_independence_problem(p_teacher_id);
  if v_problem is not null then return jsonb_build_object('reason', v_problem); end if;
  if p_offering_id is not null and public.owns_independent_class(p_offering_id) is distinct from p_teacher_id then
    return jsonb_build_object('reason', 'not_found');
  end if;
  begin
    v_grades := array(select jsonb_array_elements_text(coalesce(p_data -> 'grade_ids', '[]'::jsonb)));
    v_tracks := array(select jsonb_array_elements_text(coalesce(p_data -> 'track_ids', '[]'::jsonb)));
    v_price := (p_data ->> 'price_piasters')::integer;
    v_capacity := (p_data ->> 'capacity')::integer;
    v_starts := (p_data ->> 'starts_on')::date;
    v_ends := (p_data ->> 'ends_on')::date;
  exception when others then
    return jsonb_build_object('reason', 'invalid_form');
  end;
  if v_hosting is null or v_hosting not in ('private_group', 'online')
     or v_delivery is null or v_delivery not in ('in_person', 'online', 'hybrid')
     or (v_hosting = 'online' and v_delivery <> 'online') then
    return jsonb_build_object('reason', 'invalid_arrangement');
  end if;
  v_in_person := v_delivery in ('in_person', 'hybrid');
  v_online := v_delivery in ('online', 'hybrid');
  if char_length(v_title) not between 3 and 120 or char_length(coalesce(v_description, '')) > 1200 then
    return jsonb_build_object('reason', 'invalid_title');
  end if;
  if not exists (select 1 from public.teachers t where t.id = p_teacher_id and t.main_subject_id = v_subject)
     and not exists (select 1 from public.teacher_subjects s where s.teacher_id = p_teacher_id
                        and s.subject_id = v_subject) then
    return jsonb_build_object('reason', 'subject_not_approved');
  end if;
  v_problem := public.class_classification_problem(v_system, v_grades, v_scope, v_tracks, v_subject, v_year);
  if v_problem is not null then return jsonb_build_object('reason', v_problem); end if;
  if v_price is null or v_price < 0 or v_price > 100000000 or v_unit is null
     or v_unit not in ('per_session', 'per_month', 'per_course') then
    return jsonb_build_object('reason', 'invalid_price');
  end if;
  if v_capacity is null or v_capacity not between 1 and 1000 then
    return jsonb_build_object('reason', 'invalid_capacity');
  end if;
  if v_starts is null or v_ends is null or v_ends < v_starts or v_ends < today or v_ends > v_starts + 366 then
    return jsonb_build_object('reason', 'invalid_dates');
  end if;
  if v_hosting = 'private_group' and (v_group is null or char_length(v_group) not between 2 and 80) then
    return jsonb_build_object('reason', 'group_name_required');
  end if;
  if v_in_person and (v_area is null or not exists (select 1 from public.areas a where a.id = v_area)
                      or v_venue is null or char_length(v_venue) not between 3 and 300) then
    return jsonb_build_object('reason', 'venue_required');
  end if;
  if v_online and (v_platform is null or char_length(v_platform) not between 2 and 60) then
    return jsonb_build_object('reason', 'platform_required');
  end if;
  if v_join is not null then
    v_join := public.normalize_teacher_link('website', v_join);
    if v_join is null then return jsonb_build_object('reason', 'invalid_link'); end if;
  end if;
  if v_payment is null or char_length(v_payment) not between 3 and 600 then
    return jsonb_build_object('reason', 'payment_instructions_required');
  end if;

  select t.is_demo into v_demo from public.teachers t where t.id = p_teacher_id;
  if v_id is not null then
    perform 1 from public.offerings o where o.id = v_id for update;
    v_before := public.class_material(v_id);
  end if;
  begin
    if v_id is null then
      insert into public.offerings (teacher_id, branch_id, subject_id, price_piasters, price_unit,
                                    price_verified_on, verified_on, status, is_demo)
      values (p_teacher_id, null, v_subject, v_price, v_unit, today, today, 'draft', v_demo)
      returning offerings.id into v_id;
    else
      update public.offerings o set subject_id = v_subject, price_piasters = v_price, price_unit = v_unit,
             price_verified_on = today, verified_on = today, updated_at = now()
       where o.id = v_id;
    end if;
    update public.offerings o
       set system_id = v_system, academic_year_id = v_year, track_scope = v_scope,
           track_ids = case when v_scope = 'listed' then
                         array(select distinct x from unnest(v_tracks) x order by x) else '{}' end,
           classified_at = now(), classified_by = auth.uid()
     where o.id = v_id;
    delete from public.offering_grades g where g.offering_id = v_id and not g.grade_id = any (v_grades);
    insert into public.offering_grades (offering_id, grade_id)
    select v_id, g from unnest(v_grades) g on conflict do nothing;
    insert into public.class_details (offering_id, hosting, delivery_mode, title, description, starts_on, ends_on,
                                      capacity, group_name, area_id, online_platform, review_status)
    values (v_id, v_hosting, v_delivery, v_title, v_description, v_starts, v_ends, v_capacity,
            case when v_hosting = 'private_group' then v_group end,
            case when v_in_person then v_area end, case when v_online then v_platform end, 'draft')
    on conflict (offering_id) do update set
      hosting = excluded.hosting, delivery_mode = excluded.delivery_mode, title = excluded.title,
      description = excluded.description, starts_on = excluded.starts_on, ends_on = excluded.ends_on,
      capacity = excluded.capacity, group_name = excluded.group_name, area_id = excluded.area_id,
      online_platform = excluded.online_platform, updated_at = now();
    insert into public.class_private (offering_id, venue_address, join_url, payment_instructions)
    values (v_id, case when v_in_person then v_venue end, case when v_online then v_join end, v_payment)
    on conflict (offering_id) do update set venue_address = excluded.venue_address,
      join_url = excluded.join_url, payment_instructions = excluded.payment_instructions, updated_at = now();
    v_problem := public.apply_class_times(v_id, p_data -> 'slots');
    if v_problem is not null then
      raise exception using message = v_problem, errcode = 'P0001';
    end if;
    if exists (select 1 from public.booking_periods p
                where p.offering_id = v_id and public.period_seats_used(p.id) > v_capacity) then
      raise exception using message = 'capacity_below_used', errcode = 'P0001';
    end if;
  exception
    -- Nothing of this save is kept.
    when raise_exception then return jsonb_build_object('reason', sqlerrm);
    when check_violation then return jsonb_build_object('reason', 'invalid_form');
  end;
  v_changed := v_before is distinct from public.class_material(v_id);
  if v_before is not null and v_changed then
    update public.class_details d set review_status = 'draft', review_note = null, submitted_at = null
     where d.offering_id = v_id and d.review_status <> 'draft';
    update public.offerings o set status = 'draft', updated_at = now()
     where o.id = v_id and o.status = 'published';
  end if;
  perform public.audit(null, case when p_offering_id is null then 'create' else 'update' end,
                       'independent_class', v_id, jsonb_build_object('teacher_id', p_teacher_id));
  return jsonb_build_object('outcome', 'saved', 'offering_id', v_id,
                            'review_status', (select d.review_status from public.class_details d
                                               where d.offering_id = v_id));
end;
$$;

create function public.teacher_submit_class(p_offering_id text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_teacher text := public.owns_independent_class(p_offering_id);
  v_problem text;
begin
  if v_teacher is null then return jsonb_build_object('reason', 'not_found'); end if;
  v_problem := public.teacher_independence_problem(v_teacher);
  if v_problem is not null then return jsonb_build_object('reason', v_problem); end if;
  update public.class_details d set review_status = 'submitted', submitted_at = now(), review_note = null
   where d.offering_id = p_offering_id and d.review_status in ('draft', 'changes_requested');
  if not found then return jsonb_build_object('reason', 'not_a_draft'); end if;
  perform public.audit(null, 'submit', 'independent_class', p_offering_id, '{}'::jsonb);
  return jsonb_build_object('outcome', 'submitted');
end;
$$;

-- The owner takes an approved class off the list, or back onto it.
create function public.teacher_set_class_listed(p_offering_id text, p_listed boolean)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_teacher text := public.owns_independent_class(p_offering_id);
  v_problem text;
begin
  if v_teacher is null then return jsonb_build_object('reason', 'not_found'); end if;
  if p_listed then
    v_problem := public.teacher_independence_problem(v_teacher);
    if v_problem is not null then return jsonb_build_object('reason', v_problem); end if;
    if not exists (select 1 from public.class_details d
                    where d.offering_id = p_offering_id and d.review_status = 'approved') then
      return jsonb_build_object('reason', 'not_approved');
    end if;
  end if;
  update public.offerings o set status = case when p_listed then 'published' else 'unlisted' end, updated_at = now()
   where o.id = p_offering_id;
  perform public.audit(null, case when p_listed then 'list' else 'unlist' end, 'independent_class',
                       p_offering_id, '{}'::jsonb);
  return jsonb_build_object('outcome', 'saved');
end;
$$;

create function public.admin_class_reviews()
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
  return jsonb_build_object('outcome', 'reviews', 'classes', coalesce((
    select jsonb_agg(public.class_material(o.id) || jsonb_build_object(
             'offering_id', o.id, 'teacher_id', t.id, 'teacher', t.name, 'subject_name', s.name,
             'area_name', a.name, 'capacity', d.capacity, 'submitted_at', d.submitted_at, 'is_demo', o.is_demo,
             'grade_names', (select jsonb_agg(gr.name order by gr.level) from public.offering_grades og
                               join public.grades gr on gr.id = og.grade_id where og.offering_id = o.id))
             order by d.submitted_at)
      from public.class_details d
      join public.offerings o on o.id = d.offering_id
      join public.teachers t on t.id = o.teacher_id
      join public.subjects s on s.id = o.subject_id
      left join public.areas a on a.id = d.area_id
     where d.review_status = 'submitted' and (not public.catalog_real_only() or not o.is_demo)), '[]'::jsonb));
end;
$$;

-- Approve (listed) or send back with a note. Also takes a listed class down.
create function public.admin_review_class(p_offering_id text, p_approve boolean, p_note text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  d public.class_details%rowtype;
  v_note text := nullif(btrim(coalesce(p_note, '')), '');
  v_teacher text;
  v_problem text;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  select * into d from public.class_details x where x.offering_id = p_offering_id and x.hosting <> 'center' for update;
  if d.offering_id is null then return jsonb_build_object('reason', 'not_found'); end if;
  if p_approve then
    if d.review_status <> 'submitted' then return jsonb_build_object('reason', 'not_submitted'); end if;
    select o.teacher_id into v_teacher from public.offerings o where o.id = p_offering_id;
    v_problem := public.teacher_independence_problem(v_teacher);
    if v_problem is not null then return jsonb_build_object('reason', v_problem); end if;
    update public.class_details x set review_status = 'approved', review_note = v_note,
           reviewed_by = auth.uid(), reviewed_at = now() where x.offering_id = p_offering_id;
    update public.offerings o set status = 'published', updated_at = now() where o.id = p_offering_id;
  else
    if v_note is null or char_length(v_note) not between 3 and 500 then
      return jsonb_build_object('reason', 'reason_required');
    end if;
    if d.review_status not in ('submitted', 'approved') then return jsonb_build_object('reason', 'not_submitted'); end if;
    update public.offerings o set status = 'draft', updated_at = now() where o.id = p_offering_id;
    update public.class_details x set review_status = 'changes_requested', review_note = v_note,
           reviewed_by = auth.uid(), reviewed_at = now() where x.offering_id = p_offering_id;
  end if;
  perform public.admin_audit(case when p_approve then 'approve_class' else 'return_class' end, 'offering',
                             p_offering_id, null, v_note, '{}'::jsonb);
  return jsonb_build_object('outcome', 'saved');
end;
$$;

-- Facts of a center class the center states beside its form (migration 21).
create function public.write_center_class_details(p_offering_id text, p_data jsonb)
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_delivery text := coalesce(p_data ->> 'delivery_mode', 'in_person');
begin
  begin
    insert into public.class_details (offering_id, hosting, delivery_mode, title, description, starts_on, ends_on,
                                      capacity, online_platform, review_status)
    values (p_offering_id, 'center', v_delivery, nullif(btrim(coalesce(p_data ->> 'title', '')), ''),
            nullif(btrim(coalesce(p_data ->> 'description', '')), ''), (p_data ->> 'starts_on')::date,
            (p_data ->> 'ends_on')::date, (p_data ->> 'capacity')::integer,
            case when v_delivery <> 'in_person' then nullif(btrim(coalesce(p_data ->> 'online_platform', '')), '') end,
            'not_required')
    on conflict (offering_id) do update set delivery_mode = excluded.delivery_mode, title = excluded.title,
      description = excluded.description, starts_on = excluded.starts_on, ends_on = excluded.ends_on,
      capacity = excluded.capacity, online_platform = excluded.online_platform, updated_at = now();
  exception when others then
    return 'invalid_details';
  end;
  return null;
end;
$$;
revoke all on function public.write_center_class_details(text, jsonb) from public, anon, authenticated;

-- The current facts, so the center's form starts from them.
create function public.center_class_details(p_offering_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_center text := public.offering_center(p_offering_id);
begin
  if auth.uid() is null or v_center is null or not public.is_center_member(v_center) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  return jsonb_build_object('outcome', 'details', 'details', (
    select jsonb_build_object('delivery_mode', d.delivery_mode, 'title', d.title, 'description', d.description,
             'starts_on', d.starts_on, 'ends_on', d.ends_on, 'capacity', d.capacity,
             'online_platform', d.online_platform)
      from public.class_details d where d.offering_id = p_offering_id));
end;
$$;

create function public.center_set_class_details(p_offering_id text, p_data jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_center text := public.offering_center(p_offering_id);
  v_problem text;
begin
  if auth.uid() is null or v_center is null or not public.is_center_member(v_center) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  v_problem := public.write_center_class_details(p_offering_id, p_data);
  if v_problem is not null then return jsonb_build_object('reason', v_problem); end if;
  perform public.audit(v_center, 'class_details', 'offering', p_offering_id, '{}'::jsonb);
  return jsonb_build_object('outcome', 'saved');
end;
$$;

-- ---------------------------------------------------------------------------
-- Proposals: a teacher asks a center for a class, or for a change
-- ---------------------------------------------------------------------------
create table public.class_proposals (
  id uuid primary key default gen_random_uuid(),
  teacher_id text not null references public.teachers (id) on delete cascade,
  center_id text not null references public.centers (id) on delete cascade,
  branch_id text not null references public.branches (id) on delete cascade,
  offering_id text references public.offerings (id) on delete cascade,
  data jsonb not null check (jsonb_typeof(data) = 'object' and length(data::text) <= 8000),
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected', 'withdrawn')),
  note text check (note is null or char_length(note) <= 500),
  proposed_by uuid references auth.users (id) on delete set null,
  decided_by uuid references auth.users (id) on delete set null,
  decided_at timestamptz,
  created_at timestamptz not null default now()
);
create index class_proposals_center_idx on public.class_proposals (center_id, status);
create index class_proposals_teacher_idx on public.class_proposals (teacher_id, status);
alter table public.class_proposals enable row level security;
revoke all on public.class_proposals from public, anon, authenticated;

create function public.teacher_propose_class(p_teacher_id text, p_branch_id text, p_offering_id text, p_data jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_center text;
  v_problem text;
  v_id uuid;
begin
  if auth.uid() is null or not public.is_teacher_account(p_teacher_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  select b.center_id into v_center from public.branches b where b.id = p_branch_id;
  -- An unrelated center answers exactly like a branch that does not exist.
  if v_center is null or not exists (select 1 from public.teacher_center_affiliations a
        where a.teacher_id = p_teacher_id and a.center_id = v_center and a.status = 'active') then
    return jsonb_build_object('reason', 'not_affiliated');
  end if;
  if p_offering_id is not null and not exists (select 1 from public.offerings o
        where o.id = p_offering_id and o.teacher_id = p_teacher_id and public.offering_center(o.id) = v_center) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if jsonb_typeof(p_data) is distinct from 'object' or length(p_data::text) > 8000
     or char_length(btrim(coalesce(p_data ->> 'title', ''))) not between 3 and 120 then
    return jsonb_build_object('reason', 'invalid_form');
  end if;
  begin
    v_problem := public.class_classification_problem(
      p_data ->> 'system_id', array(select jsonb_array_elements_text(p_data -> 'grade_ids')),
      p_data ->> 'track_scope', array(select jsonb_array_elements_text(coalesce(p_data -> 'track_ids', '[]'::jsonb))),
      p_data ->> 'subject_id', p_data ->> 'academic_year_id');
  exception when others then
    return jsonb_build_object('reason', 'invalid_form');
  end;
  if v_problem is not null then return jsonb_build_object('reason', v_problem); end if;
  if (select count(*) from public.class_proposals x
       where x.teacher_id = p_teacher_id and x.status = 'pending') >= 20 then
    return jsonb_build_object('reason', 'too_many_pending');
  end if;
  insert into public.class_proposals (teacher_id, center_id, branch_id, offering_id, data, proposed_by)
  values (p_teacher_id, v_center, p_branch_id, p_offering_id, p_data, auth.uid())
  returning id into v_id;
  perform public.audit(v_center, 'propose', 'class_proposal', v_id::text, jsonb_build_object('teacher_id', p_teacher_id));
  return jsonb_build_object('outcome', 'proposed', 'proposal_id', v_id);
end;
$$;

create function public.proposal_json(p public.class_proposals)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('id', p.id, 'teacher_id', p.teacher_id,
    'teacher', (select t.name from public.teachers t where t.id = p.teacher_id),
    'center_id', p.center_id, 'center', (select c.name from public.centers c where c.id = p.center_id),
    'branch_id', p.branch_id, 'branch', (select b.name from public.branches b where b.id = p.branch_id),
    'offering_id', p.offering_id, 'data', p.data, 'status', p.status, 'note', p.note,
    'created_at', p.created_at, 'decided_at', p.decided_at,
    'subject', (select s.name from public.subjects s where s.id = p.data ->> 'subject_id'),
    'grades', (select jsonb_agg(g.name order by g.level) from public.grades g
                where g.id in (select jsonb_array_elements_text(p.data -> 'grade_ids'))))
$$;
revoke all on function public.proposal_json(public.class_proposals) from public, anon, authenticated;

create function public.teacher_class_proposals(p_teacher_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not public.is_teacher_account(p_teacher_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  return jsonb_build_object('outcome', 'proposals', 'proposals', coalesce((
    select jsonb_agg(public.proposal_json(p) order by p.created_at desc)
      from public.class_proposals p where p.teacher_id = p_teacher_id), '[]'::jsonb));
end;
$$;

create function public.teacher_withdraw_proposal(p_proposal_id uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  update public.class_proposals p set status = 'withdrawn', decided_at = now(), decided_by = auth.uid()
   where p.id = p_proposal_id and p.status = 'pending' and auth.uid() is not null
     and public.is_teacher_account(p.teacher_id);
  if not found then return jsonb_build_object('reason', 'not_found'); end if;
  return jsonb_build_object('outcome', 'withdrawn');
end;
$$;

create function public.center_class_proposals(p_center_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not public.is_center_member(p_center_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  return jsonb_build_object('outcome', 'proposals', 'proposals', coalesce((
    select jsonb_agg(public.proposal_json(p) order by (p.status <> 'pending'), p.created_at desc)
      from public.class_proposals p where p.center_id = p_center_id), '[]'::jsonb));
end;
$$;

-- Approval saves through the center's own functions, with the same checks as
-- if the center had typed the class. A new class is a DRAFT: the center lists
-- it and opens bookings itself.
create function public.center_decide_class_proposal(p_proposal_id uuid, p_approve boolean, p_note text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  p public.class_proposals%rowtype;
  v_note text := nullif(btrim(coalesce(p_note, '')), '');
  v_saved jsonb;
  v_id text;
  v_label text;
  v_problem text;
begin
  select * into p from public.class_proposals x where x.id = p_proposal_id for update;
  if p.id is null or auth.uid() is null or not public.is_center_member(p.center_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if p.status <> 'pending' then return jsonb_build_object('reason', 'not_pending'); end if;
  if char_length(coalesce(v_note, '')) > 500 or (not p_approve and char_length(coalesce(v_note, '')) < 3) then
    return jsonb_build_object('reason', 'reason_required');
  end if;
  if p_approve then
    begin
      if p.offering_id is not null then
        select o.group_label into v_label from public.offerings o where o.id = p.offering_id;
      end if;
      v_saved := public.center_save_class(
        p.center_id, p.offering_id, p.teacher_id, p.branch_id, p.data ->> 'subject_id',
        coalesce(nullif(btrim(coalesce(p.data ->> 'group_label', '')), ''), v_label),
        (p.data ->> 'price_piasters')::integer, p.data ->> 'price_unit',
        array(select jsonb_array_elements_text(p.data -> 'grade_ids')),
        p.data ->> 'system_id', p.data ->> 'track_scope',
        array(select jsonb_array_elements_text(coalesce(p.data -> 'track_ids', '[]'::jsonb))),
        p.data ->> 'academic_year_id',
        coalesce((select o.center_handles_inquiries from public.offerings o where o.id = p.offering_id), false));
      if v_saved ->> 'outcome' is null then return v_saved; end if;
      v_id := v_saved ->> 'offering_id';
      v_problem := public.write_center_class_details(v_id, p.data);
      if v_problem is not null then raise exception using message = v_problem, errcode = 'P0001'; end if;
      if jsonb_array_length(coalesce(p.data -> 'slots', '[]'::jsonb)) > 0 then
        v_problem := public.apply_class_times(v_id, p.data -> 'slots');
        if v_problem is not null then raise exception using message = v_problem, errcode = 'P0001'; end if;
      end if;
    exception when raise_exception then
      return jsonb_build_object('reason', sqlerrm);
    end;
  end if;
  update public.class_proposals x set status = case when p_approve then 'approved' else 'rejected' end,
         note = v_note, decided_by = auth.uid(), decided_at = now(),
         offering_id = coalesce(v_id, x.offering_id)
   where x.id = p.id;
  perform public.audit(p.center_id, case when p_approve then 'approve' else 'reject' end, 'class_proposal',
                       p.id::text, jsonb_build_object('offering_id', coalesce(v_id, p.offering_id)));
  return jsonb_build_object('outcome', case when p_approve then 'approved' else 'rejected' end,
                            'offering_id', coalesce(v_id, p.offering_id));
end;
$$;

-- ---------------------------------------------------------------------------
-- Booking management of independent classes (the teacher is the organizer)
-- ---------------------------------------------------------------------------
create function public.teacher_set_booking_enabled(p_offering_id text, p_enabled boolean)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_teacher text := public.owns_independent_class(p_offering_id);
begin
  if v_teacher is null then return jsonb_build_object('reason', 'not_found'); end if;
  if p_enabled and public.teacher_independence_problem(v_teacher) is not null then
    return jsonb_build_object('reason', public.teacher_independence_problem(v_teacher));
  end if;
  begin
    insert into public.group_booking_settings (offering_id, bookings_enabled, requires_registration, is_demo)
    select o.id, coalesce(p_enabled, false), false, o.is_demo from public.offerings o where o.id = p_offering_id
    on conflict (offering_id) do update set bookings_enabled = excluded.bookings_enabled,
      requires_registration = false;
  exception when check_violation then
    return jsonb_build_object('reason', 'not_eligible');
  end;
  perform public.audit(null, 'booking_settings', 'independent_class', p_offering_id,
                       jsonb_build_object('enabled', p_enabled));
  return jsonb_build_object('outcome', 'saved');
end;
$$;

create function public.teacher_save_period(
  p_offering_id text, p_period_id text, p_label text, p_starts_on date, p_ends_on date, p_opens_on date,
  p_price_piasters integer, p_quota integer, p_bookings_open boolean default true)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_teacher text := public.owns_independent_class(p_offering_id);
  today date := public.cairo_today(public.app_now());
  d public.class_details%rowtype;
  v_demo boolean;
  v_label text := btrim(coalesce(p_label, ''));
  v_id text := p_period_id;
  v_sessions integer;
  v_used integer;
begin
  if v_teacher is null then return jsonb_build_object('reason', 'not_found'); end if;
  select * into d from public.class_details x where x.offering_id = p_offering_id;
  if char_length(v_label) not between 1 and 80 or p_starts_on is null or p_ends_on is null or p_opens_on is null
     or p_ends_on < p_starts_on or p_opens_on > p_starts_on or p_ends_on > p_starts_on + 366 or p_ends_on < today then
    return jsonb_build_object('reason', 'invalid_dates');
  end if;
  if p_price_piasters is null or p_price_piasters not between 0 and 100000000 then
    return jsonb_build_object('reason', 'invalid_price');
  end if;
  -- Never more seats than the class holds.
  if p_quota is null or p_quota < 0 or p_quota > coalesce(d.capacity, 0) then
    return jsonb_build_object('reason', 'invalid_quota');
  end if;
  select o.is_demo into v_demo from public.offerings o where o.id = p_offering_id;
  if v_id is null then
    begin
      insert into public.booking_periods (offering_id, kind, label, starts_on, ends_on, opens_on, price_piasters,
                                          quota, quota_confirmed_on, bookings_open, is_demo)
      values (p_offering_id, 'course', v_label, p_starts_on, p_ends_on, p_opens_on, p_price_piasters,
              p_quota, today, coalesce(p_bookings_open, true), v_demo)
      returning booking_periods.id into v_id;
      insert into public.period_sessions (period_id, session_date, start_time, end_time)
      select v_id, x::date, s.start_time, s.end_time
        from public.schedule_slots s
        join generate_series(p_starts_on, p_ends_on, interval '1 day') x
          on lower(to_char(x, 'FMDay')) = s.day
       where s.offering_id = p_offering_id
      on conflict do nothing;
      get diagnostics v_sessions = row_count;
      if v_sessions = 0 then raise exception using message = 'no_sessions', errcode = 'P0001'; end if;
    exception when raise_exception then
      return jsonb_build_object('reason', sqlerrm);
    end;
  else
    -- The lock request_booking takes.
    perform 1 from public.booking_periods p where p.id = v_id and p.offering_id = p_offering_id
       and p.starts_on = p_starts_on and p.ends_on = p_ends_on for update;
    if not found then return jsonb_build_object('reason', 'dates_fixed'); end if;
    v_used := public.period_seats_used(v_id);
    if p_quota < v_used then return jsonb_build_object('reason', 'quota_below_used', 'used', v_used); end if;
    update public.booking_periods p set label = v_label, opens_on = p_opens_on, price_piasters = p_price_piasters,
           quota = p_quota, quota_confirmed_on = today, bookings_open = coalesce(p_bookings_open, true)
     where p.id = v_id;
  end if;
  perform public.audit(null, case when p_period_id is null then 'create' else 'update' end, 'period', v_id,
                       jsonb_build_object('quota', p_quota));
  return jsonb_build_object('outcome', 'saved', 'period_id', v_id);
end;
$$;

-- Requests and confirmed students of the teacher's independent classes: name
-- and grade only (no phone, no birth date).
create function public.teacher_booking_requests(p_teacher_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_now timestamptz := public.app_now();
begin
  if auth.uid() is null or not public.is_teacher_account(p_teacher_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  return jsonb_build_object('outcome', 'requests', 'requests', coalesce((
    select jsonb_agg(jsonb_build_object(
             'booking_id', b.id, 'offering_id', o.id, 'title', d.title, 'period', p.label,
             'student', nullif(btrim(concat_ws(' ', a.first_name, a.last_name)), ''),
             'grade', gr.name,
             'status', case when b.status = 'pending' and v_now >= b.hold_ends_at then 'expired' else b.status end,
             'requested_at', b.requested_at, 'hold_ends_at', b.hold_ends_at, 'reason', b.reason)
             order by (b.status <> 'pending'), b.requested_at desc)
      from public.bookings b
      join public.booking_periods p on p.id = b.period_id
      join public.offerings o on o.id = p.offering_id and o.teacher_id = p_teacher_id
      join public.class_details d on d.offering_id = o.id and d.hosting <> 'center'
      left join public.student_profiles a on a.id = b.student_id
      left join public.grades gr on gr.id = a.grade_id
     where p.ends_on >= public.cairo_today(v_now) - 31), '[]'::jsonb));
end;
$$;

create function public.teacher_decide_booking(p_booking_id uuid, p_confirm boolean, p_reason text default null)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  at_time timestamptz := public.app_now();
  b public.bookings;
  p public.booking_periods;
  v_taken integer;
begin
  select * into b from public.bookings x where x.id = p_booking_id;
  select * into p from public.booking_periods x where x.id = b.period_id for update;
  if b.id is null or public.owns_independent_class(p.offering_id) is null then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_found');
  end if;
  select * into b from public.bookings x where x.id = p_booking_id for update;
  if b.status <> 'pending' then return jsonb_build_object('outcome', 'refused', 'reason', 'not_pending'); end if;
  if at_time >= b.hold_ends_at then return jsonb_build_object('outcome', 'refused', 'reason', 'expired'); end if;
  if not p_confirm then
    if nullif(btrim(coalesce(p_reason, '')), '') is null then
      return jsonb_build_object('outcome', 'refused', 'reason', 'reason_required');
    end if;
    update public.bookings x set status = 'rejected', ended_by = 'center', reason = btrim(p_reason),
           decided_at = at_time, decided_by = auth.uid() where x.id = b.id;
    return jsonb_build_object('outcome', 'decided', 'booking_id', b.id, 'status', 'rejected');
  end if;
  select count(*) into v_taken from public.bookings x
   where x.period_id = p.id and x.status = 'confirmed' and x.id <> b.id;
  if v_taken >= p.quota then return jsonb_build_object('outcome', 'refused', 'reason', 'no_seats'); end if;
  begin
    update public.bookings x set status = 'confirmed', decided_at = at_time, decided_by = auth.uid()
     where x.id = b.id;
  exception when check_violation then
    return jsonb_build_object('outcome', 'refused', 'reason', 'not_authorized');
  end;
  return jsonb_build_object('outcome', 'decided', 'booking_id', b.id, 'status', 'confirmed');
end;
$$;

-- The venue, join link and payment instructions: for the confirmed student.
create function public.my_class_access(p_booking_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v jsonb;
begin
  select jsonb_build_object('outcome', 'access', 'hosting', d.hosting, 'delivery_mode', d.delivery_mode,
           'venue_address', x.venue_address, 'online_platform', d.online_platform, 'join_url', x.join_url,
           'payment_instructions', x.payment_instructions)
    into v
    from public.bookings b
    join public.booking_periods p on p.id = b.period_id
    join public.class_details d on d.offering_id = p.offering_id
    left join public.class_private x on x.offering_id = p.offering_id
   where b.id = p_booking_id and b.student_id = auth.uid() and b.status = 'confirmed'
     and not public.is_suspended(auth.uid());
  return coalesce(v, jsonb_build_object('reason', 'not_found'));
end;
$$;

-- The owner's own view of their classes' new facts.
create function public.teacher_class_extras(p_teacher_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not public.is_teacher_account(p_teacher_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  return jsonb_build_object('outcome', 'extras',
    'independence_problem', public.teacher_independence_problem(p_teacher_id),
    'branches', coalesce((
      select jsonb_agg(jsonb_build_object('id', b.id, 'name', b.name, 'center', c.name) order by c.name, b.name)
        from public.teacher_center_affiliations a
        join public.centers c on c.id = a.center_id
        join public.branches b on b.center_id = c.id
       where a.teacher_id = p_teacher_id and a.status = 'active'), '[]'::jsonb),
    'areas', coalesce((
      select jsonb_agg(jsonb_build_object('id', a.id, 'name', a.name, 'governorate', g.name)
               order by g.sort_order, g.name, a.sort_order, a.name)
        from public.areas a
        join public.governorates g on g.id = a.governorate_id
       where a.active and g.active), '[]'::jsonb),
    'classes', coalesce((
      select jsonb_agg(jsonb_build_object('offering_id', o.id, 'hosting', d.hosting, 'status', o.status,
               'price_piasters', o.price_piasters, 'price_unit', o.price_unit,
               'bookings_enabled', coalesce((select s.bookings_enabled from public.group_booking_settings s
                                              where s.offering_id = o.id), false),
               'slots', coalesce((select jsonb_agg(jsonb_build_object('day', s.day,
                            'start', to_char(s.start_time, 'HH24:MI'), 'end', to_char(s.end_time, 'HH24:MI'))
                            order by s.day, s.start_time)
                          from public.schedule_slots s where s.offering_id = o.id), '[]'::jsonb),
               'delivery_mode', d.delivery_mode, 'title', d.title, 'description', d.description,
               'starts_on', d.starts_on, 'ends_on', d.ends_on, 'capacity', d.capacity, 'group_name', d.group_name,
               'area_id', d.area_id, 'online_platform', d.online_platform, 'review_status', d.review_status,
               'review_note', d.review_note, 'subject_id', o.subject_id, 'system_id', o.system_id,
               'track_scope', o.track_scope, 'track_ids', o.track_ids, 'academic_year_id', o.academic_year_id,
               'grade_ids', (select jsonb_agg(g.grade_id) from public.offering_grades g where g.offering_id = o.id),
               'venue_address', case when d.hosting <> 'center' then x.venue_address end,
               'join_url', case when d.hosting <> 'center' then x.join_url end,
               'payment_instructions', case when d.hosting <> 'center' then x.payment_instructions end))
        from public.offerings o
        join public.class_details d on d.offering_id = o.id
        left join public.class_private x on x.offering_id = o.id
       where o.teacher_id = p_teacher_id), '[]'::jsonb),
    'subjects', coalesce((select jsonb_agg(s.id) from public.subjects s
        where s.active and (s.id = (select t.main_subject_id from public.teachers t where t.id = p_teacher_id)
           or s.id in (select ts.subject_id from public.teacher_subjects ts where ts.teacher_id = p_teacher_id))),
      '[]'::jsonb));
end;
$$;

-- No ticket where there is nothing to check in to: a class with no center, or
-- an online class.
alter function public.my_ticket(uuid, date, time) rename to my_ticket_at_center;
revoke all on function public.my_ticket_at_center(uuid, date, time) from public, anon, authenticated;
create function public.my_ticket(p_booking_id uuid, p_date date, p_start time)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  if exists (select 1 from public.bookings b
               join public.booking_periods p on p.id = b.period_id
               left join public.class_details d on d.offering_id = p.offering_id
              where b.id = p_booking_id and b.student_id = auth.uid()
                and (public.offering_center(p.offering_id) is null or d.delivery_mode = 'online')) then
    return jsonb_build_object('reason', 'no_ticket_for_this_class');
  end if;
  return public.my_ticket_at_center(p_booking_id, p_date, p_start);
end;
$$;

do $$
declare f text;
begin
  foreach f in array array[
    'teacher_save_class(text, text, jsonb)', 'teacher_submit_class(text)',
    'teacher_set_class_listed(text, boolean)', 'admin_class_reviews()',
    'admin_review_class(text, boolean, text)', 'center_set_class_details(text, jsonb)',
    'center_class_details(text)',
    'teacher_propose_class(text, text, text, jsonb)', 'teacher_class_proposals(text)',
    'teacher_withdraw_proposal(uuid)', 'center_class_proposals(text)',
    'center_decide_class_proposal(uuid, boolean, text)', 'teacher_set_booking_enabled(text, boolean)',
    'teacher_save_period(text, text, text, date, date, date, integer, integer, boolean)',
    'teacher_booking_requests(text)', 'teacher_decide_booking(uuid, boolean, text)',
    'my_class_access(uuid)', 'teacher_class_extras(text)', 'my_ticket(uuid, date, time)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end;
$$;

commit;
