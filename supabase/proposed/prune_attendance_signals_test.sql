-- Test for the PROPOSED prune_signals_batch (supabase/proposed/
-- 20261202000036_prune_attendance_recorded_signals.sql). Run it after that file.
-- Rolled back. Look for "prune attendance signal tests passed".

begin;

do $$
declare
  n integer;
begin
  insert into public.teachers (id, name, main_subject_id, status, is_demo) values ('px-t', 'PX Teacher', 'physics', 'draft', true);
  insert into public.teacher_events (teacher_id, kind, at) values
    ('px-t', 'attendance_recorded', now() - interval '30 days'),
    ('px-t', 'attendance_recorded', now() - interval '20 days'),
    ('px-t', 'attendance_recorded', now() - interval '15 days'),
    ('px-t', 'attendance_recorded', now() - interval '2 days'),
    ('px-t', 'attendance_recorded', now()),
    ('px-t', 'enrollment_canceled', now() - interval '30 days'),
    ('px-t', 'enrollment_confirmed', now() - interval '200 days'),
    ('px-t', 'affiliation_requested', now() - interval '90 days');

  n := public.prune_signals_batch(5000);
  if n < 3 then raise exception 'expected at least the 3 old check-in signals, got %', n; end if;
  if (select count(*) from public.teacher_events where teacher_id = 'px-t' and kind = 'attendance_recorded') <> 2 then
    raise exception 'old check-in signals were not pruned, or recent ones were';
  end if;
  if (select count(*) from public.teacher_events where teacher_id = 'px-t' and kind <> 'attendance_recorded') <> 3 then
    raise exception 'a real teacher event (analytics, notifications) was deleted';
  end if;
  if (select count(*) from public.teacher_events where teacher_id = 'px-t' and kind = 'enrollment_canceled'
        and at < now() - interval '14 days') <> 1 then
    raise exception 'an old enrollment_canceled event was deleted: the teacher report would change';
  end if;

  -- The batch limit applies per table and oldest first.
  insert into public.teacher_events (teacher_id, kind, at)
  select 'px-t', 'attendance_recorded', now() - interval '40 days' - (g || ' minutes')::interval from generate_series(1, 7) g;
  n := public.prune_signals_batch(3);
  if n < 3 or (select count(*) from public.teacher_events where teacher_id = 'px-t' and kind = 'attendance_recorded'
                 and at < now() - interval '14 days') <> 4 then
    raise exception 'the batch limit was not respected: % deleted', n;
  end if;
  -- A second run continues where the first stopped.
  perform public.prune_signals_batch(3);
  perform public.prune_signals_batch(3);
  if exists (select 1 from public.teacher_events where teacher_id = 'px-t' and kind = 'attendance_recorded'
               and at < now() - interval '14 days') then
    raise exception 'repeated runs did not finish the cleanup';
  end if;

  raise notice 'prune attendance signal tests passed';
end;
$$;

rollback;
