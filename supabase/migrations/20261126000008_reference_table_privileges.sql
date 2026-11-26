-- Hardening for 20261124000001_accounts.sql and 20261124000002_reference_table_grants.sql.
--
-- WHAT WAS FOUND (hosted inspection, 26 Nov 2026)
-- On the hosted project, Supabase's default privileges had given the API roles
-- anon and authenticated REFERENCES, TRIGGER and TRUNCATE on the five reference
-- tables created by the first migration (areas, education_systems, grades,
-- academic_tracks, track_options). Migration 2 only added SELECT; it never
-- revoked the defaults. Every later migration starts with "revoke all", so its
-- tables are clean. The REST API cannot send TRUNCATE, but no API role should
-- hold it (hard rule 7: nothing writes the reference lists from the app).
--
-- THE FIX
-- Revoke everything from the API roles on those tables and grant SELECT again.
-- Reads are unchanged (the "reference lists are public" policies still apply).
-- Safe to run more than once.

begin;

revoke all on
  public.areas,
  public.education_systems,
  public.grades,
  public.academic_tracks,
  public.track_options
from anon, authenticated;

grant select on
  public.areas,
  public.education_systems,
  public.grades,
  public.academic_tracks,
  public.track_options
to anon, authenticated;

commit;
