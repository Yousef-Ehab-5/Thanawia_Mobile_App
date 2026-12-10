# Engineering challenges

Every challenge below is taken from the repository, migrations, tests or project documents. Nothing here is an invented incident. Where a result was recorded by the project and not re-run for this presentation, it says so. Do not claim personal credit for details you cannot explain; the project was built by a solo founder with AI assistance (ADR-001).

## 1. Preventing overbooking
- **Original problem:** Two students request the last seat at the same moment, or the same request is sent twice after a lost response.
- **Why difficult:** A check in the app and an insert on the server are two steps; concurrent requests can both pass the check.
- **Solution:** `request_booking` locks the `booking_periods` row (`for update`), replays the first answer for the same idempotency key, re-checks registration, duplicates, overlap and seats, then inserts a pending hold. Unique partial indexes (`bookings_one_active`, `registrations_one_active`) are the last guard.
- **Implementation:** `supabase/migrations/20261126000007_registration_workflow.sql:573-680`; `20261126000006_registration_booking.sql:171-175`.
- **Verification:** `supabase/local-postgres/concurrency_test.py` (12 students, 3 seats, real simultaneous connections, plus a `--no-lock` control meant to lose the race). Recorded in `docs/decisions/phase-7-platform-hardening.md`: 3 booked and 9 refused; the same request sent 8 times gave 1 booking; a registration submitted 6 times gave 1 active. Not re-run for this presentation.
- **Remaining limitations:** Requests for one period are serialized. Migration 55 (lecture seats shared across packages) is tested locally and not applied to hosted.
- **Lesson:** Put the check and the write inside one locked database transaction, and make retries idempotent.

## 2. Expired holds must not block seats
- **Original problem:** A pending booking holds a seat; if the center never answers, the seat must come back.
- **Why difficult:** A background job can fail or lag, leaving seats blocked or showing wrong state.
- **Solution:** Derive, do not store: a hold counts only while `status = 'pending'` and the time is before `hold_ends_at` (`booking_holds_seat`). Availability, duplicate checks and confirmation all use that rule. A cron job (`expire_holds`, every 5 minutes on the development project) only tidies rows. The app shows such a booking as Expired.
- **Implementation:** `20261126000006:224-232`; `20261126000007:999-1012`; `lib/data/models/booking.dart:257`.
- **Verification:** SQL tests for registration and booking; unit tests of booking rules.
- **Remaining limitations:** Cron runs on the development project only.
- **Lesson:** Correctness must not depend on a scheduled job.

## 3. Server-side gates versus client gates
- **Original problem:** A security review (finding 85) found that real annual registration was open on the server while only bookings were gated.
- **Why difficult:** The app hid the path, so the gap was invisible in normal use.
- **Solution:** Migration 39 closes registration in the database; real bookings also need a four-condition gate (verified center, not suspended, agreement in effect, platform switch `real_bookings_enabled`, which is off and has no setter).
- **Verification:** Applied by the owner and verified closed on the hosted project (recorded in `CLAUDE.md` and `docs/refinement/hosted-verification-2026-12-07.md`).
- **Remaining limitations:** No external penetration test.
- **Lesson:** A rule enforced only in the UI is not a rule.

## 4. Corrupted Arabic letters in a migration
- **Original problem:** `normalize_search_text` had Arabic letters corrupted in transit (finding 56).
- **Solution:** Migration 30 rewrites it with Unicode escapes so the file is encoding-safe.
- **Verification:** Recorded in `CLAUDE.md`; test files for search text exist (`lib/core/search_text.dart` and its tests).
- **Lesson:** Keep non-ASCII logic out of text that crosses tools.

## 5. An ambiguous API embed
- **Original problem:** A later migration made a teacher-subject relationship ambiguous for the REST API (finding 57).
- **Solution:** Fixed and guarded by `test/tool/postgrest_embedding_test.dart`.
- **Lesson:** Schema changes can break API shapes; add a test.

## 6. Price multiplied by four
- **Original problem:** A hosted period showed EGP 600 for three lectures at EGP 150 because the dashboard pre-filled "price x 4" and the server did not relate price to lectures.
- **Solution:** Booking packages with calculated pricing (server multiplies by lectures actually included) or fixed pricing, agreed price stored immutably (migration 55, local).
- **Remaining limitations:** Not applied to hosted; the hosted record was deliberately not modified.
- **Lesson:** Prices are server facts, not UI defaults.

## 7. Keeping sessions out of plain storage
- **Original problem:** Earlier builds saved the session in a plain file.
- **Solution:** Session and PKCE verifiers are kept in the platform secure store; the legacy file is deleted at startup.
- **Implementation:** `lib/bootstrap.dart:156-170`; `lib/data/auth/secure_auth_storage.dart:95`.
- **Remaining limitations:** Email confirmation is still off on the development project.
