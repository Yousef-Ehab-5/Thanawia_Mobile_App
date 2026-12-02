-- Run on the production project after the migrations. The reference data is the
-- only data the migrations create: it describes the education system, not any
-- person, center or teacher. Expected counts after migrations 1 to 36 (more
-- areas, grades, subjects and years can be added by an administrator in the
-- Admin Dashboard, Catalog section; never by SQL):
--   areas 3 (Shoubra, Ain Shams, Shoubra El Kheima: the pilot areas),
--   education_systems 2, grades 3, academic_tracks 8, track_options 13,
--   subjects 6, track_subjects 22, academic_years 2 (2026-2027, 2027-2028).
select 'areas' as what, count(*) from public.areas
union all select 'education_systems', count(*) from public.education_systems
union all select 'grades', count(*) from public.grades
union all select 'academic_tracks', count(*) from public.academic_tracks
union all select 'track_options', count(*) from public.track_options
union all select 'subjects', count(*) from public.subjects
union all select 'track_subjects', count(*) from public.track_subjects
union all select 'academic_years', count(*) from public.academic_years
order by 1;

-- The booking safety gate on a new project: closed, and the function that
-- would open it does not exist (the owner decides, in a separate approved
-- step, docs/production/first-center-pilot-plan.md).
select real_bookings_enabled from public.platform_flags;
