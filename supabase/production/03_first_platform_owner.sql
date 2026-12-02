-- PRODUCTION: the first platform owner. A reviewed, one-time operation. Nothing
-- in this file contains a password, a token or an e-mail address; there is no
-- default administrator and no way around two-step verification.
--
-- Before this file (done by the owner, in order):
--   1. The production project has Auth e-mail confirmation ON and SMTP working
--      (docs/production/authentication-guide.md). Without confirmed e-mail an
--      owner cannot be created: this script requires email_confirmed_at.
--   2. The person creates their OWN account with their own real address and a
--      password only they know: Supabase dashboard > Authentication > Users >
--      Add user (tick "Auto confirm user" only for this one account, because
--      they have just proven control of the mailbox by being the person
--      logged in to the dashboard), or sign up through any Thanawia app and
--      confirm the e-mail. Use the person's own mailbox, never a shared one.
--   3. Replace the placeholder below with that address (inside the quotes).
--
-- After this file: the owner signs in to the Admin Dashboard; it asks them to
-- enroll two-step verification (authenticator app) before showing anything.
-- Enroll a SECOND factor (another device) at once and create a SECOND platform
-- owner the same way, so no single lost device locks the platform
-- (docs/release/production-readiness.md item 3 and 4).
--
-- It does nothing when any administrator grant (active or revoked) already
-- exists: later administrators are invited from the Admin Dashboard
-- (admin_invite, owner only) and start as staff.

insert into public.role_grants (account_id, role, admin_level)
select u.id, 'thanawia_admin', 'owner'
  from auth.users u
 where lower(u.email) = lower('REPLACE-WITH-THE-OWNERS-OWN-ADDRESS')
   and u.email_confirmed_at is not null
   and not public.is_reserved_test_email(u.email)
   and not exists (select 1 from public.role_grants g where g.role = 'thanawia_admin')
returning account_id, role, admin_level;

insert into public.audit_log (actor, action, entity, entity_id, reason, details)
select null, 'bootstrap', 'role_grant', g.id::text, 'First production platform owner',
       jsonb_build_object('admin_level', 'owner', 'by_admin', false)
  from public.role_grants g
 where g.role = 'thanawia_admin'
   and (select count(*) from public.role_grants x where x.role = 'thanawia_admin') = 1
   and not exists (select 1 from public.audit_log a where a.action = 'bootstrap' and a.entity = 'role_grant');

-- Expected: one row in each result above. Zero rows means the address was not
-- found, not confirmed, or an administrator already exists.
