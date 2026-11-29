-- Thanawia: the two maintenance jobs, ready to be scheduled (Phase 7
-- verification). THIS MIGRATION SCHEDULES NOTHING. The schedule is a separate,
-- reviewed script (supabase/schedules/maintenance_cron.sql) that the owner runs
-- when they approve it.
--
-- JOBS
-- * expire_holds: closes pending booking requests whose hold has ended
--   (status canceled, expired_hold, ended by the system). Read-time rules
--   already exclude expired holds from seats and decisions (hard rule 10), so
--   this job only brings the stored status, the history (migration 22) and the
--   student's live signal (migration 23) up to date. Batches of at most 500
--   rows, oldest first, skipping rows another transaction has locked (a center
--   confirming at that moment): it never waits on, or races with, a decision.
-- * prune_signals: deletes live-update signals (student_events) older than
--   14 days, in batches of at most 5 000 rows. Signals are hints to read again;
--   nothing reads old ones.
--
-- RUNNING THEM: public.run_maintenance(job) (service role only).
-- * One run of a job at a time: a second run while one is in progress records
--   "skipped" and returns.
-- * Each run is recorded in maintenance_runs (job, start, end, rows, outcome,
--   error message). A failure is recorded and rolls back that run's own
--   changes (savepoint), so a run never applies half of a batch; the next run
--   starts again from the database state, which is the recovery.
-- * Idempotent: both jobs select by state (pending and expired; older than 14
--   days), so running again only finds what is left. A backlog after an outage
--   is worked off by the next runs, 500 or 5 000 rows each.
-- * Runs older than 90 days are removed by prune_signals.
--
-- MONITORING: admin_maintenance_status() (administrators at aal2): for each
-- job, the last run, its outcome, rows and error, the last success, whether it
-- is overdue (no success for three intervals), and the backlog still waiting.
--
-- Non-destructive. Undo (development only): drop the functions and the table.

begin;

create table public.maintenance_runs (
  id bigint generated always as identity primary key,
  job text not null check (job in ('expire_holds', 'prune_signals')),
  started_at timestamptz not null default clock_timestamp(),
  finished_at timestamptz,
  rows_affected integer,
  outcome text not null check (outcome in ('done', 'skipped', 'failed')),
  error text check (error is null or char_length(error) <= 1000)
);
create index maintenance_runs_job_started on public.maintenance_runs (job, started_at desc);
alter table public.maintenance_runs enable row level security;
-- No policy, no client privilege: written by run_maintenance, read through
-- admin_maintenance_status.
revoke all on public.maintenance_runs from public, anon, authenticated;

-- Closes at most p_limit expired holds; returns how many.
create function public.expire_holds_batch(p_limit integer default 500)
returns integer
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  n integer;
begin
  with due as (
    select b.id from public.bookings b
     where b.status = 'pending' and b.hold_ends_at <= public.app_now()
     order by b.hold_ends_at
     limit greatest(1, least(coalesce(p_limit, 500), 5000))
     for update skip locked
  )
  update public.bookings x
     set status = 'canceled', ended_by = 'system', expired_hold = true, decided_at = public.app_now()
    from due
   where x.id = due.id and x.status = 'pending';
  get diagnostics n = row_count;
  return n;
end;
$$;

-- Deletes at most p_limit signals older than 14 days; returns how many.
create function public.prune_signals_batch(p_limit integer default 5000)
returns integer
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  n integer;
begin
  delete from public.student_events e
   where e.id in (select s.id from public.student_events s
                   where s.at < now() - interval '14 days'
                   order by s.id
                   limit greatest(1, least(coalesce(p_limit, 5000), 50000)));
  get diagnostics n = row_count;
  delete from public.maintenance_runs r where r.started_at < now() - interval '90 days';
  return n;
end;
$$;

create function public.run_maintenance(p_job text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_id bigint;
  v_rows integer;
begin
  if p_job is null or p_job not in ('expire_holds', 'prune_signals') then
    return jsonb_build_object('outcome', 'refused', 'reason', 'unknown_job');
  end if;
  -- One run of a job at a time (held until this transaction ends).
  if not pg_try_advisory_xact_lock(hashtext('thanawia.maintenance:' || p_job)) then
    insert into public.maintenance_runs (job, finished_at, rows_affected, outcome)
    values (p_job, clock_timestamp(), 0, 'skipped');
    return jsonb_build_object('outcome', 'skipped', 'job', p_job);
  end if;
  insert into public.maintenance_runs (job, outcome) values (p_job, 'done') returning id into v_id;
  begin
    v_rows := case p_job
      when 'expire_holds' then public.expire_holds_batch(500)
      else public.prune_signals_batch(5000) end;
  exception when others then
    -- The job's own changes are rolled back (this block is a savepoint); the
    -- failure is kept.
    update public.maintenance_runs
       set finished_at = clock_timestamp(), outcome = 'failed', rows_affected = 0,
           error = left(sqlstate || ': ' || sqlerrm, 1000)
     where id = v_id;
    return jsonb_build_object('outcome', 'failed', 'job', p_job, 'error', sqlstate);
  end;
  update public.maintenance_runs set finished_at = clock_timestamp(), rows_affected = v_rows where id = v_id;
  return jsonb_build_object('outcome', 'done', 'job', p_job, 'rows', v_rows);
end;
$$;

-- For the Admin Dashboard and any monitor: where each job stands.
create function public.admin_maintenance_status()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  return jsonb_build_object('outcome', 'maintenance', 'jobs', (
    select jsonb_agg(jsonb_build_object(
             'job', j.job,
             'interval_minutes', j.every,
             'last_run', l.started_at,
             'last_outcome', l.outcome,
             'last_rows', l.rows_affected,
             'last_error', l.error,
             'last_success', s.finished_at,
             'overdue', s.finished_at is null or s.finished_at < now() - make_interval(mins => 3 * j.every),
             'backlog', case j.job
               when 'expire_holds' then (select count(*) from public.bookings b
                                          where b.status = 'pending' and b.hold_ends_at <= public.app_now())
               else (select count(*) from public.student_events e where e.at < now() - interval '14 days') end)
           order by j.job)
      from (values ('expire_holds', 5), ('prune_signals', 1440)) j(job, every)
      left join lateral (select r.* from public.maintenance_runs r where r.job = j.job
                          order by r.started_at desc limit 1) l on true
      left join lateral (select r.finished_at from public.maintenance_runs r
                          where r.job = j.job and r.outcome = 'done' and r.finished_at is not null
                          order by r.started_at desc limit 1) s on true));
end;
$$;

revoke all on function public.expire_holds_batch(integer) from public, anon, authenticated;
revoke all on function public.prune_signals_batch(integer) from public, anon, authenticated;
revoke all on function public.run_maintenance(text) from public, anon, authenticated;
grant execute on function public.run_maintenance(text) to service_role;
revoke all on function public.admin_maintenance_status() from public, anon;
grant execute on function public.admin_maintenance_status() to authenticated;

commit;
