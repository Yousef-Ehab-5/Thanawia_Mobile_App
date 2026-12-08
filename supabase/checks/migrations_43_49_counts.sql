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
  -- Fingerprints (not the data): the same identifiers and the same terms.
  union all select 'ids: teachers', md5(coalesce(string_agg(id || '|' || name || '|' || status, ',' order by id), ''))
    from public.teachers
  union all select 'ids: centers', md5(coalesce(string_agg(id || '|' || name || '|' || status, ',' order by id), ''))
    from public.centers
  union all select 'ids: branches', md5(coalesce(string_agg(id || '|' || center_id || '|' || status || '|' || coalesce(address, ''), ',' order by id), ''))
    from public.branches
  union all select 'ids: classes and prices', md5(coalesce(string_agg(id || '|' || teacher_id || '|' || coalesce(branch_id, '') || '|' || status
      || '|' || coalesce(price_piasters::text, '') || '|' || coalesce(price_unit, ''), ',' order by id), ''))
    from public.offerings
  union all select 'ids: weekly times', md5(coalesce(string_agg(offering_id || '|' || day || '|' || start_time || '|' || end_time, ','
      order by offering_id, day, start_time), '')) from public.schedule_slots
  union all select 'ids: accounts', md5(coalesce(string_agg(id::text, ',' order by id), '')) from auth.users
) t order by item;
