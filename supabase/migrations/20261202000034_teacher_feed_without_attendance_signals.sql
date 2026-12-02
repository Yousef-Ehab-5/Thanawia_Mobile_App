-- Thanawia: keep attendance signals out of the teacher's notification feed
-- (2 Dec 2026).
--
-- Migration 31 writes one teacher_events row ('attendance_recorded') for every
-- check-in so the Teacher Dashboard can refresh its attendance page as it
-- happens. That row is a live signal, not news: a class of forty students
-- scanning in would push forty "Update" lines into the notification feed and
-- (with its limit of 50) push real notifications such as center requests off
-- it. The feed now leaves the signal out; the Realtime subscription and the
-- attendance functions are unchanged.

begin;

create or replace function public.teacher_notifications(p_teacher_id text, p_limit integer default 50)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v jsonb;
begin
  if auth.uid() is null or not public.is_teacher_account(p_teacher_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', e.id, 'kind', e.kind, 'at', e.at, 'details', e.details,
           'center_name', c.name, 'offering_id', e.offering_id,
           'class_title', (select public.teacher_class_title(o) from public.offerings o where o.id = e.offering_id),
           'period_label', (select p.label from public.booking_periods p where p.id = e.period_id))
           order by e.at desc, e.id desc), '[]'::jsonb)
    into v
    from (select * from public.teacher_events e
           where e.teacher_id = p_teacher_id
             and e.kind <> 'attendance_recorded'
           order by e.at desc, e.id desc
           limit least(greatest(coalesce(p_limit, 50), 1), 200)) e
    left join public.centers c on c.id = e.center_id;
  return jsonb_build_object('outcome', 'notifications', 'events', v);
end;
$$;

commit;
