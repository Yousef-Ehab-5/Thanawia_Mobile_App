-- Read only. Run AFTER applying migrations 43 to 49. Every row must say true.
select check_name, ok from (
  select 1 as n, 'internal columns hidden from visitors and students' as check_name,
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
                          ('group_booking_settings', 'agreement_reference')) c(t, col),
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
                               'center_registration_authorizations', 'review_authorship']) t(name),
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
) t order by n;
