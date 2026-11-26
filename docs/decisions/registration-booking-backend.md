# Registration and booking on the server (Phase B, step B7)

| | |
|---|---|
| Date | 26 Nov 2026 |
| Status | Built on branch `prototype-and-accounts`; verified on a local PostgreSQL 17 with stubbed Supabase schemas and a local PostgREST. **Not applied to the hosted project** (checklists G and H). The app has Supabase repositories for registration, booking, Schedule, notifications, group names and the center console, chosen with `BOOKING_SOURCE=server`; the default build stays on the labelled demo simulation |
| Migrations | `supabase/migrations/20261126000006_registration_booking.sql`, `…000007_registration_workflow.sql` (rollbacks in `supabase/rollbacks/`) |
| Tests | `supabase/tests/registration_booking_test.sql`, `supabase/local-postgres/concurrency_test.py`, `test/data/booking/booking_server_codes_test.dart`, `test/data/booking/supabase_student_records_test.dart` (no server), `test/supabase_integration/local_registration_booking_contract_test.dart` and `local_student_isolation_test.dart` (local database) |

## How hard rule 10 is enforced

| Rule | Where |
|---|---|
| One active registration per student, center and year | partial unique index `registrations_one_active`; `submit_registration` answers `already_active`; simultaneous submissions tested (6 at once: 1 accepted) |
| Submission limit, with staff-assisted retry later | `registration_policies.submission_limit`; `submission_limit_reached` (the retry request flow comes with the center portal) |
| A seat belongs to one period; seats are derived | `period_availability()`: quota − confirmed − pending with a live hold; no stored counter |
| Expired holds count for nothing, at read time | `booking_holds_seat()` compares with the time of the read; an expired request of the same student is closed (`expired_hold`) when they ask again |
| No overbooking | `request_booking` locks the period row (`FOR UPDATE`); `decide_booking` takes the same lock and re-checks confirmed seats against the quota; unique index `bookings_one_active` as the last line. **Race test: 12 students, 3 seats → exactly 3 holds. Control without the lock → 12 holds (overbooked)**, so the test does detect the problem |
| Idempotency | `unique (student_id, idempotency_key)`; checked under the period lock; 8 simultaneous copies of one request → 1 booking, 1 answer |
| Confirmed only by the center, only with a confirmed registration and a live hold | `decide_booking` checks `is_center_member()` of the period's center; answers `not_found` for other centers (no leak); `registration_not_confirmed`, `expired`, `no_seats`, `not_pending` |
| Clients never write a status | the tables have no insert/update/delete privilege or policy for the API roles; everything goes through the functions (tested: direct insert and status update are refused) |
| Confirmation and payment are separate | `bookings.payment_status`, `registrations.fee_status`: separate columns; nothing charges (no payments phase) |
| No real booking without a written agreement (RB-16) and D1 | `group_booking_settings.bookings_enabled` defaults to false; a non-demo group can be enabled only with `agreement_reference` (trigger). Settings are not writable from the API: an administrator sets them in the dashboard |
| Cancellation notice | `cancel_booking`: awaiting → canceled; confirmed → canceled before `first session − cancel_notice_hours`, otherwise "contact the center" (`deadline_passed` / `period_started`) |
| Times in Africa/Cairo | `cairo_instant()`, `cairo_today()` |

A period belongs to the academic year that contains its first day; academic years may not overlap (trigger), found when the test's own year overlapped the seeded one.

## The app side so far

`lib/data/booking/booking_server_codes.dart` maps every answer code of the functions to the app's own refusal types. A test reads the migration and fails if a code exists on one side only. Two refusals were added to the domain because the server can return them: `ConfirmRefusal.noSeats` (seat re-check) and `ConfirmRefusal.reasonRequired`.

## End-to-end integration (migration 7 and the app, 26 Nov 2026)

**Server.** `app_now()` is the one clock of every expiry, deadline and hold check (the local test support can move it; nothing in the hosted project sets it). Registrations keep every version (`registration_versions`), carry the consent text version and an idempotency key (a repeated submission returns the same registration), and support the full workflow of R3: edit while pending, contact-only updates while confirmed, the center returning a form for correction (one open request at a time, `correction_pending` blocks a decision), the student's correction request, and a staff-assisted retry after the submission limit. `decide_registration` takes the version the staff member saw and refuses a newer one (`version_conflict`). Rejecting or canceling a registration ends the student's live bookings at that center and year with the reason. `cancel_booking_by_center` needs a reason. `group_availability` answers every period of a group in one request.

**App.** `lib/data/supabase/` holds `StudentRecords` (every read filtered by the signed-in student as well as by RLS), the Supabase registration, booking, Schedule, notifications and group-directory repositories, and `SupabaseStaffRepository` (the center console for an account with `role_grants`; it covers only the centers it is a member of). The repositories validate the form on the device first, call the functions, map every answer code to the app's refusal types (`booking_server_codes.dart`; a test fails if a code exists on one side only) and an unknown answer to a typed failure. A network failure becomes `OfflineFailure` (Retry), and a retried request reuses its idempotency key. `bootstrap.dart` uses them with `BOOKING_SOURCE=server`; the banners then say "Test … development database … fictional centers" instead of "nothing is sent" (`lib/display/booking_notices.dart`), and the console hides the simulation-only clock, reset, fee and quota controls.

**Verified (local database, not hosted).** The shared registration and booking contract (34 tests) passes against both the demo and the Supabase repositories; 4 isolation tests (another student cannot read or cancel, nobody writes a status, switching accounts); the SQL tests; the race tests; and the whole journey on the Android emulator (register, operator confirms, request, operator confirms, Schedule shows the sessions, cancel, seats return from 9 to 10). The journey found and fixed a defect: screens that kept using a disposed provider after a slow answer (regression test `test/features/booking/booking_notifiers_dispose_test.dart`).

**Development operator.** `supabase/local-postgres/dev_demo_journey.py` makes the fixed development student an operator of the **demo** centers only, so the journey can be approved inside the app. On the hosted project this is checklist H4, by hand, for the owner's own test account and demo centers only.

## Not done yet (next steps)

- Apply migration 7 to the hosted project and run the journey there (checklist H).
- Scheduled hold expiry: `expire_holds()` exists for the service role; holds are already excluded at read time, so a schedule is housekeeping only (a cron job needs the owner's go-ahead on the hosted project).
- Reminder and notification records (B9), the audit log, and the center portal screens (E2).
