-- Undoes supabase/migrations/20261125000005_education_catalog.sql.
-- DESTRUCTIVE: it drops the catalog tables and everything in them (teachers,
-- centers, offerings, role grants), and removes the two photo buckets' policies.
-- Use it only on a development project, and only if you are sure. It does NOT
-- delete uploaded photo files (delete the buckets in the dashboard if you want
-- them gone). Lives outside migrations/ so a migration tool never runs it.

begin;

drop policy if exists "center members upload their center photos" on storage.objects;
drop policy if exists "center members replace their center photos" on storage.objects;
drop policy if exists "center members delete their center photos" on storage.objects;
drop policy if exists "teachers upload their photo" on storage.objects;
drop policy if exists "teachers replace their photo" on storage.objects;
drop policy if exists "teachers delete their photo" on storage.objects;

drop table if exists public.role_grants;
drop table if exists public.contact_channels;
drop table if exists public.schedule_slots;
drop table if exists public.offering_grades;
drop table if exists public.offerings;
drop table if exists public.teacher_center_affiliations;
drop table if exists public.teachers;
drop table if exists public.branches;
drop table if exists public.centers;
drop table if exists public.track_subjects;
drop table if exists public.subjects;

drop function if exists public.is_teacher_account(text);
drop function if exists public.is_center_member(text);
drop function if exists public.is_admin();
drop function if exists public.validate_offering();
drop function if exists public.validate_schedule_slot();
drop function if exists public.validate_contact_channel();
drop function if exists public.touch_updated_at();

commit;
