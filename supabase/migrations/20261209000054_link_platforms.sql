-- Thanawia, migration 54: which platform a teacher's link is (9 December 2026).
--
-- * Telegram joins the link types.
-- * A learning-platform link may say which platform it is (a controlled list).
--   Google Classroom, Microsoft Teams and Zoom are accepted only on their own
--   web addresses, so no other link can carry their logo. Moodle is installed on
--   anyone's server, so any https address may be Moodle.
-- * Existing links keep their address, name and review state; their platform
--   stays empty and the app recognises it from the address where it can.
-- * Moderation is unchanged: a teacher's change, the platform included, waits
--   for an administrator.

begin;

alter table public.teacher_links drop constraint teacher_links_kind_check;
alter table public.teacher_links add constraint teacher_links_kind_check check (kind in
  ('lms', 'website', 'facebook', 'instagram', 'youtube', 'tiktok', 'whatsapp', 'telegram', 'other'));

alter table public.teacher_links add column platform text;
alter table public.teacher_links add constraint teacher_links_platform_check check (
  platform is null or (kind = 'lms' and platform in
    ('google_classroom', 'moodle', 'microsoft_teams', 'zoom', 'own_platform', 'other')));
grant select (platform) on public.teacher_links to anon, authenticated;

alter function public.normalize_teacher_link(text, text) rename to normalize_teacher_link_basic;

create function public.normalize_teacher_link(p_kind text, p_value text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case
    when p_kind = 'telegram' then
      (select v from (select public.normalize_teacher_link_basic('website', p_value) as v) x
        where lower(substring(v from '^https://([^/?#]*)')) in ('t.me', 'telegram.me'))
    else public.normalize_teacher_link_basic(p_kind, p_value)
  end
$$;

-- Whether [p_url] (already normalized) may be presented as [p_platform].
create function public.link_platform_fits(p_platform text, p_url text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select case p_platform
    when 'google_classroom' then h = 'classroom.google.com'
    when 'microsoft_teams' then h in ('teams.microsoft.com', 'teams.live.com', 'teams.cloud.microsoft')
    when 'zoom' then h ~ '^([a-z0-9-]+\.)*zoom\.(us|com)$'
    else true
  end
    from (select lower(substring(p_url from '^https://([^/?#]*)')) as h) x
$$;
revoke all on function
  public.normalize_teacher_link_basic(text, text),
  public.normalize_teacher_link(text, text),
  public.link_platform_fits(text, text)
  from public, anon, authenticated;

drop function public.teacher_save_link(text, text, text, text);
drop function public.admin_save_teacher_link(text, text, text, text);
drop function public.write_teacher_link(text, text, text, text, boolean);

create function public.write_teacher_link(p_teacher_id text, p_kind text, p_label text, p_url text,
                                          p_by_admin boolean, p_platform text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_label text := nullif(btrim(coalesce(p_label, '')), '');
  v_url text;
  v_platform text := nullif(btrim(coalesce(p_platform, '')), '');
  old public.teacher_links%rowtype;
begin
  if p_kind is null or p_kind not in
     ('lms', 'website', 'facebook', 'instagram', 'youtube', 'tiktok', 'whatsapp', 'telegram', 'other') then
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
  if p_kind <> 'lms' then
    v_platform := null;
  elsif p_platform is null then
    -- Nothing said (an earlier dashboard): keep the choice while it still fits.
    v_platform := case when public.link_platform_fits(old.platform, v_url) then old.platform end;
  elsif v_platform is not null then
    if v_platform not in ('google_classroom', 'moodle', 'microsoft_teams', 'zoom', 'own_platform', 'other') then
      return jsonb_build_object('reason', 'invalid_platform');
    end if;
    if not public.link_platform_fits(v_platform, v_url) then
      return jsonb_build_object('reason', 'platform_mismatch');
    end if;
  end if;
  if old.id is null then
    insert into public.teacher_links (teacher_id, kind, label, url, platform, status, reviewed_by, reviewed_at)
    values (p_teacher_id, p_kind, v_label, v_url, v_platform, case when p_by_admin then 'approved' else 'pending' end,
            case when p_by_admin then auth.uid() end, case when p_by_admin then now() end);
  elsif old.url is distinct from v_url or old.label is distinct from v_label
        or old.platform is distinct from v_platform or p_by_admin then
    update public.teacher_links l
       set label = v_label, url = v_url, platform = v_platform, updated_at = now(),
           status = case when p_by_admin then 'approved' else 'pending' end,
           review_note = null,
           reviewed_by = case when p_by_admin then auth.uid() end,
           reviewed_at = case when p_by_admin then now() end
     where l.id = old.id;
  end if;
  return jsonb_build_object('outcome', 'saved', 'url', v_url);
end;
$$;

create function public.teacher_save_link(p_teacher_id text, p_kind text, p_label text, p_url text,
                                         p_platform text default null)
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
  return public.write_teacher_link(p_teacher_id, p_kind, p_label, p_url, false, p_platform);
end;
$$;

create function public.admin_save_teacher_link(p_teacher_id text, p_kind text, p_label text, p_url text,
                                               p_platform text default null)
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
  r := public.write_teacher_link(p_teacher_id, p_kind, p_label, p_url, true, p_platform);
  if r ? 'outcome' then
    perform public.admin_audit('save_link', 'teacher', p_teacher_id, null, null,
                               jsonb_build_object('kind', p_kind, 'url', r ->> 'url'));
  end if;
  return r;
end;
$$;

create or replace function public.teacher_extras_json(p_teacher_id text)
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
               'url', l.url, 'platform', l.platform, 'status', l.status, 'review_note', l.review_note) order by l.kind)
             from public.teacher_links l where l.teacher_id = p_teacher_id), '[]'::jsonb))
    from (select 1) one
    left join public.teacher_profile_details d on d.teacher_id = p_teacher_id
$$;

revoke all on function public.write_teacher_link(text, text, text, text, boolean, text)
  from public, anon, authenticated;
revoke all on function
  public.teacher_save_link(text, text, text, text, text),
  public.admin_save_teacher_link(text, text, text, text, text)
  from public, anon;
grant execute on function
  public.teacher_save_link(text, text, text, text, text),
  public.admin_save_teacher_link(text, text, text, text, text)
  to authenticated;

commit;
