# Maintenance jobs: operating procedure

Two jobs keep stored data tidy. They run inside the database with Supabase
Cron (pg_cron) and call `public.run_maintenance(job)` (migration 27). Active
on the **development** project since 30 Nov 2026 (owner's approval). Not on
any production project (none exists).

| Cron job name | Calls | Schedule (UTC) | Changes | Never changes |
|---|---|---|---|---|
| `thanawia-expire-holds` | `run_maintenance('expire_holds')` | `*/5 * * * *` (every 5 minutes) | Pending booking requests whose hold has ended: status `canceled`, `expired_hold`, ended by the system (at most 500 per run). The history and the student's signal follow through the existing triggers. | Any other booking, registrations, accounts, the audit log. Nothing is deleted. |
| `thanawia-prune-signals` | `run_maintenance('prune_signals')` | `30 1 * * *` (01:30 every day; 03:30 Cairo in winter) | Deletes live-update signals (`student_events`) older than 14 days (at most 5 000 per run). | Bookings, registrations, accounts, the audit log, the lifecycle history, run records. |

Seats and decisions never depend on these jobs: expired holds are excluded at
read time (hard rule 10). If both jobs stopped, students would see "Expired"
a little later and old signals would accumulate; nothing would be wrong.

## Monitoring

In the SQL editor (or any administrator tool reading the function):

```sql
-- Thanawia's own view (administrators at aal2 through the API; the SQL editor as postgres):
select * from public.maintenance_runs order by started_at desc limit 20;

-- Per job: last run, outcome, error, last success, overdue, backlog.
-- From the Admin Dashboard's session (or any administrator session at aal2):
--   select public.admin_maintenance_status();

-- pg_cron's own log:
select j.jobname, d.status, d.return_message, d.start_time, d.end_time
  from cron.job_run_details d join cron.job j on j.jobid = d.jobid
 where j.jobname like 'thanawia-%' order by d.start_time desc limit 20;
```

What to look for:

* `overdue: true` in `admin_maintenance_status()` (no success for three
  intervals: 15 minutes for holds, 3 days for signals).
* `outcome = 'failed'` rows in `maintenance_runs` (the `error` column has the
  database message).
* `status = 'failed'` in `cron.job_run_details` (the job could not even start).
* `backlog` growing run after run.

Nothing alerts anyone automatically yet; that is part of the production
monitoring decision (release checklist, item 15).

## Pause and resume

```sql
-- Pause one job (keeps its definition):
select cron.alter_job(job_id := (select jobid from cron.job where jobname = 'thanawia-expire-holds'),
                      active := false);
-- Resume it:
select cron.alter_job(job_id := (select jobid from cron.job where jobname = 'thanawia-expire-holds'),
                      active := true);
-- Same for 'thanawia-prune-signals'.

-- Check:
select jobname, schedule, active from cron.job where jobname like 'thanawia-%';
```

To remove a job completely: `select cron.unschedule('thanawia-expire-holds');`
(re-create it with `supabase/schedules/maintenance_cron.sql`).

## Running a job by hand

In the SQL editor (runs as `postgres`): `select public.run_maintenance('expire_holds');`
It answers `done` with the number of rows, `skipped` if a run is already in
progress, or `failed` with the error code. Signed-in accounts and visitors
cannot call it (only the service role and the database owner can).

## Failures and recovery

* A failed run changes nothing (its work is rolled back) and is recorded with
  its error. The next scheduled run tries again from the current state; no
  manual repair is needed.
* Two runs of the same job never overlap: the second records `skipped`.
* After an outage the backlog is worked off by the following runs (500 holds
  every 5 minutes; 5 000 signals a day). To catch up faster, run the job by
  hand a few times.
* If a job keeps failing: pause it, read the `error`, fix the cause with a
  reviewed migration, resume it.

## Verification record (development project, 30 Nov 2026)

See `docs/manual-verification-checklist.md`, section O.
