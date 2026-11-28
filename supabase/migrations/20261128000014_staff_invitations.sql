-- Thanawia: center staff join by invitation and acceptance (security review
-- findings 19 and 20).
--
-- WHY
-- Migration 10 let a center owner add staff by typing an email: the answer told
-- the owner whether that email had a Thanawia account (finding 19), and any
-- existing account, a student's included, became staff without being asked
-- (finding 20).
--
-- WHAT THIS DOES
-- * center_invite_staff(center, email): OWNER only. Creates an invitation for the
--   center STAFF role (never owner or administrator) and returns a one-time
--   invitation code. The answer is the same whether or not the email belongs to
--   an account: no account is looked up. Only a hash of the code is stored.
--   A new invitation for the same email at the same center replaces the
--   pending one. At most 20 pending invitations per center.
-- * accept_staff_invitation(code): the RECIPIENT, signed in, accepts. The code
--   must match a pending, unexpired invitation addressed to the caller's own,
--   confirmed email address; any other case answers the same "invalid_code",
--   so the code cannot be used to learn anything. Accepting creates the staff
--   grant for that one center.
-- * center_revoke_invitation(center, invitation): OWNER only; pending only.
-- * center_invitations(center): the center's invitations for its owners (the
--   email, status, dates; never the code). Expiry (7 days) is read at query
--   time against app_now(), like booking holds.
-- * center_add_staff (migration 10) no longer adds anyone: it answers
--   "invitation_required" and clients may no longer call it.
-- Every change is audited. Clients write no table directly.
--
-- EMAIL DELIVERY
-- Development: no email is sent. The owner copies the code from the dashboard
-- and passes it on. Production needs the code delivered to the invited address
-- by email (an Edge Function using the transactional email provider chosen for
-- Auth, decision A8, or Supabase Auth's own mailer); until then an owner must
-- share the code out of band. The acceptance rules above do not change.

begin;

create table public.staff_invitations (
  id uuid primary key default gen_random_uuid(),
  center_id text not null references public.centers (id) on delete cascade,
  email text not null check (email = lower(btrim(email)) and email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$'
                             and length(email) <= 254),
  role text not null default 'center_staff' check (role = 'center_staff'),
  code_hash text not null unique,
  status text not null default 'pending' check (status in ('pending', 'accepted', 'revoked')),
  -- Deleting the inviting or the accepting account deletes its invitations
  -- (the audit log keeps the event, without the account).
  invited_by uuid references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null,
  accepted_by uuid references auth.users (id) on delete cascade,
  accepted_at timestamptz,
  revoked_at timestamptz,
  check (expires_at > created_at)
);
create index staff_invitations_center on public.staff_invitations (center_id, status);
-- One pending invitation per email and center (a new one replaces it).
create unique index staff_invitations_one_pending on public.staff_invitations (center_id, email)
  where status = 'pending';

alter table public.staff_invitations enable row level security;
-- No policy and no table privilege: only the functions below read or write it.
revoke all on table public.staff_invitations from public, anon, authenticated;

create function public.invitation_code_hash(p_code text)
returns text
language sql
immutable
set search_path = ''
as $$
  select encode(sha256(convert_to(upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g')), 'UTF8')), 'hex')
$$;
revoke all on function public.invitation_code_hash(text) from public, anon, authenticated;

create function public.center_invite_staff(p_center_id text, p_email text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_email text := lower(btrim(coalesce(p_email, '')));
  v_now timestamptz := public.app_now();
  v_raw text;
  v_code text;
  v_id uuid;
  v_expires timestamptz := public.app_now() + interval '7 days';
begin
  if auth.uid() is null or not public.is_center_owner(p_center_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' or length(v_email) > 254 then
    return jsonb_build_object('reason', 'invalid_email');
  end if;
  -- A pending invitation for this email is replaced (revoked) by the new one.
  update public.staff_invitations i set status = 'revoked', revoked_at = v_now
   where i.center_id = p_center_id and i.email = v_email and i.status = 'pending';
  if (select count(*) from public.staff_invitations i
       where i.center_id = p_center_id and i.status = 'pending' and i.expires_at > v_now) >= 20 then
    return jsonb_build_object('reason', 'too_many_invitations');
  end if;
  -- 20 hexadecimal characters from a random UUID: 80 random bits, shown once.
  v_raw := upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 20));
  v_code := substr(v_raw, 1, 5) || '-' || substr(v_raw, 6, 5) || '-'
         || substr(v_raw, 11, 5) || '-' || substr(v_raw, 16, 5);
  insert into public.staff_invitations (center_id, email, code_hash, invited_by, created_at, expires_at)
  values (p_center_id, v_email, public.invitation_code_hash(v_code), auth.uid(), v_now, v_expires)
  returning id into v_id;
  -- The audit keeps who invited whom, never the code.
  perform public.audit(p_center_id, 'invite', 'staff_invitation', v_id::text,
                       jsonb_build_object('email', v_email, 'role', 'center_staff'));
  return jsonb_build_object('outcome', 'invited', 'invitation_id', v_id, 'code', v_code,
                            'expires_at', v_expires);
end;
$$;

create function public.center_revoke_invitation(p_center_id text, p_invitation_id uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_status text;
begin
  if auth.uid() is null or not public.is_center_owner(p_center_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  select i.status into v_status from public.staff_invitations i
   where i.id = p_invitation_id and i.center_id = p_center_id
   for update;
  if v_status is null then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if v_status <> 'pending' then
    return jsonb_build_object('reason', 'not_pending');
  end if;
  update public.staff_invitations i set status = 'revoked', revoked_at = public.app_now()
   where i.id = p_invitation_id;
  perform public.audit(p_center_id, 'revoke', 'staff_invitation', p_invitation_id::text, '{}'::jsonb);
  return jsonb_build_object('outcome', 'revoked');
end;
$$;

-- The center's invitations, for its owners only (anyone else gets no rows).
-- An unaccepted invitation past its end reads as "expired".
create function public.center_invitations(p_center_id text)
returns table (invitation_id uuid, email text, status text, created_at timestamptz,
               expires_at timestamptz, decided_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select i.id, i.email,
         case when i.status = 'pending' and i.expires_at <= public.app_now() then 'expired' else i.status end,
         i.created_at, i.expires_at, coalesce(i.accepted_at, i.revoked_at)
    from public.staff_invitations i
   where public.is_center_owner(p_center_id) and i.center_id = p_center_id
   order by i.created_at desc
   limit 100
$$;

create function public.accept_staff_invitation(p_code text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_me uuid := auth.uid();
  v_email text;
  v_inv public.staff_invitations%rowtype;
  v_center_name text;
  v_grant uuid;
begin
  if v_me is null then
    return jsonb_build_object('reason', 'not_signed_in');
  end if;
  select lower(u.email) into v_email from auth.users u
   where u.id = v_me and u.email_confirmed_at is not null;
  select * into v_inv from public.staff_invitations i
   where i.code_hash = public.invitation_code_hash(p_code)
   for update;
  -- Unknown, revoked, accepted, expired or addressed to another email: one
  -- answer, so the code reveals nothing.
  if v_inv.id is null or v_email is null or v_inv.email <> v_email
     or v_inv.status <> 'pending' or v_inv.expires_at <= public.app_now() then
    return jsonb_build_object('reason', 'invalid_code');
  end if;
  update public.staff_invitations i
     set status = 'accepted', accepted_by = v_me, accepted_at = public.app_now()
   where i.id = v_inv.id;
  select c.name into v_center_name from public.centers c where c.id = v_inv.center_id;
  if exists (select 1 from public.role_grants g
              where g.account_id = v_me and g.center_id = v_inv.center_id and g.status = 'active'
                and g.role in ('center_owner', 'center_staff')) then
    -- Already a member (perhaps the owner): nothing changes, never a downgrade.
    return jsonb_build_object('outcome', 'already_member', 'center_id', v_inv.center_id,
                              'center_name', v_center_name);
  end if;
  insert into public.role_grants (account_id, role, center_id, granted_by)
  values (v_me, 'center_staff', v_inv.center_id, v_inv.invited_by)
  returning id into v_grant;
  perform public.audit(v_inv.center_id, 'accept', 'staff_invitation', v_inv.id::text,
                       jsonb_build_object('grant_id', v_grant));
  return jsonb_build_object('outcome', 'joined', 'center_id', v_inv.center_id,
                            'center_name', v_center_name);
end;
$$;

-- Direct staff assignment is withdrawn (findings 19 and 20).
create or replace function public.center_add_staff(p_center_id text, p_email text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('reason', 'invitation_required')
$$;
revoke all on function public.center_add_staff(text, text) from public, anon, authenticated;

revoke all on function public.center_invite_staff(text, text) from public, anon;
revoke all on function public.center_revoke_invitation(text, uuid) from public, anon;
revoke all on function public.center_invitations(text) from public, anon;
revoke all on function public.accept_staff_invitation(text) from public, anon;
grant execute on function public.center_invite_staff(text, text) to authenticated;
grant execute on function public.center_revoke_invitation(text, uuid) to authenticated;
grant execute on function public.center_invitations(text) to authenticated;
grant execute on function public.accept_staff_invitation(text) to authenticated;

commit;
