# QR tickets, lecture check-in, attendance and cash records

Owner approval: 2 Dec 2026 ("QR-based booking, lecture check-in and attendance refinement"). Built the same day on branch `prototype-and-accounts`, migrations 31 to 34. Nothing is pushed or deployed.

## 0. The specification I was asked to follow

> **Update, 2 Dec 2026:** the owner has since reviewed the original specification against this record and accepted the 150-second ticket validity, the 60-minute check-in window and the 15-minute late threshold for V1. The paragraph below is what I wrote at the time.

The owner's message says "proceed with the previously provided QR booking specification". **No such document exists** in this conversation, the repository, `docs/documents/` or the earlier session transcripts I could read. I worked from the bullet list in the approval message and recorded every design decision below so the owner can compare it with the specification they have in mind and ask for changes. If the specification differs on any point, the points most likely to differ are marked **(decision)**.

## 1. What was built

| Application | What |
|---|---|
| Database (migrations 31 to 34) | Dynamic tickets; check-in by QR or typed code; attendance records and history; scan log; cash receipts; teacher and administrator views; student, teacher and center live signals |
| Student app | **My ticket**: the QR code and the backup code of one lecture, its state, the cash balance; a "My ticket" button on each confirmed lecture in Schedule |
| Center Dashboard | **Check-in**: today's lectures with counts, camera scanner, typed-code fallback, roster, manual marking and correction with a reason, cash receipts |
| Teacher Dashboard | **Attendance**: own lectures by day with counts, roster (name and grade only). **Read-only** (migration 35): teachers cannot record or change attendance |
| Admin Dashboard | **Attendance**: counts, scanner use, corrections, cash recorded by centers, by center and by day, scan log. Monitoring only. Also: agreement label fix, "partly received" payment label |

The booking engine, periods, lecture sessions, roles, Realtime channels and design system are reused. No online payment exists and no real booking was enabled.

## 2. How a ticket works

- **One ticket per lecture occurrence** of a confirmed booking: `(booking, session date, start time)`. A pending, rejected, canceled or expired booking has none. A lecture that is moved or canceled stops having a ticket (the old ticket fails with "lecture not found").
- **The QR text is signed by the server.** `my_ticket` returns `TQ1.<booking>.<date>.<time>.<30-second window>.<22-character signature>`: an HMAC-SHA256 of those fields with a secret in the unreadable table `ticket_keys`. No name, grade, price or phone number is in it. **(decision)** The student app only draws what it is given; it cannot make or check a ticket. The function that creates the text is not callable by clients; only `my_ticket` is, and only for the student's own confirmed booking.
- **It is short-lived.** The app asks again every 20 seconds. The center accepts windows from 2 minutes back to 30 seconds ahead (about two and a half minutes), so a screenshot sent to a friend is useless a few minutes later and cannot be replayed on another lecture (the lecture is inside the signature).
- **Check-in window.** From 60 minutes before the start until the lecture ends. Earlier: "too early" with the opening time. Later: "lecture ended". **(decision)** A check-in more than **15 minutes** after the start is recorded as **late**. **(decision)**
- **Typed code (fallback).** 8 characters from an alphabet without look-alikes (`K7QM-4XPD`), derived from the same secret per minute and per lecture, valid for the current minute and the six before. The staff member picks the lecture first, so a code is checked against one lecture and one student only. Thirty failed tries in ten minutes block that staff member (per member, not per center) until they clear.
- **Duplicates.** A unique record per `(booking, lecture)` makes a second scan a no-op that reports the first check-in time, even if two staff scan at the same instant (tested with real concurrent connections). Every attempt, accepted or refused, is kept in the scan log.
- **Who may scan:** owners and staff of the lecture's center. Not students, teachers, administrators or staff of another center. **Who may record by hand:** the same center members only (teachers are read-only since migration 35), always with a reason (3 characters or more) and from one hour before the lecture. **Administrators cannot record anything** (they monitor). **(decision)**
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

## 10. Owner's verification review (2 Dec 2026, after provisional acceptance)

The owner accepted the QR implementation provisionally and accepted for V1: ticket validity of about 150 seconds, a 60-minute check-in window and a 15-minute late threshold. Fourteen requirements were to be shown, not assumed. Migration 35 and `supabase/tests/qr_verification_test.sql` were written for this; the evidence below is from the **local PostgreSQL** (every migration, every SQL test, the race tests) and the widget tests. **Nothing in this section was run against the hosted project**: the owner asked for hosted real-session checks only after Q1 is approved and completed.

### 10.1 Requirement matrix

| # | Requirement | Result | Evidence and limits |
|---|---|---|---|
| 1 | Student attendance history | **Shown, with a limit** | `my_tickets` returns the student's own lectures with the recorded status (present, late, absent, excused, or none yet); another student's records are not visible (SQL section 1). The student app now lists the latest 10 finished lectures in Schedule, each opening its ticket, which shows the recorded result (widget test). Limits: it is lecture by lecture, with no dedicated history screen or export; history of a booking that was later canceled is not listed (only confirmed bookings are) |
| 2 | Audited corrections | **Fixed and shown** | The attendance history (`attendance_events`: previous and new status, method, actor role, reason, time) shows every step of a five-step correction chain, including a scan after "absent". **Gap found:** teachers' changes and scans after "absent" were not in the audit log, and the event history cannot be read by any client. **Migration 35** writes an audit-log row with actor, role, previous status and the reason for every manual record and every correction, whoever makes it; administrators find it in the audit page (SQL section 2) |
| 3 | Explicit staff confirmation before recording | **Gap found and fixed twice** | A scan used to record at once. Migration 35 first added a preview (`p_record`), but the owner asked whether a direct server call could skip it: **yes, with the default.** Final design: `center_scan_ticket` and `center_verify_ticket_code` take `p_confirm`. **Without it the call can never record**: it runs every check and returns who it is, the class, the status it would record, the cash balance and a **confirmation token**. Recording needs that token: signed with the server secret, bound to the staff member who previewed, the method, the booking and the lecture, valid for 120 seconds. Tested: no token, a garbage or altered token, another ticket's token, **another staff member's token**, a QR token used for a typed code, and an expired token are all refused and logged, and record nothing. A script can still make the two calls in a row: the server cannot make a person look at a screen. The dashboard shows "Confirm check-in" and "Not this student" (SQL section 3; widget tests including offline and expired confirmation) |
| 4 | Per-lecture and monthly payment handling | **Shown** | A payment belongs to a booking, and a booking to one period: a month, a course or a single lecture, each with its own price. A month paid in two instalments shows the same balance on every lecture of that month; a single-lecture booking and next month's booking are separate balances; none of them can be overpaid; attendance and payment never change each other (SQL section 4). Design limit: the monthly fee is not split per lecture |
| 5 | Duplicate cash receipt prevention | **Shown** | One receipt per `(booking, key)`: a retry returns the same receipt, even with a different amount (the amount is not changed); a receipt can never exceed what is due; 8 identical simultaneous requests gave 1 row, and two simultaneous full payments gave 1 (race test) |
| 6 | Wrong-center, wrong-branch, wrong-lecture protection | **Gap found and fixed** | Wrong center was refused before. The scanner was not tied to the lecture on screen, so a ticket of another branch, group or time of the same center was accepted into **its own** lecture. **Migration 35:** the scanner of a lecture passes the lecture; any other ticket is refused as `wrong_lecture`, logged, not recorded, and the answer names the lecture it belongs to (tested for another branch at the same hour, another time, another day and another period). Typed codes were already scoped to one lecture. Limit: staff are scoped to a center, not to a branch; "wrong branch" is prevented by the lecture check, not by a branch permission |
| 7 | Invalidation after cancellations and changes | **Shown with the real functions** | After `cancel_booking_by_center`: no ticket, scan refused, off the roster. After a canceled lecture and after a moved lecture (`center_reschedule_session`): the old ticket no longer exists, the new time works and checks in. A suspended student has no ticket and cannot be checked in (SQL section 7 and 10). Student-side `cancel_booking` is the same status change (the fixture's period had started, where the rules send the student to the center) |
| 8 | No extra seat use | **Shown** | Seats used and the group's availability are identical before and after a check-in, a manual mark and a cash receipt; the booking count did not change (SQL section 8) |
| 9 | Atomic concurrent scans | **Shown** | Real concurrent connections: one QR scanned 8 times at once gave 1 check-in, 7 duplicates, 1 attendance row, 1 history row (re-run on 2 Dec 2026 with migration 35) |
| 10 | Suspended and revoked staff access | **Shown** | A revoked grant and a suspended account lose scanning, typed codes, manual marking, cash, the lecture list and the roster at once, and get access back when the grant is restored or the suspension lifted; the same for teachers (SQL section 10) |
| 11 | Secure manual codes and rate limiting | **Shown** | Code format, one code per lecture and per student, scoped to the lecture, 30 failures in 10 minutes block the member for scans **and** codes, and do not block another member (SQL section 11). Not shown: guessing resistance beyond the 40-bit argument in finding 64 |
| 12 | No offline attendance without the server | **Shown by design and by test** | The dashboard only reads the QR text; recording is a server call. Offline, the screens say "Nothing was recorded", keep the ticket up for another try and never show a success; there is no local queue anywhere. The student's ticket also needs the server (a QR code older than 150 seconds is dropped) |
| 13 | Accurate teacher and admin statistics | **Shown against an independent count** | 25 students with every status: the teacher's per-lecture counts equal a direct count of the same facts; the administrator's totals for a center equal it exactly; per-center and per-day figures add up to the totals; no name, e-mail or phone number in any administrator answer (SQL section 13). Semantics to know: a record stays counted if the booking is canceled afterwards (the student did attend) while "expected" counts confirmed bookings only, so "recorded" can exceed "expected" for that lecture |
| 14 | Secure QR token | **Shown** | 82 characters: a version, the booking reference, date, time, a 30-second window and a 22-character signature; no name, grade, price, e-mail or phone, and the student's own id is not in it. Changing the booking, date, time or signature makes it invalid; clients cannot call the token, code or signature functions or read the secret; the scan log keeps verdicts and references, never the token text. Notes: the booking reference is a random identifier (pseudonymous, not anonymous); the signature check is an ordinary string comparison, which a timing attack cannot use through a database call, and the key is unreadable |

### 10.2 Actual camera scanning, simulated scanning and screenshot decoding

Each way of "scanning" that was used, and what it proves:

| Method | What happened | What it proves | What it does not prove |
|---|---|---|---|
| **Physical camera** (a webcam or a phone reading the screen of another phone) | **Not done.** Owner test Q2 | n/a | n/a |
| **Browser camera pipeline with a synthetic camera device** (2 Dec 2026) | Headless Edge ran the dashboard's own scanner class (`BrowserQrScanner`: `getUserMedia` plus the vendored jsQR) from `apps/center_dashboard/tool/camera_harness.dart`, with a Chrome fake video device playing a video of the ticket QR taken from the emulator screen. The page decoded the 82-character text, **identical** to OpenCV's decode of the same picture | The real browser media path and the real decoder read the app's QR code | A physical lens, lighting, focus, a phone screen's glare, permission prompts on other browsers; it does not sign in or call a server |
| **Screenshot decoding** (2 Dec 2026, emulator) | A screenshot of the student app was decoded with OpenCV (a different decoder from the dashboard's) and the text was sent to the real server function as a center staff member | The app's QR text is accepted by the real server and checks the student in; a repeat is a duplicate | It did not go through the dashboard or any camera |
| **Fake scanner in widget tests** | A test double pushes text into the dashboard | The screens' behavior (confirm, cancel, refusals, offline) | Everything about cameras and decoding |

### 10.3 Further findings (66 to 72)

| # | Finding | Result |
|---|---|---|
| 66 | No explicit staff confirmation before attendance was recorded | **Fixed** (migration 35, dashboard) |
| 67 | The scanner was not bound to the lecture or branch it was opened on | **Fixed** (migration 35, dashboard) |
| 68 | Teachers' corrections, and a ticket scanned after "absent", were not in the audit log; the event history is unreadable by any client | **Fixed** for the audit log (migration 35: actor, role, previous status, reason). The event history stays append-only and unreadable by clients |
| 69 | Finished lectures in the Schedule said "attended or finished", which claimed attendance that nobody had recorded, and had no per-lecture result | **Fixed:** honest wording; each of the latest 10 finished lectures opens its ticket with the recorded result |
| 70 | Deleting a student account deletes the center's cash receipts for that student (cascade) | **Documented, not changed** (provisional; `docs/decisions/attendance-data-retention.md`, question R1) |
| 71 | `teacher_events` (one row per check-in) are never pruned | **Documented, not changed**; to be pruned like `student_events` after the retention decision |
| 72 | Staff permissions are center-wide: no branch-level staff role exists | **Documented**; the lecture-bound scanner covers the check-in; a branch-level role would be a new feature for you to decide on |

### 10.4 Where migration 35 stands

Migration 35 (`20261202000035_confirm_scope_audit.sql`) is applied on the **local** database only (see section 11 for the hosted attempt). It replaces three function signatures (the old ones are dropped because two overloads with defaults would make a two-argument API call ambiguous); the old two-argument calls keep working through the defaults, so `tickets_attendance_test.sql` (Q1) is valid before and after it. **The hosted project is not yet on migration 35**; see section 11.

## 11. Final verification round (2 Dec 2026, after Q1 passed)

The owner reported that Q1 passed on hosted and approved applying migration 35 after a review of its function dependencies and execution privileges, then asked for the final QR verification (12 points).

### 11.1 Changes made before applying (defects found by the review)

| # | Finding | Result |
|---|---|---|
| 73 | **Staff confirmation could be bypassed by a direct server call** (the first design of migration 35 recorded when `p_record` was left at its default) | **Fixed in migration 35 (still local, so it was edited, not stacked):** recording needs a server-validated, short-lived confirmation token from a preview (see section 10.1, requirement 3). The default call now never records. `p_record` no longer exists |
| 74 | **Teachers could still mark and correct attendance** through `teacher_set_attendance` (migration 31) and the Teacher Dashboard | **Fixed:** the owner's rule is read-only unless editing is approved. Migration 35 revokes execute on `teacher_set_attendance` from clients (the function and the `teacher` role value stay for a future approval, which is one grant); the Teacher Dashboard has no Mark control and says attendance is read-only; tests assert a permission error and no button |
| 75 | The confirmation check used a regular expression with a backslash, the kind of character that was corrupted in transit before (finding 56) | The expression is written `[.]` (the migration file contains no backslash at all), so the pasted text cannot change meaning |
| 76 | The unconfirmed-attendance tests (`tickets_attendance_test.sql`, `cash_payments_test.sql`, the race test) recorded in one call | Updated to the two-step flow through a helper; their assertions are otherwise unchanged. `tickets_attendance_test.sql` (which passed on hosted as Q1) is therefore edited: its teacher-marking section now asserts that teachers cannot mark, and its lecture counts changed accordingly (the teacher's "excused" no longer happens) |

### 11.2 Review of migration 35 before applying (read-only, hosted, 2 Dec 2026)

- **Dependencies.** On the hosted project the only objects that reference the three functions that migration 35 drops (`center_scan_ticket(text,text)`, `center_verify_ticket_code(text,text,date,time,text)`, `ticket_check_in(text,uuid,date,time,text,uuid,text)`) are other functions of the same chain: scan and code call check-in, check-in calls `attendance_apply`, `center_set_attendance` calls `attendance_apply`. No view, policy, trigger or default depends on them. All are recreated in the same transaction.
- **Execution privileges today.** The public entry points (`center_scan_ticket`, `center_verify_ticket_code`, `center_set_attendance`, `teacher_set_attendance`) are executable by `authenticated` only; `anon` and PUBLIC have none; `ticket_check_in` and `attendance_apply` are executable by nobody but the owner role. Migration 35 gives the new scan and code signatures the same (`revoke ... from public, anon; grant ... to authenticated`), the new helpers (`ticket_confirm_token`, `ticket_confirm_check`) and `ticket_check_in` none, and removes `authenticated` from `teacher_set_attendance`. All functions keep `security definer` and `search_path ''`.

### 11.3 What happened when applying it

**The connector declined `apply_migration` for migration 35** (the migration drops three functions). As instructed, nothing was retried, split or worked around, and nothing on the hosted project was changed. The owner then applied the file by hand (section 13).

### 11.4 Hosted schema compared with the files (read-only, before migration 35)

Method: `supabase/checks/schema_fingerprint.sql`, the same query on the local database (migrations 1 to 35 from the files) and on hosted, normalized for carriage returns (the SQL editor keeps the files' Windows line endings in function bodies) and for Supabase's default `service_role` grant.

| Kind | Local | Hosted | Result |
|---|---|---|---|
| Constraints (270), indexes (99), policies (47), triggers (51) | identical fingerprints | | **Identical** |
| Table privileges (46 tables) | | | **Identical** (after ignoring Supabase's default `service_role` grant) |
| Columns (409) | | | **Identical except** `ticket_keys.secret`'s default, which hosted shows without the `extensions.` prefix (known and harmless) |
| Functions | 218 | 216 | **The 210 functions other than migration 35's eight are identical** (body, security definer, privileges, settings). The other eight differ **exactly as expected**: hosted has the old versions; local has the new ones and two new helpers |

After migration 35 is applied, rerun the fingerprint: every kind must match except the `ticket_keys` default. The expected values from the local database are: function `6641b6f725b50b4a2a66ca33801a194c` (218), constraint `baed9830bdf959f6e0563ff2c3fb0939`, index `f6a983c74afc79e4890f2409ea509333`, policy `c868450ca3c7612ccffb242d0d1be373`, trigger `563229b616049cc9d16eb77a6e51d0f1`, table-privileges `42d1b4a4a786396a27d77d92ac1d2d27`. And per function (`md5` of the body without carriage returns): `center_scan_ticket` `98f7a3edf7235e518b569b5aa6f6f4f5`, `center_verify_ticket_code` `5a39ad87f2701877fc8da6e863c27b48`, `ticket_check_in` `c28f9c72b326fa290a0d087aba2ebcca`, `ticket_confirm_check` `36d86fcae94f0664c4f715c912bee136`, `ticket_confirm_token` `b50a948404eb40708a8146ccd25e9563`, `attendance_apply` `4446ed28db3d77bc3c0758a07af49f62`, `center_set_attendance` `db3f695b38a1bb5c203aab17b0512814`, `teacher_set_attendance` unchanged `e9d6d093d654d0aa95ef5e253246e41a` but with privileges `{postgres=X/postgres}`.

### 11.5 What was verified locally in this round

Local PostgreSQL, every migration (1 to 35) and every SQL test: ALL OK, including `qr_verification_test.sql` with the bypass attempts of finding 73 and the teacher read-only assertions, and the updated `tickets_attendance_test.sql`, `cash_payments_test.sql` and `attendance_views_test.sql`. Race tests (one QR scanned 8 times at once with one confirmation; receipts) passed. Center Dashboard 56 tests, Teacher Dashboard 28, Admin Dashboard unchanged, student app unchanged since its last full run.

### 11.6 Not done in this round, and why

| Owner's item | Status |
|---|---|
| 1. Apply and record migration 35 | **Blocked: the connector declined it.** Owner action: Q1b |
| 2. Verify the hosted schema against all 35 migrations | **Done for migrations 1 to 34** (11.4); the check for 35 is a rerun after Q1b |
| 3. Run the two SQL tests on hosted | **Not run**: they need migration 35 (the edited `tickets_attendance_test.sql` and `qr_verification_test.sql` call the new signatures); the earlier files passed on hosted before this change |
| 4. Remaining hosted real-session checks | **Not run**: they exercise the new functions, so they follow Q1b. No account was created |
| 5. The whole workflow across the four applications on hosted | **Not run** for the same reason. On the local database and the emulator it was run before this round (student app, scan through the real function, ticket flips) |
| 6. Attendance, receipts, duplicate protection, seat capacity consistency | **Shown locally** (SQL section 4, 5, 8; race tests). Hosted: after Q1b |
| 7. Confirmation cannot be bypassed | **Fixed and tested locally** (finding 73) |
| 8. Teacher read-only | **Done** (finding 74) |
| 9. Teacher signals in the maintenance job | **Reviewed**, recommendation and exact change in `docs/operations/maintenance-jobs.md`; **not applied** (needs the owner's approval and the retention decision) |
| 10. Financial record retention | **Documented** (`attendance-data-retention.md` section 6); account deletion and retention untouched |
| 11. Physical camera test | **Instructions written**: `docs/testing/qr-physical-camera-test.md` |
| 12. Checklist Q and local commit | **Done** |

## 13. Hosted verification after migration 35 (2 Dec 2026)

The owner applied the final migration 35 to the hosted development project by hand (the connector had declined it) and asked for the remaining verification. **Nothing in this section touched the owner's account, created an administrator, changed data retention or account deletion, or enabled real bookings.**

### 13.1 Migration 35 against the file, and the history

- **Verified:** the hosted schema fingerprint (`supabase/checks/schema_fingerprint.sql`) now equals the local database built from migrations 1 to 35 for every kind: functions (218, `6641b6f725b50b4a2a66ca33801a194c`), constraints, indexes, policies, triggers and table privileges. Columns match except the known `ticket_keys.secret` default display. Each of the eight functions migration 35 touches has the same body hash, the same `security definer` and `search_path` setting and the same privileges as the local file: the two scan entry points, `center_set_attendance` executable by `authenticated` only; `teacher_set_attendance`, `ticket_check_in`, `ticket_confirm_token`, `ticket_confirm_check` and `attendance_apply` executable by nobody but the owner role.
- **Recorded:** `20261202000035 confirm_scope_audit` was added to `supabase_migrations.schema_migrations` with an insert of the version and name only; the migration was not executed again.

### 13.2 SQL tests on hosted (rolled back, run through the connector)

| Test | Result |
|---|---|
| `cash_payments_test.sql` (two-step scan helper) | **Passed**, nothing left behind |
| `qr_verification_test.sql` (all 14 requirements, the bypass attempts, teachers read-only) | **Passed**, nothing left behind. The file was first made free of backslashes (`[.]`, `left()`) so the run could not be altered in transit; the same file passes locally |
| `attendance_views_test.sql` (teacher read-only assertion) | **Passed**, nothing left behind |
| `tickets_attendance_test.sql` (updated: two-step scan, teachers read-only) | **Not run: the connector declined it a second time** (it contains a `delete from auth.users` to test account deletion). Not retried or split. **Owner action Q1d:** run the file in the SQL editor |

(The hosted runs scope the administrator figures to the test's own center, so existing hosted rows cannot change the totals.)

### 13.3 Real authenticated sessions on hosted (fictional data)

Eight disposable accounts were created with the public sign-up endpoint (owner, staff, other-center staff, two teachers, three students; **none is an administrator**; the password and tokens stay in the git-ignored `env/`) and a synthetic, draft, demo-flagged fixture (two centers, one with two branches, three groups, one lecture at the same hour in each branch, bookings). The main run made 51 checks through the REST endpoints the apps use, with real sign-ins (plus the access phases below):

| Area | Result |
|---|---|
| Student's ticket | Open ticket with a QR text and a typed code; the QR text has no personal data (references and a signature only); another student gets `not_found`; a visitor, and a student calling the token, code or confirmation makers or reading the secret or scan log, are denied |
| Who may scan | Student, teacher, a visitor, and staff of another center are refused; another center's staff for their own center get `wrong_center` with no student detail |
| **Wrong center / branch / lecture** | A ticket of another center: `wrong_center`; a ticket of the other **branch** at the same hour, and a ticket for another time: `wrong_lecture`, naming "Branch Two"; nothing recorded |
| **Two-step confirmation** | A call without a confirmation only previews (who, what, a confirmation token) and records nothing; garbage, empty, forged-expiry, another ticket's, **another staff member's**, altered-signature and altered-expiry confirmations are refused (`confirmation_invalid`) and record nothing; a QR confirmation cannot confirm a typed code; the right staff member's confirmation records the check-in |
| **Replay and expiry** | Replaying the same confirmation (and the same QR text) is `already_checked_in`, never a second record; a confirmation older than two minutes is `confirmation_expired` and records nothing; a fresh preview then confirmation still works |
| **Teachers read-only** | The teacher sees the lecture with live counts and a roster with names and grades and no payment data; `teacher_set_attendance` is **permission denied**; the teacher cannot write or read the attendance table directly; another teacher cannot read this teacher's lectures; no check-in lines in the teacher's notification list, while the live signal exists |
| **Duplicates** | 8 simultaneous confirmed scans of one ticket: **1 check-in, 7 duplicates, 1 record**. The same cash receipt sent 8 times at once: **one receipt**. A receipt above what is due is refused; two simultaneous full payments of a 200.00 lecture: one recorded, one `exceeds_due`; staff cannot cancel a receipt (owner only) |
| **Seat capacity** | `group_availability` identical before and after check-ins and receipts |
| Audit | The owner's manual correction is in the audit log with its reason and the previous status; staff and students cannot read the audit log; a correction without a reason is refused; the student's history shows the corrected status |
| Direct writes | Staff cannot patch attendance or insert or delete receipts through the API |
| **Revoked and suspended access** | With the staff and teacher grants revoked: scanning, typed codes, marking, cash, the lecture list and the roster all returned `not_found` for staff, and the teacher's lectures and roster too; restored when the grants were set active again. The same for suspended accounts (suspension rows, then lifted), and a suspended student has no ticket |

**49 of the 51 checks passed in the main run; the 2 that failed were faults in my script, not in the server**: the first run had two further script faults (QR text that had expired because the run is slow) that were fixed and the run repeated; in the repeated run one check guessed the student's display name wrongly and one replayed a QR text that a checked-in student's app correctly no longer shows. A separate run with one QR text then confirmed the preview, confirmation and replay behaviour (5 of 5), and the revoked, suspended, student-suspended and restored phases passed (4 of 4). The main run was not repeated afterwards because it changes data. Tooling: `tool/hosted_qr_checks/`.

### 13.4 The four applications, honestly

| Application | What was verified on hosted | What was not |
|---|---|---|
| Student app | The same calls the app makes (`my_ticket`, `my_tickets`, its own `attendance_records`, `payment_records`, `student_events`) with a real student session | The app's screens against hosted (it worked on the emulator against the local API in the first round); owner test Q3 |
| Center Dashboard | The same calls (preview, confirm, wrong lecture, typed code, manual marking, cash, lecture list, audit) with real owner and staff sessions, and the center's Realtime subscription | The dashboard in a browser against hosted; the physical camera (Q2) |
| Teacher Dashboard | The same calls (sessions, roster, notifications) with real teacher sessions, read-only, and the teacher's Realtime subscription | The dashboard in a browser against hosted (Q4) |
| Admin Dashboard | `admin_attendance_overview` and the scan log are exercised by the SQL tests at two-step verification, including the exact figures | **Not run with a real session**: it needs an administrator account at two-step verification, and no administrator account may be created or used. Owner test Q5 |
| **Live sync** | **Real Realtime subscriptions on hosted:** the student's, the teacher's and the center's sessions each heard one check-in as it was confirmed: about **0.9 seconds** after the confirmation was sent (student 878 ms, teacher 849 ms, center 879 ms); the student's ticket then read "checked in" | The Admin Dashboard polls every 15 seconds by design |

### 13.5 Cleanup signals: a proposal, not activated

`supabase/proposed/20261202000036_prune_attendance_recorded_signals.sql` (outside `migrations/`, so it cannot be applied by accident) extends the daily `prune_signals_batch` to `attendance_recorded` teacher events older than 14 days, within the same batch limit, and leaves every other teacher event alone. Tested locally (`prune_attendance_signals_test.sql`, and the existing `maintenance_jobs_test.sql` still passes with it); **nothing was applied to hosted and the cron job is unchanged.** Review and approval request: `docs/operations/maintenance-jobs.md`.

### 13.6 What remains

The updated tickets test on hosted (Q1d); the physical camera (Q2); the three dashboards and the student app in real UIs against hosted (Q3 to Q5, including the Admin Dashboard with the owner's own account); the retention and privacy decisions. The eight disposable accounts and the `rh-` fixture remain on the development project (draft and demo-flagged); removing accounts needs the owner's approval.

## 14. Not verified (be explicit)

- The tickets SQL test on the hosted project (Q1, owner), and then every real-session hosted check (the dashboards in a browser with the owner's and the dedicated development accounts, the teacher, center and administrator views against hosted data), which the owner asked to run only after Q1.
- A physical camera reading a ticket (Q2); see §10.2 for what the synthetic-camera and screenshot runs do and do not show.
- Migration 35 on the hosted project (§10.4).
- Android and iOS builds on physical devices; iOS in general.
- Production: HTTPS and camera permission on the real domain, retention rules (`attendance-data-retention.md`), the legal basis for recording minors' attendance.
