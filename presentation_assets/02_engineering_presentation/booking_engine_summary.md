# Registration and booking engine summary

Derived from the hosted function definitions (read-only, 9 Dec 2026): `submit_registration`, `decide_registration`, `request_booking`, `period_availability`, `decide_booking_checked`, `cancel_booking`, `booking_holds_seat`, `class_booking_block_reasons`, plus the triggers on registrations and bookings. Client side: `lib/data/booking`, `lib/data/registration`, `lib/data/supabase`.

## Annual registration
- **Eligibility:** signed in; an active student profile and not suspended (triggers); the center has an enabled policy for the academic year and today (Africa/Cairo) is inside its window; consent text version present; form complete; no pending or confirmed registration for the same student, center and year; submission limit not reached (staff can grant a retry); a trigger refuses real registration unless the center is opened for it.
- **Idempotency:** the same (student, key) returns the first answer.
- **Result:** a `pending` registration, version 1 stored, fee status `due` or `not_applicable`.
- **Decision (`decide_registration`):** center members only; the decision must match the version they saw; confirm is refused while a correction is pending; reject needs a reason and also rejects waiting booking requests. Statuses: pending, confirmed, rejected, canceled.

## Booking
- **Eligibility:** active student; class published with a verified, unsuspended, unarchived teacher; class bookings opened (real classes need the platform switch, a center agreement where applicable, and a class authorization); period open, opening date reached, before the join deadline; seat quota confirmed within 14 days; a registration pending or confirmed at the class's center when the class requires it; not already booked; no overlapping period of the same class.
- **Seat availability:** quota minus bookings that hold a seat. A booking holds a seat if it is confirmed, or pending with `hold_ends_at` in the future. An expired hold never counts.
- **Request (`request_booking`):** locks the period row (`FOR UPDATE`), replays by (student, idempotency key), checks availability, registration, duplicates and overlaps, inserts `pending` with `hold_ends_at` = now + the center's hold hours (default 48), never beyond the join deadline.
- **Decision (`decide_booking_checked`):** center members only; locks the period; the booking must be pending and not expired; reject needs a reason; confirm needs a confirmed registration and confirmed bookings of others below the quota.
- **Cancellation:** a pending request any time before its hold ends; a confirmed booking until the cancel notice (default 24 h) before the first lecture, then "contact the center"; centers (`cancel_booking_by_center`) and administrators (`admin_cancel_booking`) cancel with a reason. A job (`expire_holds`, every 5 minutes) sweeps expired holds to canceled by system.
- **Status values:** pending, confirmed, rejected, canceled. Payment status is a separate field (not_applicable, due, partial, received); there is no online payment.
- **Concurrency and safety:** period row lock, unique (student, idempotency key), SECURITY DEFINER functions with a fixed search path, authenticated clients have SELECT-only table access to bookings, append-only lifecycle history by trigger. Race tests exist in `supabase/local-postgres` (not run here).
- **Packages (migration 55, local only):** seats counted per lecture across packages; not applied to the hosted project.
