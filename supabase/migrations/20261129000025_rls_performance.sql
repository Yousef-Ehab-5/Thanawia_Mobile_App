-- Thanawia: row level security that scales (Phase 7F measurements).
--
-- MEASURED (local PostgreSQL, bounded synthetic workload of
-- supabase/local-postgres/perf_workload.py: 30 000 bookings, 15 000
-- registrations, 20 000 students):
--   a student reading their own 2 bookings          8 565 ms
--   a student reading their own registration        1 014 ms
--   a center reading its bookings (console)            302 ms
--   administrator student list, first page          41 731 ms
-- Cause: PostgreSQL combines permissive policies with OR, so the center
-- members' policy ran for EVERY row, even for a student reading their own:
-- `is_center_member(<the row's center>)` is a function call per row, and on
-- bookings it also ran a subquery through three tables under their own RLS.
-- The student list counted each student's registrations without an index on
-- registrations.student_id (only partial indexes existed).
--
-- WHAT THIS CHANGES (same access, decided once per query instead of per row)
-- * Caller-only helpers return the sets the policies need: my_center_ids(),
--   my_center_branch_ids(), my_center_period_ids(), my_teacher_ids(). Each
--   has no parameter (it answers only about the signed-in account), applies
--   exactly the rules of is_center_member / is_teacher_account (active grant,
--   account not suspended, teacher not suspended), and reads past RLS like
--   those functions do.
-- * The policies that called is_center_member or is_teacher_account per row
--   now test membership in those sets (`x in (select …)`), which PostgreSQL
--   computes once per query.
-- * Index registrations (student_id).
-- is_center_member and is_teacher_account stay for single checks (functions,
-- storage policies).
--
-- Non-destructive (alter policy, new functions and an index). Undo
-- (development only): restore the previous policy expressions, drop the
-- helpers and the index.

begin;

create function public.my_center_ids()
returns setof text
language sql
stable
security definer
set search_path = ''
as $$
  select g.center_id from public.role_grants g
   where g.account_id = auth.uid() and g.status = 'active'
     and g.role in ('center_owner', 'center_staff') and g.center_id is not null
     and not public.is_suspended(auth.uid())
$$;

create function public.my_center_branch_ids()
returns setof text
language sql
stable
security definer
set search_path = ''
as $$
  select b.id from public.branches b where b.center_id in (select public.my_center_ids())
$$;

create function public.my_center_period_ids()
returns setof text
language sql
stable
security definer
set search_path = ''
as $$
  select p.id from public.booking_periods p
    join public.offerings o on o.id = p.offering_id
   where o.branch_id in (select public.my_center_branch_ids())
$$;

create function public.my_teacher_ids()
returns setof text
language sql
stable
security definer
set search_path = ''
as $$
  select g.teacher_id from public.role_grants g
    join public.teachers t on t.id = g.teacher_id
   where g.account_id = auth.uid() and g.status = 'active' and g.role = 'teacher'
     and t.suspended_at is null
     and not public.is_suspended(auth.uid())
$$;

revoke all on function public.my_center_ids() from public, anon;
revoke all on function public.my_center_branch_ids() from public, anon;
revoke all on function public.my_center_period_ids() from public, anon;
revoke all on function public.my_teacher_ids() from public, anon;
grant execute on function public.my_center_ids() to authenticated;
grant execute on function public.my_center_branch_ids() to authenticated;
grant execute on function public.my_center_period_ids() to authenticated;
grant execute on function public.my_teacher_ids() to authenticated;

alter policy "center members read their center's bookings" on public.bookings
  using (period_id in (select public.my_center_period_ids()));
alter policy "center members read their center's registrations" on public.registrations
  using (center_id in (select public.my_center_ids()));
alter policy "center members read their retry requests" on public.retry_requests
  using (center_id in (select public.my_center_ids()));
alter policy "center members read their branches" on public.branches
  using (center_id in (select public.my_center_ids()));
alter policy "center members read their center" on public.centers
  using (id in (select public.my_center_ids()));
alter policy "members read their offerings" on public.offerings
  using (teacher_id in (select public.my_teacher_ids())
         or branch_id in (select public.my_center_branch_ids()));
alter policy "members read their assignments" on public.teacher_center_affiliations
  using (center_id in (select public.my_center_ids())
         or teacher_id in (select public.my_teacher_ids()));
alter policy "teachers read their own events" on public.teacher_events
  using (teacher_id in (select public.my_teacher_ids()));
alter policy "teachers read their own record" on public.teachers
  using (id in (select public.my_teacher_ids()));

create index registrations_student_idx on public.registrations (student_id);

commit;
