-- PROPOSED, NOT APPLIED, NOT IN supabase/migrations/. Waits for the owner's
-- approval (docs/operations/maintenance-jobs.md, "Proposal").
--
-- The daily maintenance job thanawia-prune-signals already deletes live-update
-- signals (student_events older than 14 days). This extends the same function
-- to the teachers' check-in signals and NOTHING else:
--
--   * only teacher_events of kind 'attendance_recorded' (one row per check-in,
--     written by migration 31, a pure live signal: no personal data, not in the
--     notification list since migration 34);
--   * only rows older than 14 days;
--   * inside the same batch limit (at most p_limit rows per table per run,
--     oldest first), so a run stays short.
--
-- Every other teacher_events kind is kept: teacher_report counts
-- 'enrollment_canceled' for up to 366 days and the notification list shows the
-- latest 50 events. No job, schedule, index or table changes; the function
-- keeps its name, signature and return type (the number of rows deleted), so
-- run_maintenance and maintenance_runs need no change.
--
-- To apply (after approval): this file is the whole change; add it to
-- supabase/migrations/ with the next number, apply it, and run
-- supabase/proposed/prune_attendance_signals_test.sql (rolled back) first on a
-- local database and then on the development project.

begin;

create or replace function public.prune_signals_batch(p_limit integer default 5000)
returns integer
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  n integer;
  m integer;
  v_limit integer := greatest(1, least(coalesce(p_limit, 5000), 50000));
begin
  delete from public.student_events e
   where e.id in (select s.id from public.student_events s
                   where s.at < now() - interval '14 days'
                   order by s.id
                   limit v_limit);
  get diagnostics n = row_count;
  delete from public.teacher_events e
   where e.id in (select t.id from public.teacher_events t
                   where t.kind = 'attendance_recorded' and t.at < now() - interval '14 days'
                   order by t.id
                   limit v_limit);
  get diagnostics m = row_count;
  return n + m;
end;
$$;

commit;
