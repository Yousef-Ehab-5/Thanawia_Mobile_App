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

## Review (2 Dec 2026, not applied): teacher check-in signals

**Question.** Should the teachers' live-update signals join the daily cleanup (`thanawia-prune-signals`)?

**Facts.**

- Every check-in writes one `teacher_events` row of kind `attendance_recorded` (migration 31). It is a pure live signal: no personal data (a lecture date and time), not shown in the notification list since migration 34, used only to refresh the teacher's attendance page.
- `student_events` signals are pruned after 14 days; `teacher_events` are **never** pruned. A center with 500 students and 12 lectures a month adds about 6 000 such rows a month (about 72 000 a year), each with a row in the `(teacher_id, at)` index.
- `teacher_events` also holds **real history**: `teacher_report` counts `enrollment_canceled` rows for up to 366 days, and the notification list shows the latest 50 events. **Pruning every old teacher event would silently change the analytics.**

**Recommendation.** Extend `prune_signals_batch` to also delete `teacher_events` rows where `kind = 'attendance_recorded'` and `at` is older than 14 days, in the same batch limit (5 000 per run, oldest first), and nothing else. Effect: no change to analytics or notifications; the live page needs only the last minutes. Cost: one more `delete` in an existing function, no new job, no new schedule, no new index (the `kind` filter is applied after the `at` ordering on a small, signal-only subset; if the table grows large an index on `(kind, at)` can be added then).

**What it needs.** A migration that replaces `prune_signals_batch` (a function change, applied like migration 27 with your approval), the run recorded in `maintenance_runs` as today, and one test in `supabase/tests/maintenance_jobs_test.sql` (old signals deleted, other kinds and recent signals kept). **Prepared, not activated:** the whole change is `supabase/proposed/20261202000036_prune_attendance_recorded_signals.sql` with its test `supabase/proposed/prune_attendance_signals_test.sql` (both pass locally; the existing maintenance test also passes with it). It is outside `supabase/migrations/` so it cannot be applied by accident. It changes a scheduled job on the development project, so it waits for your approval, and it should be decided together with the retention policy (`docs/decisions/attendance-data-retention.md`).
