-- Read only. Run AFTER applying the latest migrations (to 55), before booking
-- settings are changed. Every row must say true.
-- (Row 1 is empty on a local database, which has no migration history table.)
select check_name, ok from (
  select 0 as n, 'migration history holds 1 to 55' as check_name,
         case when to_regclass('supabase_migrations.schema_migrations') is null then null else
           (xpath('/row/ok/text()', query_to_xml(
             'select count(*) = 55 and max(version) = ''20261209000055'' as ok from supabase_migrations.schema_migrations',
             false, true, '')))[1]::text::boolean
         end as ok
  union all
  select 1, 'internal columns hidden from visitors and students' as check_name,
         not exists (
           select 1
             from (values ('teachers', 'account_id'), ('teachers', 'verification_note'),
                          ('teachers', 'verified_by'), ('teachers', 'suspension_reason'),
                          ('teachers', 'status_before_suspension'), ('teachers', 'archived_by'),
                          ('centers', 'verification_note'), ('centers', 'verified_by'),
                          ('centers', 'suspension_reason'), ('centers', 'status_before_suspension'),
                          ('offerings', 'classified_by'),
                          ('teacher_center_affiliations', 'requested_by'),
                          ('teacher_center_affiliations', 'decided_by'),
                          ('group_booking_settings', 'agreement_reference'),
                          -- Migration 51: moderation states and dates.
                          ('teachers', 'verified_at'), ('teachers', 'suspended_at'),
                          ('teachers', 'archived_at'), ('centers', 'verification_status'),
                          ('centers', 'verified_at'), ('centers', 'suspended_at'),
                          ('offerings', 'classified_at'),
                          ('teacher_center_affiliations', 'created_at'),
                          ('teacher_center_affiliations', 'decided_at')) c(t, col),
                  (values ('anon'), ('authenticated')) r(role)
            where has_column_privilege(r.role, 'public.' || c.t, c.col, 'select')) as ok
  union all
  select 2, 'public catalog still readable',
         has_column_privilege('anon', 'public.teachers', 'name', 'select')
         and has_column_privilege('anon', 'public.centers', 'name', 'select')
         and has_column_privilege('anon', 'public.offerings', 'price_piasters', 'select')
         and has_column_privilege('anon', 'public.group_booking_settings', 'bookings_enabled', 'select')
  union all
  select 3, 'new private tables closed to visitors and students',
         not exists (
           select 1
             from unnest(array['class_private', 'class_proposals', 'teacher_agreements',
                               'class_booking_authorizations', 'class_booking_events',
                               'center_registration_authorizations', 'review_authorship',
                               'platform_booking_events', 'class_capacity']) t(name),
                  (values ('anon'), ('authenticated')) r(role)
            where has_table_privilege(r.role, 'public.' || t.name, 'select, insert, update, delete'))
  union all
  select 4, 'row level security on every public table',
         not exists (select 1 from pg_class c
                      where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p')
                        and not c.relrowsecurity)
  union all
  select 5, 'seat availability not callable directly',
         not has_function_privilege('anon', 'public.period_availability(text, timestamptz)', 'execute')
         and not has_function_privilege('authenticated', 'public.period_availability(text, timestamptz)', 'execute')
  union all
  select 6, 'real booking switch still off',
         (select not real_bookings_enabled from public.platform_flags)
  union all
  select 7, 'no class or center opened',
         not exists (select 1 from public.class_booking_authorizations)
         and not exists (select 1 from public.center_registration_authorizations)
  union all
  select 8, 'no real center takes registrations',
         not exists (select 1 from public.centers c
                      where not c.is_demo and public.registration_open_for(c.id))
  union all
  select 9, 'no real period can be booked',
         not exists (select 1 from public.booking_periods p,
                            lateral public.period_availability(p.id) a
                      where not p.is_demo and a.code = 'available')
  union all
  select 10, 'inner and helper functions closed to clients',
         not exists (
           select 1 from pg_proc p, (values ('anon'), ('authenticated')) r(role)
            where p.pronamespace = 'public'::regnamespace
              and (p.proname like '%\_unguarded' or p.proname in ('lock_class_for_edit', 'class_has_commitments',
                   'center_listing_frozen', 'class_ever_booked', 'teacher_save_class_unchecked',
                   'remember_promised_start', 'hold_waiting_requests', 'hold_requests_during_class_review',
                   'hold_requests_during_suspension', 'period_own_problems', 'class_booking_json',
                   'class_booking_json_basic', 'write_teacher_link', 'link_platform_fits',
                   'normalize_teacher_link', 'normalize_teacher_link_basic',
                   -- Migration 55: the shared lecture count and the package engine.
                   'lecture_capacity', 'lecture_seats_taken', 'class_lecture_load', 'period_seats_free',
                   'package_facts', 'package_lectures', 'package_check', 'save_package_core',
                   'set_calculated_price', 'agree_booking_terms', 'keep_agreed_terms',
                   'sync_class_capacity', 'follow_class_capacity'))
              and has_function_privilege(r.role, p.oid, 'execute'))
  union all
  select 11, 'center, teacher and administrator functions closed to visitors',
         not exists (
           select 1 from pg_proc p
            where p.pronamespace = 'public'::regnamespace and p.prosecdef
              and (p.proname like 'center\_%' or p.proname like 'teacher\_%' or p.proname like 'admin\_%'
                   or p.proname like 'my\_booked\_%'
                   or p.proname in ('my_class_access', 'my_requests_under_review'))
              and has_function_privilege('anon', p.oid, 'execute'))
  union all
  select 12, 'booking protection in place',
         (select count(*) = 14 from pg_proc p
           where p.pronamespace = 'public'::regnamespace and p.proname like '%\_unguarded')
         and (select count(*) = 4 from pg_trigger
               where tgname in ('bookings_remember_promised_start', 'class_details_hold_requests',
                                'teachers_hold_requests', 'centers_hold_requests'))
         and (select count(*) = 4 from pg_policies
               where schemaname = 'public' and policyname like 'students read the % they booked')
  union all
  select 13, 'class booking and annual registration need separate authorizations',
         pg_get_functiondef('public.registration_open_for(text)'::regprocedure) like '%center_registration_authorizations%'
         and pg_get_functiondef('public.registration_open_for(text)'::regprocedure) not like '%class_booking_authorizations%'
         and exists (select 1 from pg_proc p where p.pronamespace = 'public'::regnamespace
                      and p.prosrc like '%class_booking_authorizations%')
  union all
  select 14, 'every booking period has a lecture',
         not exists (select 1 from public.booking_periods p
                      where not exists (select 1 from public.period_sessions s where s.period_id = p.id))
  union all
  select 15, 'booking settings and link platforms in place',
         to_regprocedure('public.admin_set_real_bookings(boolean, text, text)') is not null
         and to_regprocedure('public.admin_booking_settings()') is not null
         and to_regprocedure('public.teacher_save_link(text, text, text, text, text)') is not null
         and has_column_privilege('anon', 'public.teacher_links', 'platform', 'select')
  union all
  select 16, 'booking packages in place, signed-in only',
         to_regprocedure('public.request_booking(text, text, integer, integer)') is not null
         and to_regprocedure('public.request_booking(text, text)') is null
         and to_regprocedure('public.booking_quote(text)') is not null
         and to_regprocedure('public.package_preview(text, text, date, date, date, date, text, integer, integer, text)') is not null
         and to_regprocedure('public.class_packages(text)') is not null
         and not exists (
           select 1 from pg_proc p
            where p.pronamespace = 'public'::regnamespace
              and p.proname in ('request_booking', 'booking_quote', 'package_preview', 'center_save_package',
                                'teacher_save_package', 'class_packages')
              and (has_function_privilege('anon', p.oid, 'execute')
                   or not has_function_privilege('authenticated', p.oid, 'execute')))
  union all
  select 17, 'every booking keeps its agreed terms and every class has a capacity',
         not exists (select 1 from public.bookings b
                      where b.agreed_price_piasters is null or b.agreed_session_count is null
                         or b.agreed_kind is null or b.agreed_pricing_model is null)
         and not exists (select 1 from public.booking_periods p
                          where not exists (select 1 from public.class_capacity c where c.offering_id = p.offering_id))
         and (select c.relrowsecurity from pg_class c where c.oid = 'public.class_capacity'::regclass)
) t order by n;
