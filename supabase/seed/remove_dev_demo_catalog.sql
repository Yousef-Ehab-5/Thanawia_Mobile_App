-- Removes the synthetic development catalog and nothing else: only rows flagged
-- is_demo = true (and what hangs from them by cascade: branches, offerings,
-- slots, assignments, contacts, role grants of those records). Real business
-- records (is_demo = false) are untouched. Safe to run on any database; it
-- deletes synthetic rows only.

begin;

delete from public.teachers where is_demo;
delete from public.centers where is_demo;

commit;
