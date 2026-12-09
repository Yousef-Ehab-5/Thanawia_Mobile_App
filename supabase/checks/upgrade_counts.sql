-- Read only. Run BEFORE and AFTER applying new migrations and compare:
-- every row must be the same. The one exception is "may change" rows, which the
-- hold-expiry job (every 5 minutes) or somebody using the apps can change.
-- Only counts and fingerprints come out, never the data.
-- tool\backup\verify_hosted_upgrade.ps1 does the comparison.
select item, value from (
  select 'teachers' as item, count(*)::text as value from public.teachers
  union all select 'centers', count(*)::text from public.centers
  union all select 'branches', count(*)::text from public.branches
  union all select 'classes (offerings)', count(*)::text from public.offerings
  union all select 'weekly times', count(*)::text from public.schedule_slots
  union all select 'teacher-center assignments', count(*)::text from public.teacher_center_affiliations
  union all select 'booking settings', count(*)::text from public.group_booking_settings
  union all select 'booking periods', count(*)::text from public.booking_periods
  union all select 'lectures', count(*)::text from public.period_sessions
  union all select 'registration policies', count(*)::text from public.registration_policies
  union all select 'registrations', count(*)::text from public.registrations
  union all select 'bookings', count(*)::text from public.bookings
  union all select 'attendance records', count(*)::text from public.attendance_records
  union all select 'attendance history', count(*)::text from public.attendance_events
  union all select 'cash receipts', count(*)::text from public.payment_records
  union all select 'student profiles', count(*)::text from public.student_profiles
  union all select 'role grants', count(*)::text from public.role_grants
  union all select 'accounts', count(*)::text from auth.users
  union all select 'stored files', count(*)::text from storage.objects
  union all select 'real booking switch', real_bookings_enabled::text from public.platform_flags
  -- Fingerprints: the same identifiers and the same terms.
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
  union all select 'ids: booking periods', md5(coalesce(string_agg(concat_ws('|', id, offering_id, kind, starts_on, ends_on,
      price_piasters, quota), ',' order by id), '')) from public.booking_periods
  union all select 'ids: lectures', md5(coalesce(string_agg(concat_ws('|', period_id, session_date, start_time, end_time), ','
      order by period_id, session_date, start_time), '')) from public.period_sessions
  union all select 'ids: registration policies', md5(coalesce(string_agg(concat_ws('|', center_id, academic_year_id, enabled,
      coalesce(fee_piasters::text, ''), cancel_notice_hours), ',' order by center_id, academic_year_id), ''))
    from public.registration_policies
  union all select 'ids: registrations', md5(coalesce(string_agg(concat_ws('|', id, student_id, center_id, academic_year_id), ','
      order by id), '')) from public.registrations
  union all select 'ids: bookings', md5(coalesce(string_agg(concat_ws('|', id, student_id, period_id, requested_at), ','
      order by id), '')) from public.bookings
  union all select 'ids: attendance', md5(coalesce(string_agg(concat_ws('|', id, booking_id, session_date, start_time, status), ','
      order by id), '')) from public.attendance_records
  union all select 'ids: teacher links', md5(coalesce(string_agg(concat_ws('|', id, teacher_id, kind, label, url, status), ','
      order by id), '')) from public.teacher_links
  union all select 'ids: cash receipts', md5(coalesce(string_agg(concat_ws('|', id, booking_id, amount_piasters, status), ','
      order by id), '')) from public.payment_records
  union all select 'ids: role grants', md5(coalesce(string_agg(concat_ws('|', id, account_id, role, coalesce(center_id, ''),
      coalesce(teacher_id, ''), status), ',' order by id), '')) from public.role_grants
  union all select 'ids: accounts', md5(coalesce(string_agg(concat_ws('|', id, email, email_confirmed_at, banned_until,
      raw_app_meta_data), ',' order by id), '')) from auth.users
  union all select 'ids: stored files', md5(coalesce(string_agg(concat_ws('|', id, bucket_id, name, metadata ->> 'size'), ','
      order by id), '')) from storage.objects
  union all select 'ids: storage buckets', md5(coalesce(string_agg(concat_ws('|', id, public, file_size_limit,
      allowed_mime_types), ',' order by id), '')) from storage.buckets
  union all select 'ids: storage rules', md5(coalesce(string_agg(concat_ws('|', tablename, policyname, cmd, qual, with_check),
      ',' order by tablename, policyname), '')) from pg_policies where schemaname = 'storage'
  union all select 'may change: booking states', md5(coalesce(string_agg(concat_ws('|', id, status, payment_status), ','
      order by id), '')) from public.bookings
  union all select 'may change: registration states', md5(coalesce(string_agg(concat_ws('|', id, status, fee_status), ','
      order by id), '')) from public.registrations
) t order by item;
