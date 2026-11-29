-- Thanawia: the lecture-change policy, decided once per query (Phase 7
-- verification, performance advisor 0003 "auth_rls_initplan").
--
-- The policy "booked students and center members read session changes"
-- (last set by migration 24) called auth.uid() once per row and, for center
-- members, is_center_member(offering_center(...)) once per row: the two
-- patterns migration 25 removed from the other policies. Same access rules:
-- * a student with a pending or confirmed booking in the period, whose
--   account is active (migration 24);
-- * a member of the period's center (my_center_period_ids applies exactly the
--   rules of is_center_member, migration 25).
--
-- Non-destructive (alter policy). Undo (development only): restore the
-- expression of migration 24.

begin;

alter policy "booked students and center members read session changes" on public.session_changes
  using ((exists (select 1 from public.bookings b
                   where b.period_id = session_changes.period_id
                     and b.student_id = (select auth.uid())
                     and b.status = any (array['pending', 'confirmed']))
          and (select public.is_active_account()))
         or period_id in (select public.my_center_period_ids()));

commit;
