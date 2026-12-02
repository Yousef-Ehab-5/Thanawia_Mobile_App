-- Run in the SQL editor of the production project (and of any project you are
-- about to promote). Expected result for a clean production project: the first
-- query returns NO rows. Every row it returns is something that must not exist
-- in production (migration 36).
select * from public.production_data_audit();

-- Where the project stands: every count below is 0 on a brand-new production
-- project, except the reference data (see 04_reference_data_check.sql).
select 'centers' as what, count(*) from public.centers
union all select 'branches', count(*) from public.branches
union all select 'teachers', count(*) from public.teachers
union all select 'offerings (classes)', count(*) from public.offerings
union all select 'booking_periods', count(*) from public.booking_periods
union all select 'registrations', count(*) from public.registrations
union all select 'bookings', count(*) from public.bookings
union all select 'attendance_records', count(*) from public.attendance_records
union all select 'payment_records (cash receipts)', count(*) from public.payment_records
union all select 'role_grants', count(*) from public.role_grants
union all select 'account_profiles', count(*) from public.account_profiles
union all select 'student_profiles', count(*) from public.student_profiles
union all select 'auth.users', count(*) from auth.users
order by 1;
