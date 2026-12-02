-- PRODUCTION ONLY. Run once, in the SQL editor of the NEW production project,
-- after migrations 1 to 36 are applied and BEFORE anything else (before the
-- first account exists).
--
-- It tells the database that it is the production project. From then on the
-- database itself refuses fictional rows (is_demo = true), accounts on
-- reserved test e-mail domains, and any attempt to mark it development again
-- (migration 36). The statement fails, by design, if the project holds any
-- fictional data: a project that ever received a demo seed cannot be promoted;
-- create a clean one instead.
--
-- Never run this on the development project (aqrbdpgqtdbzohkoyzbb): it would be
-- refused only if demo rows exist, and the development project must stay
-- development. Check the project name in the dashboard header first.

update public.platform_flags set environment = 'production';

-- Expected: environment = production, real_bookings_enabled = false.
select environment, real_bookings_enabled, changed_at from public.platform_flags;
