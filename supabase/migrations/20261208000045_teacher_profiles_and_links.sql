-- Teacher professional profiles and external links.
--
-- * teacher_profile_details: optional experience, qualifications and teaching
--   modes, written by the teacher (or an administrator). Nothing is filled in
--   by default and none of it is verified by Thanawia.
-- * teacher_links: the teacher's own platform, website, social pages and
--   professional WhatsApp. HTTPS only; each platform only on its own domain.
--   A link added or changed by a teacher waits for an administrator before
--   students see it; an administrator can hide it again.
-- Login email and account phone are never copied here.
begin;

create table public.teacher_profile_details (
  teacher_id text primary key references public.teachers (id) on delete cascade,
  experience text check (experience is null or char_length(btrim(experience)) between 1 and 600),
  qualifications text check (qualifications is null or char_length(btrim(qualifications)) between 1 and 600),
  delivery_modes text[] not null default '{}'
    check (delivery_modes <@ array['in_person', 'online', 'hybrid']),
  updated_at timestamptz not null default now()
);

create table public.teacher_links (
  id uuid primary key default gen_random_uuid(),
  teacher_id text not null references public.teachers (id) on delete cascade,
  kind text not null check (kind in
    ('lms', 'website', 'facebook', 'instagram', 'youtube', 'tiktok', 'whatsapp', 'other')),
  label text check (label is null or char_length(btrim(label)) between 1 and 60),
  url text not null check (char_length(url) <= 300),
  status text not null default 'pending' check (status in ('pending', 'approved', 'hidden')),
  review_note text check (review_note is null or char_length(review_note) <= 300),
  reviewed_by uuid references auth.users (id) on delete set null,
  reviewed_at timestamptz,
  updated_at timestamptz not null default now(),
  unique (teacher_id, kind)
);

-- The one link each kind may hold, or null when it is not acceptable.
create function public.normalize_teacher_link(p_kind text, p_value text)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  v text := btrim(coalesce(p_value, ''));
  v_digits text;
  v_host text;
  v_rest text;
begin
  -- A WhatsApp number (spaces allowed) becomes its public chat address.
  if p_kind = 'whatsapp' and char_length(v) <= 30 and v ~ '^\+?[0-9 ()-]+$' then
    v_digits := regexp_replace(v, '[^0-9]', '', 'g');
    if v_digits ~ '^01[0125][0-9]{8}$' then v_digits := '2' || v_digits; end if;
    if v_digits !~ '^[1-9][0-9]{9,14}$' then return null; end if;
    return 'https://wa.me/' || v_digits;
  end if;
  if v = '' or char_length(v) > 300 or v ~ '[[:space:][:cntrl:]<>"\\^`{}|]' then
    return null;
  end if;
  if v !~* '^[a-z][a-z0-9+.-]*:' then v := 'https://' || v; end if;
  if v !~* '^https://' then return null; end if;
  v := 'https://' || substr(v, 9);
  v_host := lower(substring(v from '^https://([^/?#]*)'));
  v_rest := coalesce(substring(v from '^https://[^/?#]*(.*)$'), '');
  -- A plain public host name: no user, no port, no address by number.
  if v_host is null or v_host !~ '^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z][a-z0-9-]{1,23}$'
     or v_host ~ '\.(local|internal|localhost|test|invalid|example)$' then
    return null;
  end if;
  -- The parentheses matter: plpgsql would otherwise end the IF at the first THEN.
  if not (case p_kind
    when 'facebook' then v_host ~ '^((www|m)\.)?(facebook|fb)\.com$' or v_host = 'fb.me'
    when 'instagram' then v_host ~ '^(www\.)?instagram\.com$'
    when 'youtube' then v_host ~ '^((www|m)\.)?youtube\.com$' or v_host = 'youtu.be'
    when 'tiktok' then v_host ~ '^((www|vm)\.)?tiktok\.com$'
    when 'whatsapp' then v_host in ('wa.me', 'api.whatsapp.com', 'chat.whatsapp.com')
    else true
  end) then
    return null;
  end if;
  return 'https://' || v_host || v_rest;
end;
$$;

alter table public.teacher_profile_details enable row level security;
alter table public.teacher_links enable row level security;
revoke all on public.teacher_profile_details, public.teacher_links from public, anon, authenticated;
grant select on public.teacher_profile_details to anon, authenticated;
grant select (id, teacher_id, kind, label, url, status) on public.teacher_links to anon, authenticated;
-- The subquery obeys the teachers policies, so real-catalog mode applies too.
create policy "details of listed teachers are public" on public.teacher_profile_details
  for select to anon, authenticated
  using (exists (select 1 from public.teachers t where t.id = teacher_id and t.status = 'published'));
create policy "approved links of listed teachers are public" on public.teacher_links
  for select to anon, authenticated
  using (status = 'approved'
         and exists (select 1 from public.teachers t where t.id = teacher_id and t.status = 'published'));

create function public.teacher_extras_json(p_teacher_id text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'experience', d.experience, 'qualifications', d.qualifications,
    'delivery_modes', to_jsonb(coalesce(d.delivery_modes, '{}')),
    'links', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'kind', l.kind, 'label', l.label,
               'url', l.url, 'status', l.status, 'review_note', l.review_note) order by l.kind)
             from public.teacher_links l where l.teacher_id = p_teacher_id), '[]'::jsonb))
    from (select 1) one
    left join public.teacher_profile_details d on d.teacher_id = p_teacher_id
$$;
revoke all on function public.teacher_extras_json(text) from public, anon, authenticated;

-- Shared writes. [p_by_admin] approves at once; a teacher's change waits.
create function public.write_teacher_details(p_teacher_id text, p_experience text, p_qualifications text,
                                             p_modes text[])
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_exp text := nullif(btrim(coalesce(p_experience, '')), '');
  v_qual text := nullif(btrim(coalesce(p_qualifications, '')), '');
  v_modes text[] := array(select distinct m from unnest(coalesce(p_modes, '{}')) m order by m);
begin
  if char_length(coalesce(v_exp, '')) > 600 or char_length(coalesce(v_qual, '')) > 600
     or not v_modes <@ array['in_person', 'online', 'hybrid'] then
    return jsonb_build_object('reason', 'invalid_details');
  end if;
  insert into public.teacher_profile_details (teacher_id, experience, qualifications, delivery_modes)
  values (p_teacher_id, v_exp, v_qual, v_modes)
  on conflict (teacher_id) do update
    set experience = excluded.experience, qualifications = excluded.qualifications,
        delivery_modes = excluded.delivery_modes, updated_at = now();
  return jsonb_build_object('outcome', 'saved');
end;
$$;
revoke all on function public.write_teacher_details(text, text, text, text[]) from public, anon, authenticated;

create function public.write_teacher_link(p_teacher_id text, p_kind text, p_label text, p_url text,
                                          p_by_admin boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_label text := nullif(btrim(coalesce(p_label, '')), '');
  v_url text;
  old public.teacher_links%rowtype;
begin
  if p_kind is null or p_kind not in
     ('lms', 'website', 'facebook', 'instagram', 'youtube', 'tiktok', 'whatsapp', 'other') then
    return jsonb_build_object('reason', 'invalid_kind');
  end if;
  -- An empty address removes the link.
  if btrim(coalesce(p_url, '')) = '' then
    delete from public.teacher_links l where l.teacher_id = p_teacher_id and l.kind = p_kind;
    return jsonb_build_object('outcome', 'removed');
  end if;
  if char_length(coalesce(v_label, '')) > 60 or (p_kind in ('lms', 'other') and v_label is null) then
    return jsonb_build_object('reason', 'label_required');
  end if;
  v_url := public.normalize_teacher_link(p_kind, p_url);
  if v_url is null then return jsonb_build_object('reason', 'invalid_link'); end if;
  select * into old from public.teacher_links l where l.teacher_id = p_teacher_id and l.kind = p_kind for update;
  if old.id is null then
    insert into public.teacher_links (teacher_id, kind, label, url, status, reviewed_by, reviewed_at)
    values (p_teacher_id, p_kind, v_label, v_url, case when p_by_admin then 'approved' else 'pending' end,
            case when p_by_admin then auth.uid() end, case when p_by_admin then now() end);
  elsif old.url is distinct from v_url or old.label is distinct from v_label or p_by_admin then
    update public.teacher_links l
       set label = v_label, url = v_url, updated_at = now(),
           status = case when p_by_admin then 'approved' else 'pending' end,
           review_note = null,
           reviewed_by = case when p_by_admin then auth.uid() end,
           reviewed_at = case when p_by_admin then now() end
     where l.id = old.id;
  end if;
  return jsonb_build_object('outcome', 'saved', 'url', v_url);
end;
$$;
revoke all on function public.write_teacher_link(text, text, text, text, boolean) from public, anon, authenticated;

create function public.teacher_profile_extras(p_teacher_id text)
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
  return jsonb_build_object('outcome', 'extras', 'extras', public.teacher_extras_json(p_teacher_id));
end;
$$;

create function public.teacher_save_details(p_teacher_id text, p_experience text, p_qualifications text,
                                            p_modes text[])
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not public.is_teacher_account(p_teacher_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  return public.write_teacher_details(p_teacher_id, p_experience, p_qualifications, p_modes);
end;
$$;

create function public.teacher_save_link(p_teacher_id text, p_kind text, p_label text, p_url text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not public.is_teacher_account(p_teacher_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  return public.write_teacher_link(p_teacher_id, p_kind, p_label, p_url, false);
end;
$$;

create function public.admin_teacher_extras(p_teacher_id text)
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
  if not exists (select 1 from public.teachers t where t.id = p_teacher_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  return jsonb_build_object('outcome', 'extras', 'extras', public.teacher_extras_json(p_teacher_id));
end;
$$;

create function public.admin_save_teacher_profile(p_teacher_id text, p_experience text, p_qualifications text,
                                                  p_modes text[])
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  r jsonb;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if not exists (select 1 from public.teachers t where t.id = p_teacher_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  r := public.write_teacher_details(p_teacher_id, p_experience, p_qualifications, p_modes);
  if r ? 'outcome' then
    perform public.admin_audit('update_profile', 'teacher', p_teacher_id, null, null, '{}'::jsonb);
  end if;
  return r;
end;
$$;

create function public.admin_save_teacher_link(p_teacher_id text, p_kind text, p_label text, p_url text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  r jsonb;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if not exists (select 1 from public.teachers t where t.id = p_teacher_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  r := public.write_teacher_link(p_teacher_id, p_kind, p_label, p_url, true);
  if r ? 'outcome' then
    perform public.admin_audit('save_link', 'teacher', p_teacher_id, null, null,
                               jsonb_build_object('kind', p_kind, 'url', r ->> 'url'));
  end if;
  return r;
end;
$$;

create function public.admin_review_teacher_link(p_link_id uuid, p_approve boolean, p_note text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  l public.teacher_links%rowtype;
  v_note text := nullif(btrim(coalesce(p_note, '')), '');
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  select * into l from public.teacher_links x where x.id = p_link_id for update;
  if l.id is null then return jsonb_build_object('reason', 'not_found'); end if;
  if not p_approve and (v_note is null or char_length(v_note) not between 3 and 300) then
    return jsonb_build_object('reason', 'reason_required');
  end if;
  update public.teacher_links x set status = case when p_approve then 'approved' else 'hidden' end,
         review_note = case when p_approve then null else v_note end,
         reviewed_by = auth.uid(), reviewed_at = now(), updated_at = now()
   where x.id = l.id;
  perform public.admin_audit(case when p_approve then 'approve_link' else 'hide_link' end, 'teacher',
                             l.teacher_id, null, v_note, jsonb_build_object('kind', l.kind, 'url', l.url));
  return jsonb_build_object('outcome', 'saved');
end;
$$;

do $$
declare f text;
begin
  foreach f in array array[
    'teacher_profile_extras(text)', 'teacher_save_details(text, text, text, text[])',
    'teacher_save_link(text, text, text, text)', 'admin_teacher_extras(text)',
    'admin_save_teacher_profile(text, text, text, text[])', 'admin_save_teacher_link(text, text, text, text)',
    'admin_review_teacher_link(uuid, boolean, text)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end;
$$;

commit;
