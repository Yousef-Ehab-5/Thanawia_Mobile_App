-- Corrective migration for 20261124000001_accounts.sql.
--
-- WHAT WENT WRONG
-- The first migration enabled Row Level Security and created policies that let
-- everyone read the reference tables, but it never granted the SELECT privilege
-- on them. In Postgres a table needs BOTH: the privilege (GRANT) and a policy
-- that allows the row. Without the grant, a signed-in student who updated their
-- study details was refused, because the profile's validation trigger reads
-- public.track_options (found by the database tests, step 7).
--
-- THE FIX
-- Grant SELECT on the five reference tables. The existing policies already limit
-- who may read them (everybody: they are public lists), and no write privilege
-- is granted, so nothing can change them from the app.
--
-- This was first applied by hand in the SQL editor for track_options. Running
-- this file is safe at any time: a GRANT that already exists changes nothing.

grant select on
  public.areas,
  public.education_systems,
  public.grades,
  public.academic_tracks,
  public.track_options
to anon, authenticated;
