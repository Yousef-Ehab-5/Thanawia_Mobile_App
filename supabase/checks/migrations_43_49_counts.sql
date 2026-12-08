-- Read only. Run BEFORE and AFTER applying migrations 43 to 49 and compare:
-- every row must be the same (nobody using the apps in between).
select item, value from (
  select 'teachers' as item, count(*)::text as value from public.teachers
  union all select 'centers', count(*)::text from public.centers
  union all select 'branches', count(*)::text from public.branches
  union all select 'classes (offerings)', count(*)::text from public.offerings
  union all select 'weekly times', count(*)::text from public.schedule_slots
  union all select 'teacher-center assignments', count(*)::text from public.teacher_center_affiliations
  union all select 'booking settings', count(*)::text from public.group_booking_settings
  union all select 'booking periods', count(*)::text from public.booking_periods
  union all select 'registration policies', count(*)::text from public.registration_policies
  union all select 'registrations', count(*)::text from public.registrations
  union all select 'bookings', count(*)::text from public.bookings
  union all select 'student profiles', count(*)::text from public.student_profiles
  union all select 'role grants', count(*)::text from public.role_grants
  union all select 'accounts', count(*)::text from auth.users
  union all select 'real booking switch', real_bookings_enabled::text from public.platform_flags
) t order by item;
