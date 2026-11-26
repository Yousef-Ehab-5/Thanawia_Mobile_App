# Registration and booking on the server (Phase B, step B7, first part)

| | |
|---|---|
| Date | 26 Nov 2026 |
| Status | Built on branch `prototype-and-accounts`; verified on a local PostgreSQL 17 with stubbed Supabase schemas. **Not applied to the hosted project** (checklist G). The app still runs registration and booking on the labelled demo simulation; the Supabase repositories are the next step |
| Migration | `supabase/migrations/20261126000006_registration_booking.sql` (rollback in `supabase/rollbacks/`) |
| Tests | `supabase/tests/registration_booking_test.sql`, `supabase/local-postgres/concurrency_test.py`, `test/data/booking/booking_server_codes_test.dart` |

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

## Not done yet (next steps)

- `SupabaseRegistrationRepository`, `SupabaseBookingRepository`, `SupabaseScheduleRepository` passing the shared contract suite, and the bootstrap switch (kept on the demo simulation until D1 and a center agreement allow real bookings).
- Registration versions, correction requests and staff-assisted retries on the server (the demo has them).
- Reminder and notification records (B9), the audit log, and the center portal screens (E2).
