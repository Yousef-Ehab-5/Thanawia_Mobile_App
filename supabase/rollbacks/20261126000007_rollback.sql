-- Undoes supabase/migrations/20261126000007_registration_workflow.sql.
-- DESTRUCTIVE: drops registration versions, correction and retry requests and
-- the workflow columns. Development projects only, and only if you are sure.
-- Lives outside migrations/ on purpose.
--
-- Migration 7 replaced some functions of migration 6 with new signatures, so
-- this is not a return to "migration 6 only": after it, run
-- rollbacks/20261126000006_rollback.sql as well (a full undo of both), then
-- apply migrations 6 and 7 again if needed.

begin;

drop function if exists public.expire_holds();
drop function if exists public.cancel_booking_by_center(uuid, text);
drop function if exists public.grant_submission_retry(uuid);
drop function if exists public.apply_registration_correction(uuid);
drop function if exists public.return_registration_for_correction(uuid, integer, text);
drop function if exists public.decide_registration(uuid, boolean, integer, text);
drop function if exists public.request_submission_retry(text, text);
drop function if exists public.request_registration_correction(uuid, jsonb, text);
drop function if exists public.update_registration_contact(uuid, jsonb);
drop function if exists public.edit_registration(uuid, jsonb, boolean);
drop function if exists public.submit_registration(text, jsonb, text, text, uuid);
drop function if exists public.group_availability(text);
drop function if exists public.live_bookings_at(uuid, text, text);
drop function if exists public.submission_allowance(uuid, text, text);
drop function if exists public.save_registration_version(uuid, jsonb, text);
drop function if exists public.form_is_complete(jsonb);
drop function if exists public.current_policy(text, date);

drop table if exists public.retry_requests;
drop table if exists public.correction_requests;
drop table if exists public.registration_versions;

drop index if exists public.registrations_idempotent;
alter table public.registrations
  drop column if exists idempotency_key,
  drop column if exists previous_id,
  drop column if exists correction_message,
  drop column if exists decided_version,
  drop column if exists consent_text_version;

-- period_availability, request_booking, cancel_booking, cancel_registration and
-- decide_booking now use app_now(); rollbacks/20261126000006_rollback.sql drops
-- them, so app_now() goes last, with cascade only for those dependants.
drop function if exists public.app_now() cascade;

commit;
