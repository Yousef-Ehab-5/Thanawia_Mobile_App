# QR tickets, lecture check-in, attendance and cash records

Owner approval: 2 Dec 2026 ("QR-based booking, lecture check-in and attendance refinement"). Built the same day on branch `prototype-and-accounts`, migrations 31 to 34. Nothing is pushed or deployed.

## 0. The specification I was asked to follow

The owner's message says "proceed with the previously provided QR booking specification". **No such document exists** in this conversation, the repository, `docs/documents/` or the earlier session transcripts I could read. I worked from the bullet list in the approval message and recorded every design decision below so the owner can compare it with the specification they have in mind and ask for changes. If the specification differs on any point, the points most likely to differ are marked **(decision)**.

## 1. What was built

| Application | What |
|---|---|
| Database (migrations 31 to 34) | Dynamic tickets; check-in by QR or typed code; attendance records and history; scan log; cash receipts; teacher and administrator views; student, teacher and center live signals |
| Student app | **My ticket**: the QR code and the backup code of one lecture, its state, the cash balance; a "My ticket" button on each confirmed lecture in Schedule |
| Center Dashboard | **Check-in**: today's lectures with counts, camera scanner, typed-code fallback, roster, manual marking and correction with a reason, cash receipts |
| Teacher Dashboard | **Attendance**: own lectures by day with counts, roster (name and grade only), manual marking with a reason |
| Admin Dashboard | **Attendance**: counts, scanner use, corrections, cash recorded by centers, by center and by day, scan log. Monitoring only. Also: agreement label fix, "partly received" payment label |

The booking engine, periods, lecture sessions, roles, Realtime channels and design system are reused. No online payment exists and no real booking was enabled.

## 2. How a ticket works

- **One ticket per lecture occurrence** of a confirmed booking: `(booking, session date, start time)`. A pending, rejected, canceled or expired booking has none. A lecture that is moved or canceled stops having a ticket (the old ticket fails with "lecture not found").
- **The QR text is signed by the server.** `my_ticket` returns `TQ1.<booking>.<date>.<time>.<30-second window>.<22-character signature>`: an HMAC-SHA256 of those fields with a secret in the unreadable table `ticket_keys`. No name, grade, price or phone number is in it. **(decision)** The student app only draws what it is given; it cannot make or check a ticket. The function that creates the text is not callable by clients; only `my_ticket` is, and only for the student's own confirmed booking.
- **It is short-lived.** The app asks again every 20 seconds. The center accepts windows from 2 minutes back to 30 seconds ahead (about two and a half minutes), so a screenshot sent to a friend is useless a few minutes later and cannot be replayed on another lecture (the lecture is inside the signature).
- **Check-in window.** From 60 minutes before the start until the lecture ends. Earlier: "too early" with the opening time. Later: "lecture ended". **(decision)** A check-in more than **15 minutes** after the start is recorded as **late**. **(decision)**
- **Typed code (fallback).** 8 characters from an alphabet without look-alikes (`K7QM-4XPD`), derived from the same secret per minute and per lecture, valid for the current minute and the six before. The staff member picks the lecture first, so a code is checked against one lecture and one student only. Thirty failed tries in ten minutes block that staff member (per member, not per center) until they clear.
- **Duplicates.** A unique record per `(booking, lecture)` makes a second scan a no-op that reports the first check-in time, even if two staff scan at the same instant (tested with real concurrent connections). Every attempt, accepted or refused, is kept in the scan log.
- **Who may scan:** owners and staff of the lecture's center. Not students, teachers, administrators or staff of another center. **Who may record by hand:** the same center members, and the teacher of that group, always with a reason (3 characters or more) and from one hour before the lecture. **Administrators cannot record anything** (they monitor). **(decision)**
- **Statuses:** present, late, absent, excused. The ticket of a student marked absent still works (it becomes late or present and the change is in the history). A student cannot be absent from the app side; absence is only ever recorded by a person.
- **History.** `attendance_events` is append-only: every first record and every correction with the previous status, method, who (role) and the reason.

## 3. Cash

- A center records cash it took at the desk: an amount (never more than the price still due), an optional note, an idempotency key. Staff may record; only an owner may cancel a receipt, with a reason; receipts are never deleted. **(decision)**
- `bookings.payment_status` is a summary the server keeps in step: `not_applicable` (nothing recorded), `partial`, `received`. (`due` from the older schema is unused.) Payment and attendance never change each other: a student can attend with a balance due, and pay without attending. This is covered by tests.
- Cash appears on the center's scan result and roster, on the student's ticket (as a plain line, "in cash at the center"), and as counts in the administrator's figures. **Teachers see no payment information.** There is no online payment, no card, no wallet.

## 4. Live updates

| Receiver | How |
|---|---|
| Student app | `student_events` signal `attendance_changed` or `payment_changed` over Realtime, plus the ticket's own 20-second refresh; falls back to a poll every minute |
| Center Dashboard | Realtime on attendance and receipts, with a 15-second poll fallback |
| Teacher Dashboard | `teacher_events` signal `attendance_recorded` (kept out of the notification list, migration 34) |
| Admin Dashboard | No Realtime (administrators have no row access); the Attendance page reads again every 15 seconds while it is open |

## 5. Privacy

- Attendance and its history are deleted with the student's account (cascade). The scan log is kept, with the booking reference set to nothing, so counts survive without identifying the student. **(decision, for legal review)**
- Teachers see the name and grade of students confirmed in their own lectures, nothing else. Administrators see counts and centers, never student names; the scan log shows the staff member's email.
- Nothing is sent to a phone: notifications stay in-app.

## 6. Scanner implementation (Center Dashboard)

- The browser's camera (`getUserMedia`) and **jsQR 1.4.0** (Apache-2.0), vendored at `apps/center_dashboard/web/vendor/jsQR.js` with its license and loaded from `index.html`; nothing is fetched at run time. It only reads text; the server decides. The camera needs HTTPS or `localhost` and the user's permission. A fake scanner is used in tests.
- The student's QR is drawn with `qr_flutter` 4.1.0 (pure Dart; recorded in `dependencies.md`).

## 7. Security review (findings 59 to 65)

| # | Finding | Result |
|---|---|---|
| 59 | A malformed token with an empty part passed the format check because a NULL comparison is not false | Fixed before release: the check is `coalesce(..., false)`; the test sends empty, truncated, altered and re-timed tokens |
| 60 | Every check-in wrote a `teacher_events` row that the teacher's notification list would show as "Update" and, with its 50-row limit, would push real notifications (center requests) off the list | **Fixed in migration 34** (applied to the hosted development project, recorded); the signal still drives the live attendance page; SQL test added |
| 61 | An agreement recorded for a future date was labelled "Revoked" in the Admin Dashboard, and the center's panel did not say when it would start | Fixed: the server reports `scheduled`; both dashboards say "Starts <date>"; a scheduled agreement still does not open real bookings |
| 62 | The Center Dashboard's **Open bookings** button was enabled when the center did not meet the conditions | Fixed: disabled with the reasons (not verified, no agreement in effect, the platform switch is off, real group closed); the server refuses anyway |
| 63 | A test of account deletion failed after migration 31 because the new tables reference accounts | The tables are on the deletion list (attendance deleted, scan and receipt references set to nothing). **I changed the allow-list in `supabase/tests/delete_account_test.sql` to say so; please review that decision.** |
| 64 | Possible brute force of the 8-character code (about 40 bits) | Mitigated: per-lecture scope, a 7-minute life, 30 failures per 10 minutes per staff member, every attempt logged, a code is useless without the staff member's session |
| 65 | The student's screen could keep showing an old QR code after the network dropped | The app drops the QR to a Retry state after 150 seconds without a fresh answer; tested |

Reviewed and unchanged: all new tables have Row Level Security and clients cannot write them; every function is `security definer` with `search_path ''` and checks the caller; `anon` cannot execute any of them (tested); the ticket secret is unreadable by every client role.

## 8. What was verified

Run on 2 Dec 2026. Counts are from the actual runs.

| Check | Result |
|---|---|
| Local PostgreSQL: every migration and every SQL test (including tickets, cash, attendance views, the notification feed) | ALL OK |
| Local real-connection race tests (simultaneous scans, simultaneous payments) | passed |
| Student app: `flutter analyze` 0 issues; `flutter test` | 1991 passed, 55 skipped (existing skips), 0 failed |
| Center Dashboard tests / Teacher Dashboard tests / Admin Dashboard tests | 52 / 31 / 40 passed; analyze 0 issues in each |
| Hosted development project | Migrations 31 to 34 applied and recorded (34 applied 2 Dec 2026 after the others). Rolled-back SQL tests on hosted: **attendance views and cash payments passed**. **The tickets test (`tickets_attendance_test.sql`) was declined by the connector and has not run on hosted** (checklist Q). |
| Emulator against the local API | Ticket shown, real QR decoded from a screenshot and scanned as center staff, duplicate refused, ticket changed to "Checked in" by itself (§9) |

## 9. Emulator demonstration against the local database

Run on 2 Dec 2026 on the Android emulator (Pixel 7a image) with the student app built `--dart-define=BOOKING_SOURCE=server` against the **local** PostgreSQL through PostgREST (the same server functions as the hosted project; no Supabase Auth locally, so the development student's token is a local one). Synthetic data only.

1. A confirmed booking of the development student with a lecture today starting in about 25 minutes was created in the local database. The **Schedule** tab (server-backed) listed it with the new **My ticket** button.
2. **My ticket** showed "Ready to scan", the server-signed QR code, the backup code (`SNCU-7RJ9`), the cash balance ("Not paid yet: EGP 1000 to pay in cash at the center") and the demo address.
3. **A real scan of the rendered QR code:** a screenshot of the emulator screen was taken, the QR code in it was decoded by OpenCV (82 characters, the `TQ1...` text), and that text was submitted as a center staff member (a separate account, center staff of that demo center) to `center_scan_ticket`. Result: `checked_in`, status `present`, student and class named, the amount due shown. The same QR submitted again: `already_checked_in` (no second record).
4. About 25 seconds later, with no action on the phone, the ticket changed on its own to **Checked in**: "You were marked present at Wed 2 Dec, 1:15 PM. Nothing more to do." (the ticket's 20-second refresh; the local API has no Realtime).

Screenshots (kept outside the repository, `D:\Thanawia_tools\screenshots\qr-ticket\`): `1-schedule-my-ticket-button.png`, `2-ticket-ready-to-scan.png`, `3-ticket-checked-in.png`.

What this does not show: a phone camera or a browser webcam reading the QR (the decode was done from a screenshot by OpenCV, not by the dashboard's jsQR scanner), the hosted project, or the three dashboards in a browser.

## 10. Not verified (be explicit)

- The tickets SQL test on the hosted project (declined; the owner can paste the file into the SQL editor: it rolls back).
- A real-session browser run of the Center Dashboard scanner against the hosted project with a physical webcam, and of the Teacher and Admin attendance pages against hosted data. The widget tests, the local SQL and the emulator run cover the logic; the camera path is covered only by the fake scanner and by a decoded screenshot of the app's real QR code (§9).
- Android and iOS builds on physical devices; iOS in general.
- Production: HTTPS and camera permission on the real domain, retention rules for attendance and scan logs, the legal basis for recording minors' attendance.
