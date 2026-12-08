-- Migration 51: moderation dates and states are no longer public.
--
-- Approved by the owner (9 Dec 2026), subject to the SQL and security review.
-- Needs migrations 1 to 50.
--
-- Migration 43 hid the notes, reasons and account identifiers. These columns are
-- also about moderation or about when something was decided, and no application
-- reads them as a visitor. Row level security is unchanged: a suspended or
-- archived record stays hidden by its policies.
--
-- teachers.verification_status stays readable: the student application shows
-- the "Verified" badge from it.
begin;

revoke select (verified_at, suspended_at, archived_at) on public.teachers from anon, authenticated;
revoke select (verification_status, verified_at, suspended_at) on public.centers from anon, authenticated;
revoke select (classified_at) on public.offerings from anon, authenticated;
revoke select (created_at, decided_at) on public.teacher_center_affiliations from anon, authenticated;

commit;
