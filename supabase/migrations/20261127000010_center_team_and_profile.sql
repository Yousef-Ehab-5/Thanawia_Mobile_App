-- Thanawia: the center's teachers, staff and public profile (Center Dashboard,
-- Phase 4C/4D).
--
-- WHAT THIS ADDS
-- * Teacher assignments: a center OWNER asks for a published teacher to be
--   assigned (pending); the TEACHER (Teacher Dashboard, later) or a Thanawia
--   administrator accepts or declines. A center never makes an assignment
--   active by itself, so it cannot claim a teacher who does not work there.
--   The owner ends an assignment only when the teacher has no listed class at
--   the center.
-- * Staff: the owner lists the center's members, adds an existing account as
--   center STAFF (never as owner: no escalation) and removes staff. Owners
--   are granted and removed only by a Thanawia administrator.
-- * Profile: the owner edits the public description and the cover photo,
--   which must be a file of the center's own folder in the center-photos
--   bucket (upload policy of migration 5).
-- Every change is a SECURITY DEFINER function with the usual JSON answer and
-- an audit entry. Clients still write no table directly.

begin;

-- ---------------------------------------------------------------------------
-- Teacher assignments
-- ---------------------------------------------------------------------------
create function public.center_request_teacher(p_center_id text, p_teacher_id text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  demo boolean;
  current_status text;
begin
  if auth.uid() is null or not public.is_center_owner(p_center_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  select c.is_demo into demo from public.centers c where c.id = p_center_id;
  -- Only a published teacher, and never a demo teacher at a real center or
  -- the other way round.
  if not exists (select 1 from public.teachers t
                  where t.id = p_teacher_id and t.status = 'published' and t.is_demo = coalesce(demo, false)) then
    return jsonb_build_object('reason', 'invalid_teacher');
  end if;
  select a.status into current_status from public.teacher_center_affiliations a
   where a.teacher_id = p_teacher_id and a.center_id = p_center_id
   for update;
  if current_status in ('pending', 'active') then
    return jsonb_build_object('reason', 'already_assigned', 'status', current_status);
  end if;
  if current_status = 'ended' then
    update public.teacher_center_affiliations a
       set status = 'pending', requested_by = auth.uid(), decided_by = null, decided_at = null,
           created_at = now()
     where a.teacher_id = p_teacher_id and a.center_id = p_center_id;
  else
    insert into public.teacher_center_affiliations (teacher_id, center_id, status, requested_by)
    values (p_teacher_id, p_center_id, 'pending', auth.uid());
  end if;
  perform public.audit(p_center_id, 'request', 'teacher_assignment', p_teacher_id, '{}'::jsonb);
  return jsonb_build_object('outcome', 'requested');
end;
$$;

create function public.center_end_teacher(p_center_id text, p_teacher_id text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  current_status text;
begin
  if auth.uid() is null or not public.is_center_owner(p_center_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  select a.status into current_status from public.teacher_center_affiliations a
   where a.teacher_id = p_teacher_id and a.center_id = p_center_id
   for update;
  if current_status is null or current_status = 'ended' then
    return jsonb_build_object('reason', 'not_found');
  end if;
  -- Students would otherwise see a class of a teacher no longer at the center.
  if exists (select 1 from public.offerings o join public.branches b on b.id = o.branch_id
              where o.teacher_id = p_teacher_id and b.center_id = p_center_id and o.status = 'published') then
    return jsonb_build_object('reason', 'teacher_has_classes');
  end if;
  update public.teacher_center_affiliations a
     set status = 'ended', decided_by = auth.uid(), decided_at = now()
   where a.teacher_id = p_teacher_id and a.center_id = p_center_id;
  perform public.audit(p_center_id, case when current_status = 'pending' then 'withdraw' else 'end' end,
                       'teacher_assignment', p_teacher_id, '{}'::jsonb);
  return jsonb_build_object('outcome', 'ended');
end;
$$;

-- The teacher (or a Thanawia administrator) answers a center's request.
create function public.decide_teacher_assignment(p_teacher_id text, p_center_id text, p_accept boolean)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  current_status text;
begin
  if auth.uid() is null or not public.is_teacher_account(p_teacher_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  select a.status into current_status from public.teacher_center_affiliations a
   where a.teacher_id = p_teacher_id and a.center_id = p_center_id
   for update;
  if current_status is null then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if current_status <> 'pending' then
    return jsonb_build_object('reason', 'not_pending', 'status', current_status);
  end if;
  update public.teacher_center_affiliations a
     set status = case when p_accept then 'active' else 'ended' end,
         decided_by = auth.uid(), decided_at = now()
   where a.teacher_id = p_teacher_id and a.center_id = p_center_id;
  perform public.audit(p_center_id, case when p_accept then 'accept' else 'decline' end,
                       'teacher_assignment', p_teacher_id, '{}'::jsonb);
  return jsonb_build_object('outcome', case when p_accept then 'active' else 'declined' end);
end;
$$;

-- ---------------------------------------------------------------------------
-- Staff
-- ---------------------------------------------------------------------------
-- The center's members, for its owners only (anyone else gets no rows).
create function public.center_members(p_center_id text)
returns table (grant_id uuid, email text, role text, granted_at timestamptz, is_me boolean)
language sql
stable
security definer
set search_path = ''
as $$
  select g.id, u.email::text, g.role, g.created_at, g.account_id = auth.uid()
    from public.role_grants g
    join auth.users u on u.id = g.account_id
   where public.is_center_owner(p_center_id)
     and g.center_id = p_center_id and g.status = 'active'
     and g.role in ('center_owner', 'center_staff')
   order by g.role, g.created_at
$$;

create function public.center_add_staff(p_center_id text, p_email text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_account uuid;
  v_grant uuid;
begin
  if auth.uid() is null or not public.is_center_owner(p_center_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  select u.id into v_account from auth.users u
   where lower(u.email) = lower(btrim(coalesce(p_email, '')));
  if v_account is null then
    return jsonb_build_object('reason', 'account_not_found');
  end if;
  if exists (select 1 from public.role_grants g
              where g.account_id = v_account and g.center_id = p_center_id and g.status = 'active'
                and g.role in ('center_owner', 'center_staff')) then
    return jsonb_build_object('reason', 'already_member');
  end if;
  -- Always staff: an owner cannot create another owner.
  insert into public.role_grants (account_id, role, center_id, granted_by)
  values (v_account, 'center_staff', p_center_id, auth.uid())
  returning id into v_grant;
  perform public.audit(p_center_id, 'grant', 'staff', v_grant::text, '{}'::jsonb);
  return jsonb_build_object('outcome', 'added', 'grant_id', v_grant);
end;
$$;

create function public.center_remove_staff(p_center_id text, p_grant_id uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_role text;
begin
  if auth.uid() is null or not public.is_center_owner(p_center_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  select g.role into v_role from public.role_grants g
   where g.id = p_grant_id and g.center_id = p_center_id and g.status = 'active'
   for update;
  if v_role is null then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if v_role <> 'center_staff' then
    return jsonb_build_object('reason', 'owner_grant');
  end if;
  update public.role_grants g set status = 'revoked', revoked_at = now() where g.id = p_grant_id;
  perform public.audit(p_center_id, 'revoke', 'staff', p_grant_id::text, '{}'::jsonb);
  return jsonb_build_object('outcome', 'removed');
end;
$$;

-- ---------------------------------------------------------------------------
-- Public profile
-- ---------------------------------------------------------------------------
create function public.center_save_profile(p_center_id text, p_description text, p_cover_path text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_description text := nullif(btrim(coalesce(p_description, '')), '');
  v_cover text := nullif(btrim(coalesce(p_cover_path, '')), '');
begin
  if auth.uid() is null or not public.is_center_owner(p_center_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if char_length(coalesce(v_description, '')) > 1000 then
    return jsonb_build_object('reason', 'invalid_description');
  end if;
  -- The cover is a file the center uploaded to its own folder.
  if v_cover is not null and (
       split_part(v_cover, '/', 1) <> p_center_id
       or not exists (select 1 from storage.objects o
                       where o.bucket_id = 'center-photos' and o.name = v_cover)) then
    return jsonb_build_object('reason', 'invalid_photo');
  end if;
  update public.centers c
     set description = v_description, cover_path = v_cover, updated_at = now()
   where c.id = p_center_id;
  perform public.audit(p_center_id, 'update', 'center_profile', p_center_id,
                       jsonb_build_object('cover', v_cover is not null));
  return jsonb_build_object('outcome', 'saved');
end;
$$;

revoke all on function public.center_request_teacher(text, text) from public, anon;
revoke all on function public.center_end_teacher(text, text) from public, anon;
revoke all on function public.decide_teacher_assignment(text, text, boolean) from public, anon;
revoke all on function public.center_members(text) from public, anon;
revoke all on function public.center_add_staff(text, text) from public, anon;
revoke all on function public.center_remove_staff(text, uuid) from public, anon;
revoke all on function public.center_save_profile(text, text, text) from public, anon;
grant execute on function public.center_request_teacher(text, text) to authenticated;
grant execute on function public.center_end_teacher(text, text) to authenticated;
grant execute on function public.decide_teacher_assignment(text, text, boolean) to authenticated;
grant execute on function public.center_members(text) to authenticated;
grant execute on function public.center_add_staff(text, text) to authenticated;
grant execute on function public.center_remove_staff(text, uuid) to authenticated;
grant execute on function public.center_save_profile(text, text, text) to authenticated;

commit;
