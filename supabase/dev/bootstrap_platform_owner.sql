-- DEVELOPMENT ONLY. Makes the FIRST Thanawia platform owner, once, so the
-- Admin Dashboard can be used. Every later administrator is invited from the
-- Admin Dashboard (admin_invite, owner only) and starts as staff.
--
-- Run in the SQL editor of the DEVELOPMENT project (never production), with
-- the address below replaced by a disposable development account that has
-- signed up normally. It does nothing when any administrator grant (active or
-- revoked) already exists, and it never touches an existing account's other
-- roles. Never use a personal or student account.
--
-- Used on 28 Nov 2026 for the disposable account thanawia.dev.admin1@example.com.
--
-- Undo (only while another platform owner exists, or to remove all access):
--   update public.role_grants set status = 'revoked', revoked_at = now()
--    where role = 'thanawia_admin' and account_id =
--          (select id from auth.users where email = 'replace-with-account@example.com');
--
-- Production: the first owner is created by a reviewed, one-time operation
-- after the owner's identity is checked, with MFA enrolled before first use
-- (docs/manual-verification-checklist.md, section E).

insert into public.role_grants (account_id, role, admin_level)
select u.id, 'thanawia_admin', 'owner'
  from auth.users u
 where u.email = 'replace-with-account@example.com'
   and u.email_confirmed_at is not null
   and not exists (select 1 from public.role_grants g where g.role = 'thanawia_admin')
returning account_id, role, admin_level;

insert into public.audit_log (actor, action, entity, entity_id, reason, details)
select null, 'bootstrap', 'role_grant', g.id::text, 'First development platform owner',
       jsonb_build_object('admin_level', 'owner', 'by_admin', false)
  from public.role_grants g
 where g.role = 'thanawia_admin'
   and (select count(*) from public.role_grants x where x.role = 'thanawia_admin') = 1
   and not exists (select 1 from public.audit_log a where a.action = 'bootstrap' and a.entity = 'role_grant');
