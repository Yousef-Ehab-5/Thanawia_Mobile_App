-- Undoes supabase/migrations/20261126000006_registration_booking.sql.
-- DESTRUCTIVE: drops every registration, booking, period and policy. Development
-- projects only, and only if you are sure. Lives outside migrations/ on purpose.

begin;

drop function if exists public.decide_booking(uuid, boolean, text);
drop function if exists public.decide_registration(uuid, boolean, text);
drop function if exists public.cancel_booking(uuid);
drop function if exists public.request_booking(text, text);
drop function if exists public.cancel_registration(uuid);
drop function if exists public.submit_registration(text, text, jsonb, boolean);
drop function if exists public.period_availability(text, timestamptz);
drop function if exists public.booking_holds_seat(public.bookings, timestamptz);

drop table if exists public.bookings;
drop table if exists public.registrations;
drop table if exists public.period_sessions;
drop table if exists public.booking_periods;
drop table if exists public.group_booking_settings;
drop table if exists public.registration_policies;
drop table if exists public.academic_years;

drop function if exists public.cairo_today(timestamptz);
drop function if exists public.cairo_instant(date, time);
drop function if exists public.validate_group_booking_settings();
drop function if exists public.validate_academic_year();

commit;
