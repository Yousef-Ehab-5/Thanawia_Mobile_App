-- Thanawia: account suspension ban date (Phase 6F finding).
--
-- admin_set_suspension (migration 17) set auth.users.banned_until to
-- 'infinity'. Supabase Auth cannot read an infinite timestamp: a suspended
-- account's sign-in and token refresh were refused with an HTTP 500
-- ("Database error querying schema") instead of a clean "banned" answer.
-- The ban now lasts 100 years from the suspension (lifted by reactivation
-- as before). Privileges are kept (create or replace).

begin;

create or replace function public.admin_set_suspension(p_account uuid, p_suspend boolean, p_reason text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  v_has_role boolean;
  v_owner boolean;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if char_length(btrim(coalesce(p_reason, ''))) < 3 then
    return jsonb_build_object('reason', 'reason_required');
  end if;
  if not exists (select 1 from auth.users u where u.id = p_account) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if p_account = auth.uid() then
    return jsonb_build_object('reason', 'not_yourself');
  end if;
  v_has_role := exists (select 1 from public.role_grants r where r.account_id = p_account and r.status = 'active');
  v_owner := exists (select 1 from public.role_grants r where r.account_id = p_account and r.status = 'active'
                       and r.role = 'thanawia_admin' and r.admin_level = 'owner');
  if v_has_role and not public.is_platform_owner() then
    return jsonb_build_object('reason', 'owner_only');
  end if;
  if p_suspend then
    if public.is_suspended(p_account) then
      return jsonb_build_object('reason', 'already_suspended');
    end if;
    if v_owner and (select count(*) from public.role_grants r
                     where r.status = 'active' and r.role = 'thanawia_admin' and r.admin_level = 'owner'
                       and not public.is_suspended(r.account_id)) <= 1 then
      return jsonb_build_object('reason', 'last_owner');
    end if;
    insert into public.account_suspensions (account_id, suspended_by, reason)
    values (p_account, auth.uid(), btrim(p_reason));
    -- Sign-in and token refresh are refused; refresh tokens are revoked and
    -- sessions end (the Auth tables exist on Supabase, not in local tests).
    -- A finite date: Supabase Auth cannot read 'infinity' (its sign-in then
    -- failed with a server error instead of answering "banned").
    update auth.users u set banned_until = now() + interval '100 years' where u.id = p_account;
    begin
      execute 'update auth.refresh_tokens set revoked = true where user_id = $1 and not revoked'
        using p_account::text;
      execute 'update auth.sessions set not_after = now() where user_id = $1 and (not_after is null or not_after > now())'
        using p_account;
    exception when undefined_table or undefined_column then
      null;
    end;
  else
    if not public.is_suspended(p_account) then
      return jsonb_build_object('reason', 'not_suspended');
    end if;
    update public.account_suspensions s set lifted_at = now(), lifted_by = auth.uid(), lift_reason = btrim(p_reason)
     where s.account_id = p_account and s.lifted_at is null;
    update auth.users u set banned_until = null where u.id = p_account;
  end if;
  perform public.admin_audit(case when p_suspend then 'suspend' else 'reactivate' end, 'account',
                             p_account::text, null, p_reason, jsonb_build_object('had_role', v_has_role));
  return jsonb_build_object('outcome', case when p_suspend then 'suspended' else 'reactivated' end);
end;
$$;

commit;
