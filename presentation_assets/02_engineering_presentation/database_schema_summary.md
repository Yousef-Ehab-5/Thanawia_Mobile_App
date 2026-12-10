# Database schema summary

Source: hosted DEVELOPMENT Supabase project, read-only (information_schema, pg_constraint, pg_policies, pg_proc), 9 Dec 2026. Hosted migration history lists versions 1 to 54; the repository also holds migration 55 (booking packages), not applied there. Structure only; no row data is reproduced.

| Item | Count |
|---|---|
| Public tables | 59 (RLS enabled on all 59) |
| Foreign key constraints | 110 |
| RLS policies | 69 |
| Functions in public | 351 (312 SECURITY DEFINER; 16 executable by anon, 192 by authenticated) |
| Extensions | pg_cron, pg_stat_statements, pgcrypto, plpgsql, supabase_vault, uuid-ossp |
| pg_cron jobs | thanawia-expire-holds (every 5 minutes), thanawia-prune-signals (daily 01:30 UTC) |

## Domains and tables
- **Identity and access (8):** account_profiles, student_profiles, role_grants, role_invitations, staff_invitations, invitation_attempts, account_suspensions, review_authorship
- **Academic reference and geography (10):** education_systems, academic_tracks, grades, subjects, academic_years, track_options, track_subjects, countries, governorates, areas
- **Teachers (7):** teachers, teacher_subjects, teacher_profile_details, teacher_links, teacher_agreements, teacher_center_affiliations, teacher_events
- **Centers and branches (5):** centers, branches, contact_channels, center_agreements, center_registration_authorizations
- **Classes (9):** offerings, class_details, class_private, offering_grades, schedule_slots, class_proposals, group_booking_settings, class_booking_authorizations, class_booking_events
- **Annual registration (5):** registration_policies, registrations, registration_versions, correction_requests, retry_requests
- **Booking and sessions (5):** booking_periods, period_sessions, session_changes, bookings, payment_records
- **Check-in and attendance (4):** attendance_records, attendance_events, ticket_scans, ticket_keys
- **Platform, history and audit (6):** platform_flags, platform_booking_events, audit_log, lifecycle_events, student_events, maintenance_runs

## Key relationships
centers 1—n branches; areas 1—n branches; teachers 1—n offerings; branches 1—n offerings; offerings 1—n booking_periods; booking_periods 1—n period_sessions and 1—n bookings; auth.users 1—n registrations and bookings; centers 1—n registrations; bookings 1—n attendance_records and payment_records; teachers n—n centers through teacher_center_affiliations; auth.users 1—1 student_profiles.

Files: `database_erd.png|svg|mmd` (15 tables), `database_erd_detailed.png|svg|mmd` (all 59). Data source: `06_editable_sources/data/schema_data.mjs`.
