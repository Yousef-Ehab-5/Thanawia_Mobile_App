-- SUPERSEDED on 28 Nov 2026: teacher accounts are now invited from the Admin
-- Dashboard and accept in the Teacher Dashboard (migrations 16 and 17). Kept
-- only as the record of how the Phase 5 development accounts were linked.
--
-- DEVELOPMENT ONLY. Links an existing account to a FICTIONAL demo teacher, so
-- the Teacher Dashboard can be tested before the Admin Dashboard exists.
-- Run in the SQL editor of the DEVELOPMENT project (never production), with
-- the two values below replaced. It refuses real (non-demo) teachers.
-- Undo: update public.role_grants set status = 'revoked', revoked_at = now()
--        where role = 'teacher' and teacher_id = '<teacher id>';
--
-- Used on 28 Nov 2026 for the disposable accounts
--   thanawia.dev.teacher1@example.com -> demo-teacher-mariam-adel
--   thanawia.dev.teacher2@example.com -> demo-teacher-heba-tarek
-- Real teachers are linked by Thanawia administrators through audited
-- functions (Admin Dashboard phase), never by sign-up or client code.

insert into public.role_grants (account_id, role, teacher_id)
select u.id, 'teacher', t.id
  from auth.users u
  join public.teachers t on t.id = 'REPLACE-WITH-DEMO-TEACHER-ID' and t.is_demo
 where u.email = 'replace-with-account@example.com'
   and not exists (select 1 from public.role_grants g
                    where g.account_id = u.id and g.role = 'teacher'
                      and g.teacher_id = t.id and g.status = 'active')
returning account_id, role, teacher_id;
