-- Thanawia: schedules for the two maintenance jobs (migration 27).
--
-- NOT A MIGRATION. Run once, in the SQL editor of a project the owner has
-- approved it for, after migration 27 is applied there. It uses Supabase Cron
-- (the pg_cron extension, included in every plan).
--
-- History: run on the DEVELOPMENT project on 30 Nov 2026 (29 Nov 22:3x UTC)
-- with the owner's approval; operating procedure in
-- docs/operations/maintenance-jobs.md. Never run on a production project.
--
-- Recommended schedules (pg_cron uses UTC):
-- * expire_holds every 5 minutes. Seats and decisions already ignore expired
--   holds at read time, so the interval only decides how soon a student sees
--   "Expired" and gets the live signal. Each run closes at most 500 holds.
-- * prune_signals once a day at 01:30 UTC (03:30 in Cairo in winter, 04:30 in
--   summer), outside lecture hours. Each run removes at most 5 000 signals.
--
-- Failure and recovery: a failed run is recorded in public.maintenance_runs
-- with its error and changes nothing; the next run retries from the current
-- state. Two runs never overlap (the second records "skipped"). After an
-- outage the backlog is worked off by the following runs.
--
-- Monitoring: the Admin Dashboard can read admin_maintenance_status() (last
-- run, outcome, error, last success, overdue after three missed intervals,
-- backlog). pg_cron's own log is cron.job_run_details (see the end of this
-- file). Nothing alerts anyone yet: connecting an alert is part of the
-- production monitoring decision (release checklist, item 15).

-- 1. Enable the extension (or Dashboard: Integrations -> Cron -> Enable).
create extension if not exists pg_cron with schema pg_catalog;

-- 2. Schedule both jobs (re-running this replaces the schedule of the same name).
select cron.schedule('thanawia-expire-holds', '*/5 * * * *',
                     $$select public.run_maintenance('expire_holds')$$);
select cron.schedule('thanawia-prune-signals', '30 1 * * *',
                     $$select public.run_maintenance('prune_signals')$$);

-- 3. Check.
select jobid, jobname, schedule, active from cron.job where jobname like 'thanawia-%';

-- To look at recent runs (pg_cron's view):
--   select jobid, status, return_message, start_time, end_time
--     from cron.job_run_details order by start_time desc limit 20;
-- Thanawia's own record:
--   select job, started_at, outcome, rows_affected, error
--     from public.maintenance_runs order by started_at desc limit 20;

-- To pause or remove (rollback):
--   select cron.unschedule('thanawia-expire-holds');
--   select cron.unschedule('thanawia-prune-signals');
