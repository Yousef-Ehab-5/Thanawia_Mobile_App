-- Thanawia: live updates for the Center Dashboard (Phase 4E).
--
-- Adds the bookings and registrations tables to Supabase Realtime's
-- publication, so the dashboard hears of a new request or a student's change
-- at once instead of on its next 20-second read. Realtime applies each
-- subscriber's Row Level Security before sending a change: a center member
-- receives only its own center's rows (policies of migration 6), a student
-- only their own. The dashboard uses the event only as a signal to read the
-- console again through the usual functions; the payload is not displayed.
--
-- Non-destructive. Guarded: a database without the publication (the local
-- test PostgreSQL) or with the tables already in it is left as it is.

begin;

do $$
declare
  t text;
begin
  if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    raise notice 'no supabase_realtime publication here; nothing to do';
    return;
  end if;
  foreach t in array array['bookings', 'registrations'] loop
    if not exists (select 1 from pg_publication_tables
                    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end;
$$;

commit;
