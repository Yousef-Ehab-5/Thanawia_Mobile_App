-- Internal columns of the public catalog are no longer readable by clients.
-- (teachers, centers, offerings, teacher-center assignments, booking settings)
--
-- Migration 5 granted SELECT on whole tables; later migrations added internal
-- columns to those tables (who verified a record, the administrator's notes,
-- the suspension reason, the linked login account). Row level security limits
-- WHICH rows a visitor reads, not which columns, so anyone with the public key
-- could read them for every published record. Column privileges close that.
-- Administrators and members read these through functions, as before.
--
-- DEPLOYMENT ORDER: build and run the applications of this release first. An
-- older student app or Center Dashboard asks for every column of teachers,
-- centers or group booking settings and would be refused.
--
-- A column added later is NOT readable until it is granted here by name.
begin;

do $$
declare
  hidden constant jsonb := jsonb_build_object(
    'teachers', array['account_id', 'verification_note', 'verified_by', 'suspension_reason',
                      'status_before_suspension'],
    'centers', array['verification_note', 'verified_by', 'suspension_reason', 'status_before_suspension'],
    'offerings', array['classified_by'],
    -- Account identifiers of whoever asked for or decided an assignment.
    'teacher_center_affiliations', array['requested_by', 'decided_by'],
    -- The reference of the center's written (commercial) agreement.
    'group_booking_settings', array['agreement_reference']);
  t text;
  cols text;
begin
  for t in select jsonb_object_keys(hidden) loop
    select string_agg(quote_ident(a.attname), ', ' order by a.attnum) into cols
      from pg_attribute a
     where a.attrelid = ('public.' || t)::regclass and a.attnum > 0 and not a.attisdropped
       and not (hidden -> t) ? a.attname::text;
    execute format('revoke select on public.%I from anon, authenticated', t);
    execute format('grant select (%s) on public.%I to anon, authenticated', cols, t);
  end loop;
end;
$$;

commit;
