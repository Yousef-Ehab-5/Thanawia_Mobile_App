# Manual verification checklist (single list of what only the owner can do)

Updated: 25 Nov 2026 (owner's confirmations recorded the same day). **The owner said the Supabase setup and manual verification are complete, but did not list individual results, so no individual test below is marked as passed.** Nothing below is claimed as passed unless a row says so. Tick a line only after you have run it and seen the result; send me the output of any line that fails. These items never block unrelated local development.

## A. Hosted Supabase checks (accounts, migrations 1 to 3)

| # | Check | Where | Expected | Result |
|---|---|---|---|---|
| T1 | Run `supabase/tests/accounts_test.sql` again (after migration 3) | SQL editor | notice "tests passed" | tests passed |
| T2 | Run `supabase/tests/accounts_hardening_test.sql` (never run) | SQL editor | notice "hardening tests passed" | passed |
| T3 | Run `supabase/checks/hosted_state_check.sql` (read-only) | SQL editor | every row `ok` (rows 100 and 101 are information) | DONE |
| T4 | Open an account created **before** migration 3: User Metadata | Dashboard → Authentication → Users | no names, date of birth or study ids; `student_profiles` row still present | DONE |
| T5 | In the app: sign out, sign in, change the area in Profile, restart the app | Emulator | still signed in; new area kept and visible in `student_profiles` | DONE |
| T6 | In the app: sign in with a wrong password | Emulator | "Wrong email or password." | DONE |

Checked by Claude on 25 Nov 2026 (read-only requests with the publishable key, not a replacement for T1 to T6): the reference tables return 3, 2, 3, 8 and 13 rows to an anonymous caller, and `student_profiles` is refused to an anonymous caller ("permission denied").

## A2. App checks that need a real account or a real email (hosted project, Android emulator or phone)

Run after D1 (redirect URL) and, for the last two rows, after M4. Build with `flutter run --dart-define-from-file=env/supabase.json`.

| # | Check | Expected | Result |
|---|---|---|---|
| A1 | Sign in, close the app completely, open it again | Still signed in (the session is read from the secure store) | pending |
| A2 | While signed in, look at the app's files (`adb shell run-as com.example.thanawia ls shared_prefs`) | No file containing a Supabase session (`sb-...-auth-token`) | pending |
| A3 | Sign in, then Forgot your password, use the link from the email **on the same phone** | The new-password screen opens; the app does not show Home until a new password is saved | pending |
| A4 | Open the same reset link a second time | "That link could not be used..." message | pending |
| A5 | With Confirm email still OFF: sign up with an address that already exists | Clear "already exists" message (development behaviour) | pending |
| A6 | After M4 only: Profile → Delete account, wrong password, then the right one | "That password is not right."; then the account is deleted and Sign in opens; signing in with it fails; the row is gone from `student_profiles` | pending |

Already seen by Claude on 25 Nov 2026 (Android emulator, hosted-mode build, no account used): the app starts with the secure-storage build, and a bogus `thanawia://auth-callback?code=...` link opened by the system reaches the app and shows "That link could not be used..." (screenshot `D:\Thanawia_reviewuth-completion-link-cannot-be-used.png`, outside the repository).

## B. Migrations for the authentication completion phase (applied only by you, in the SQL editor, one file at a time)

| # | File | When | Notes |
|---|---|---|---|
| M4 | `supabase/migrations/20261125000004_delete_my_account.sql` | **Applied (owner-confirmed 25 Nov 2026)**; its test `delete_account_test.sql` result was not itemised, so it stays pending | Adds `delete_my_account()`. Rollback: `supabase/rollbacks/20261125000004_rollback.sql`. Test: `supabase/tests/delete_account_test.sql` (rolled back by itself) |

## C. Dashboard settings (Supabase project; record the old value before changing)

| # | Setting | Value | Needed for |
|---|---|---|---|
| D1 | Authentication → URL Configuration → Redirect URLs | add `thanawia://auth-callback` | Confirmation and reset links in development. **Done (owner-confirmed 25 Nov 2026)** |
| D2 | Authentication → Email templates | paste the files in `supabase/email-templates/` | Thanawia wording for confirmation and reset emails. **Deferred (owner, 25 Nov 2026): with the Resend and domain setup** |
| D3 | Authentication → Sign In / Providers → Email → Minimum password length | 8 | Matches the app |
| D4 | Authentication → Attack Protection | CAPTCHA with Cloudflare Turnstile (needs your Turnstile site key and secret), leaked-password protection if the plan allows | Production |
| D5 | Authentication → Rate Limits | review sign-up, sign-in, token-refresh and email limits | Production |
| D6 | Authentication → Email → Confirm email | **keep OFF for development; turn ON only together with custom SMTP** (see E) | Production |

## D. Local test environment (decision A2)

| # | Action | Notes |
|---|---|---|
| L1 | Install WSL2 (`wsl --install` in an administrator PowerShell, then restart) | Not installed today |
| L2 | Install Docker Desktop (WSL2 backend) | Free for personal and small-company use; read the license terms |
| L3 | Install the Supabase CLI (release binary or a Windows package manager; not `npm install -g`) | Then `supabase start` in the project folder runs the local stack used by the integration tests (`docs/decisions/auth-completion-plan.md` §2) |

Until L1 to L3 are done, the Supabase integration tests are written and ready but are **skipped**, and the Demo implementation runs the same contract in `flutter test`.

## F. Real Education Catalog (hosted project, all in the SQL editor; one file at a time)

Do these in order when you want the app to read the catalog from the hosted project. Nothing here deletes real data; step F3 deletes only synthetic rows (`is_demo`).

| # | Action | Where | Expected | Result |
|---|---|---|---|---|
| F1 | Run `supabase/migrations/20261125000005_education_catalog.sql` (creates the catalog tables, security rules, the photo buckets) | SQL editor | "Success. No rows returned" | applied by the owner (26 Nov, 13:24 UTC, from the logs) |
| F2 | Run `supabase/tests/catalog_test.sql` (rolls itself back) | SQL editor | notice "catalog tests passed" | not run by Claude on hosted (run by the owner on 26 Nov; result not in the logs) |
| F3 | Run `supabase/seed/dev_demo_catalog.sql` (synthetic development teachers, centers and offerings, all `is_demo = true`; safe to repeat). **Development project only. Never on a production database.** | SQL editor | "Success" | **done by Claude, 26 Nov 2026** (inserts only, the table was verified empty first): 3 centers, 5 branches, 7 teachers, 8 assignments, 13 offerings, 20 grade links, 15 slots; 0 non-demo rows |
| F4 | Run `supabase/checks/hosted_state_check.sql` again, and in *Table Editor* open `teachers`, `centers`, `offerings`: rows are there and flagged `is_demo` | Dashboard | `ok` rows; 7 teachers, 3 centers, 13 offerings | verified by Claude with SQL (counts above) |
| F5 | Check *Storage*: buckets `teacher-photos` and `center-photos` exist and are **public** | Dashboard | two public buckets | verified by Claude with SQL: both public, 2 MB, images only |
| F6 | Optional, to see real photographs: upload a JPEG/PNG under 2 MB into `teacher-photos` named `<teacher id>/portrait.jpg` (for example `demo-teacher-omar-nabil/portrait.jpg`), then set that teacher's `photo_path` to `demo-teacher-omar-nabil/portrait.jpg`. Use a picture you have the right to use; do not upload real people's photos as demo teachers | Dashboard | the photograph shows in the app; the illustration shows if it cannot load | pending |
| F7 | In the app (built with `env/supabase.json`): Home, Explore and a teacher profile show the same records as the table editor; turn the phone's network off and reopen: "You're offline" with Try again | Emulator | as described | **passed, 26 Nov 2026** (Claude, emulator, hosted project): Home, Explore, search, filters, teacher and center profiles; offline shows the offline state and recovers with Try again |

To remove the synthetic data later: `supabase/seed/remove_dev_demo_catalog.sql` (deletes only `is_demo` rows). Undo the whole migration (development only, destructive): `supabase/rollbacks/20261125000005_rollback.sql`.

## G. Registration and booking on the server (hosted development project; SQL editor, in order)

**Nothing here enables a real booking.** Real (non-demo) groups stay closed until a written center agreement exists and D1 is decided; the migration enforces that.

| # | Action | Expected | Result |
|---|---|---|---|
| G1 | After section F: run `supabase/migrations/20261126000006_registration_booking.sql` | "Success. No rows returned" | applied by the owner (26 Nov, 13:24 UTC) |
| G2 | Run `supabase/tests/registration_booking_test.sql` and `supabase/tests/delete_account_test.sql` again (both roll back) | notices "registration and booking tests passed" and "delete account tests passed" | **passed on hosted, 26 Nov 2026** (Claude via MCP, rolled back, no test data left): registration and booking test, delete account test |
| G3 | Optional, development only: run `supabase/seed/dev_demo_booking.sql` (demo policies, demo group settings, one demo period per in-person demo group for next month; safe to repeat) | "Success"; *Table Editor → booking_periods* shows demo periods | **done by Claude, 26 Nov 2026**: 3 policies, 10 group settings (no real group open), 10 December 2026 periods, 54 sessions |

The race tests need two simultaneous connections and run on the local PostgreSQL only (`supabase/local-postgres/concurrency_test.py`); they are not for the hosted project.

## H. End-to-end registration, booking and Schedule (hosted development project; after G, in order)

**Still no real booking.** Migration 7 adds the registration workflow (versions, corrections, retries, idempotent submission, the server clock used by every expiry check) and recreates the student and center functions with it. Real groups stay closed. Everything below was verified on the local PostgreSQL first (see "Tests run locally" below); none of it has been run on the hosted project.

| # | Action | Expected | Result |
|---|---|---|---|
| H1 | After G1 to G3: run `supabase/migrations/20261126000007_registration_workflow.sql` | "Success. No rows returned" | applied by the owner (26 Nov, 13:25 UTC); a second run at 13:44 stopped at its first statement and changed nothing. Function bodies verified identical to the repository |
| H2 | Run `supabase/tests/registration_booking_test.sql` again (updated for the new function signatures; rolls back) | notice "registration and booking tests passed" | **passed on hosted, 26 Nov 2026** (Claude via MCP, rolled back) |
| H3 | Run `supabase/tests/delete_account_test.sql` again (rolls back) | notice "delete account tests passed" | **passed on hosted, 26 Nov 2026** (Claude via MCP, rolled back) |
| H4 | Optional, development only, **demo centers only**: make your own test account an operator of the fictional demo centers so you can approve in the app's Center staff console. In the SQL editor, replace `YOUR-ACCOUNT-ID` with your id from *Authentication → Users*: `insert into public.role_grants (account_id, role, center_id) select 'YOUR-ACCOUNT-ID', 'center_owner', c.id from public.centers c where c.is_demo;` | "Success. 3 rows" (one per demo center). Never run it for a real center | **done for a disposable development account only** (`thanawia.dev.operator1@example.com`, demo centers only); the owner's account has no grant |
| H5 | Build against the hosted project with the server functions: `flutter run --dart-define-from-file=env/supabase.json --dart-define=BOOKING_SOURCE=server` and sign in with that account | the debug log prints "Registration and booking: database functions (BOOKING_SOURCE=server)."; the banners read "Test: … development database … fictional centers" | **passed, 26 Nov 2026** (Claude, emulator) |
| H6 | In the app: open a demo teacher → Book a class → a group → a period → Review booking → "Register at … first" → fill in and send → Profile → Prototype tools → Center staff console → Confirm → back to the review → Request this booking → console → Confirm → Schedule tab shows the sessions → open the booking → Cancel booking → confirm | each step as described; after the cancel, the period shows its seats back (for example 10 again) | **passed, 26 Nov 2026** (Claude, emulator, two disposable accounts: student and operator); seats 10 → 9 → 10 confirmed in the database |
| H7 | Optional: remove your operator grant afterwards: `delete from public.role_grants where account_id = 'YOUR-ACCOUNT-ID' and center_id in (select id from public.centers where is_demo);` | "Success" | pending |

Hosted state after 26 Nov 2026 (Claude, via the Supabase MCP connector, development project only): schema compared item by item with a local database built from the migrations (columns, constraints, indexes, policies, triggers, RLS, grants and function bodies: identical); migration history recorded for versions 1 to 8 without rerunning any; migration 8 (`20261126000008_reference_table_privileges.sql`) applied; both seeds loaded; development accounts `thanawia.dev.student1@example.com` and `thanawia.dev.operator1@example.com` (passwords kept outside the repository; disposable; delete them whenever you like from *Authentication → Users*).

Tests run locally (26 Nov 2026, local PostgreSQL 17.2 + PostgREST 12.2.3 on this computer, **not hosted**): all five SQL test files, the race tests, the shared registration and booking contract against the Supabase repositories (34 tests), the student isolation tests (4), and the emulator journey of H6 against the local database (screenshots in the milestone report).

## I. A physical Android phone (development build against the hosted development project)

The build is `D:\Thanawia_review\apk\thanawia-dev-hosted-profile.apk` (a *profile* build: release speed, development project, `BOOKING_SOURCE=server`; only the publishable key is inside). It is not a store build and must not be shared outside testing.

| # | Action | Expected | Result |
|---|---|---|---|
| I1 | Copy the APK to the phone (USB or a private cloud folder), open it and allow "Install unknown apps" for that one source when Android asks | the app installs as "thanawia" | pending |
| I2 | Create your own test account in the app (fictional names; a real email you control is not needed while email confirmation is off) | Home lists the demo teachers and centers of your area | pending |
| I3 | Walk the journey of H6 on the phone; for the center approval sign in with the operator test account (`thanawia.dev.operator1@example.com`; its password is in Claude's temporary scratchpad only, or reset it in *Authentication → Users*) | as H6 | pending |
| I4 | Turn on TalkBack (Settings → Accessibility) and move through Home, a teacher, the booking review and the Schedule with swipes | every item is read with a clear label; detail rows are read as "label, value" | pending |
| I5 | Settings → Display → Font size at the largest: open Home, Explore, the booking review and the Schedule | nothing cut off or overlapping | pending |

## J. Center Dashboard (Flutter Web) against the hosted development project

Verified by Claude on 27 Nov 2026 (headless Edge driven over the DevTools protocol, student app on the emulator, both on the hosted development project): the operator test account signs in and sees its three demo centers; a booking the student requests on the phone appears under Booking requests (Horizon Learning Center) with its period, hold and registration status; **Accept** confirms it (server: `confirmed`, payment `not_applicable`, seats 10 -> 9) and the student's Schedule shows the sessions; a second request **rejected with a reason** shows "Not approved" with that reason on the phone and its seat returns (10). Screenshots: `D:\Thanawia_review\center_dashboard\`.

| # | Action | Expected | Result |
|---|---|---|---|
| J1 | Run it yourself: in `apps/center_dashboard`, `flutter run -d chrome --dart-define-from-file=../../env/supabase.json` and sign in with the operator test account | the dashboard opens on Overview | pending |
| J2 | Sign in with your own account (no center grant) | "No center access", no center data | pending |

## K. Center management (Phase 4) on the hosted development project

**State on 28 Nov 2026: done.** You applied migrations 9 and 10 in the SQL editor (27/28 Nov). Claude then, through the Supabase connector on the development project only:

- compared the hosted schema with a local database built from migrations 1 to 13, item by item: columns, constraints, indexes, policies, triggers, RLS, table and function privileges and all 58 function bodies are identical (function bodies compared with whitespace normalized: the copies you pasted have Windows line endings). Migrations 11 to 13 ran before 9 and 10 without conflict: `center_report` is still the version of migration 13, and 9 and 10 change no data when they run (their `delete` and `update` statements are inside function bodies);
- recorded versions 9 and 10 in the migration history (not run again);
- applied migration 14 (`20261128000014_staff_invitations.sql`, staff invitations, findings 19 and 20), compared it the same way (identical) and recorded it;
- ran on hosted, each rolled back with no test rows left: `center_management_test.sql`, `center_team_test.sql`, `staff_invitations_test.sql`, `delete_account_test.sql`, `registration_booking_test.sql` (all passed; `center_report_test.sql` passed on 27 Nov). Accounts (3), bookings and registrations were unchanged by the tests.

| # | Action | Expected | Result |
|---|---|---|---|
| K1 | Migration 9 | applied | **done by you**; recorded by Claude, 28 Nov 2026 |
| K2 | Migration 10 | applied | **done by you**; recorded by Claude, 28 Nov 2026 |
| K2b | Migrations 11, 12, 13 and 14 | applied | **done by Claude** (11 to 13 on 27 Nov, 14 on 28 Nov) |
| K3 | Hosted SQL tests | all pass | **passed, 28 Nov 2026** (Claude, rolled back) |
| K4 | Second operator, browser isolation, journeys | as below | **passed, 28 Nov 2026** (Claude) |
| K5 | Optional: delete the disposable account `thanawia.dev.operator2@example.com` (*Authentication → Users*) when you no longer need it | its staff grant and invitation go with it | pending (your choice) |

**Browser and emulator checks, 28 Nov 2026** (headless Edge on the dashboard built against the hosted project; the student app on the Android emulator against the same project; screenshots in `D:\Thanawia_review\center_dashboard\phase4f\`):

- **Invitation:** operator 1 (owner of the three demo centers) invited `thanawia.dev.operator2@example.com` (a new disposable account made through the normal sign-up) from Staff; the code was shown once; the account, with no center, saw "No center access", a wrong code was refused with the single "can't be used" message, the real code made it **staff of Horizon only** (no center switch; Staff and Center profile not shown). Using the code again: refused.
- **Cross-center isolation from the browser** (operator 2's own session calling the API directly, as a browser console could): 22 of 22 checks passed: reports, registration decisions, class status, weekly times, periods, lecture changes and new classes at Nile or Delta all answer "not found"; at Horizon, staff cannot invite, edit branches or the profile, or list members or invitations; the withdrawn direct-add function, writing a grant and reading the invitations table are refused (403); the audit log is empty for staff; only Horizon's registrations and bookings are visible.
- **Every page** loads on hosted as the owner (12 pages; screenshots `pages\01` to `12`, one at phone width).
- **Class journey** (Horizon, fictional): new class "English · Mariam Adel · Phase 4F test group" saved as a draft; edited (name, EGP 175); listing it without weekly times refused; weekly time Friday 10:00–11:30; listed; bookings opened; period "December 2026 (Phase 4F)" with 3 seats made 4 Friday lectures.
- **Student app:** the new price shows on Home ("from 175"), the group and period appear on the teacher's page; the student requested the period; it reached Booking requests **3.2 seconds later without a refresh** (Realtime); accepted; seat quota 0 refused ("cannot be lower than the seats already taken (1)"), 2 saved (1 seat left on the server and in the dashboard); 11 Dec moved to 12:00–13:30 and 18 Dec canceled, each with a reason: the student's Schedule shows Fri 11 Dec 12:00–1:30 PM, no 18 Dec, and 25 Dec; Notifications shows "Lecture moved" and "Lecture canceled" with the reasons, and "Booking confirmed".
- **Teachers and branches:** ending a teacher with listed classes refused; a request for a demo teacher of another center became "Waiting for the teacher" and was withdrawn; archiving a branch with listed classes refused.
- **Center profile:** a synthetic gradient image uploaded as the cover and a new description saved; the server shows the file in Horizon's own folder.

**Development data left on purpose** (all fictional demo centers): the listed class "Phase 4F test group (edited)" with its December period and the development student's confirmed booking; Horizon's new description and cover; the ended request for Heba Tarek; operator 2's staff grant at Horizon and its accepted invitation. Archive the class or delete the accounts whenever you like.

## L. Teacher Dashboard (Phase 5) on the hosted development project

**State on 28 Nov 2026: built and verified by Claude.** Migration 15 (`20261128000015_teacher_dashboard.sql`) applied through the connector, compared item by item with a local database built from migrations 1 to 15 (identical, including all 78 functions and 15 triggers) and recorded in the migration history; `teacher_dashboard_test.sql` **passed on hosted** (rolled back). Two disposable development teacher accounts were made through the normal sign-up and linked to fictional demo teachers with `supabase/dev/grant_dev_teacher.sql`: `thanawia.dev.teacher1@example.com` (Mariam Adel) and `thanawia.dev.teacher2@example.com` (Heba Tarek); passwords are only in Claude's temporary scratchpad.

**Three-application journey, all on hosted** (Center Dashboard and Teacher Dashboard in two headless browsers, student app on the Android emulator; screenshots in `D:\Thanawia_review\teacher_dashboard\`):

1. The center (operator 1, Horizon) asked for Heba Tarek; the request appeared in the Teacher Dashboard's Invitations **4.3 s later without a refresh**.
2. The teacher accepted (confirmation dialog); the server shows the assignment active.
3. The center created "Arabic · Heba Tarek · Phase 5F group" (Thursday 10:00–11:30, listed, taking bookings, period "December 2026 (Phase 5F)", 3 seats); it appeared in the teacher's My classes.
4. The student found it on Heba's profile (now at two centers) and requested the period; the center accepted it.
5. The student's Schedule showed Thu 3 Dec; the teacher's roster showed the student **1.1 s** after the acceptance (name, grade, confirmation date only).
6. The center moved the 10 Dec lecture to 12:00–13:30 with a reason: the teacher's week view showed it moved with the reason, the teacher's notifications listed it, and the student's Schedule showed 12:00–1:30 PM after a pull to refresh.
7. The student canceled the booking: the teacher's roster emptied **2.1 s** later; seats were back to 3 of 3 on the server, in the Teacher Dashboard and in the Center Dashboard.
8. The teacher saved a biography and a synthetic photo; the student app showed both on Heba's profile; the file is in the teacher's own folder and the change is audited.

**Cross-teacher isolation from the browser** (each teacher's own signed-in session calling the API directly): **18 of 18 checks passed in both directions**: every teacher function for the other teacher answers "not found", a roster of a class that is not theirs is refused, booking decisions and booking settings are refused, writing a role grant or their own teacher record is refused (403), bookings and registrations read as empty, only the account's own student profile is readable, the other teacher's events are invisible, and their own events hold no student data. A student account signing in sees "No teacher access".

| # | Action | Expected | Result |
|---|---|---|---|
| L1 | Run it yourself: in `apps/teacher_dashboard`, `flutter run -d chrome --dart-define-from-file=../../env/supabase.json`, sign in with a development teacher account | the dashboard opens on Overview | pending |
| L2 | Optional, for "Forgot password?": add the dashboard's address (for example `http://localhost:8090`) under *Authentication → URL Configuration → Redirect URLs* | reset links open the dashboard | pending (your choice) |
| L3 | Optional: delete the disposable accounts `thanawia.dev.teacher1@example.com` and `thanawia.dev.teacher2@example.com` when no longer needed | their grants go with them | pending (your choice) |

**Development data left on purpose** (fictional demo centers and teachers): Heba Tarek is now assigned to Horizon with the listed class "Phase 5F group" and its December period (the test booking is canceled; its moved lecture of 10 Dec stays moved); Heba's new biography and photo; the two teacher grants.

## M. Admin Dashboard (Phase 6) on the hosted development project

**State on 28 Nov 2026: built and verified by Claude.** Migrations 16 to 20 (`…000016_admin_foundation` to `…000020_suspended_students`) applied through the connector, compared kind by kind with a local database built from migrations 1 to 20 (identical: 284 columns, 187 constraints, 128 functions, 116 function grants, 66 indexes, 39 policies, 23 triggers, 50 table grants, RLS on all 33 tables) and recorded in the migration history. On hosted (rolled back): `admin_dashboard_test.sql`, `staff_invitations_test.sql` and `teacher_dashboard_test.sql` passed. Security advisors: no new warning class (the two new tables are deliberately closed: RLS on, no policy, no grant).

**Disposable development accounts made through the normal sign-up** (passwords and the authenticator keys only in Claude's scratchpad file `C:\Users\YOUSEF~1\AppData\Local\Temp\claude\e39830ce2298cb46\9445ec0f-2967-4f49-bf26-aa7b1d542681\scratchpad\dev_accounts.json`): `thanawia.dev.admin1@example.com` (first platform owner, made once with `supabase/dev/bootstrap_platform_owner.sql`; two-step verification on), `thanawia.dev.admin2@example.com` (administrator staff, invited and accepted; two-step on), `thanawia.dev.owner3@example.com` (owner of "Phase 6 Demo Center", by invitation), `thanawia.dev.teacher3@example.com` (account of "Phase 6 Demo Teacher", by invitation), `thanawia.dev.student2@example.com` (student, used for the suspension test, reactivated). No personal or student account of yours was given any role.

**Real-session security checks (each account's own token, publishable key): 55 of 57 passed first, then 5 of 5 after the fix.** Anonymous callers cannot execute admin functions; a student, a center owner, center staff and a teacher get "not found" from all 12 admin reads and every change, cannot insert a grant (403) and cannot read invitations or suspensions; the owner at aal1 is refused everywhere (`mfa_required`); staff cannot invite administrators, raise itself, demote or revoke the owner, suspend a center or an account with a role, cancel a booking or change the catalog, nor write grants or the audit log directly; the owner cannot revoke, suspend or demote itself; a revoked administrator's **same live token** is refused at its next call; a suspended account cannot sign in or refresh and signs in again after reactivation. The two first failures (HTTP 500 instead of "banned") led to migration 19; the one-hour token window led to migration 20 (security review, findings 26 and 27).

**Four-application journey, all on hosted** (Admin, Center and Teacher Dashboards in headless browsers, student app on the Android emulator; screenshots in `D:\Thanawia_review\admin_dashboard\` and `…\journey\`; invitation codes masked, captured from the dashboard's own Copy button and never printed):
1. The owner administrator signed in with password and authenticator code. 2. Created the fictional "Phase 6 Demo Center" (demo), verified it and invited owner3 (two earlier codes revoked; the revocation works). 3. owner3 joined in the Center Dashboard ("Phase 6 Demo Center · Owner"). 4. owner3 added and listed "Phase 6 branch". 5. The administrator created the fictional "Phase 6 Demo Teacher" (Chemistry), verified and listed it. 6. Invited teacher3's account. 7. teacher3 linked it in the Teacher Dashboard. 8. The center asked the teacher. 9. The teacher accepted. 10. The center created "Chemistry · Phase 6 Demo Teacher · Phase 6 group" (Saturday 16:00–17:30, listed, taking bookings, period "December 2026 (Phase 6)", 4 lectures, 4 seats). 11. The administrator listed the center; owner3 opened registration for 2026–2027 through its own session (no Center Dashboard screen exists for the policy yet). 12. The student found the center on Home. 13. Sent the annual registration. 14. The center confirmed it. 15. The student requested the period. 16. The center accepted. 17. The student's Schedule showed Sat 5 Dec; the teacher's roster showed the student. 18. The Admin Dashboard showed the booking confirmed, the class at 1 of 4 (3 left) and the registration confirmed. 19. The center moved the 12 Dec lecture to 18:00–19:30 with a reason. 20. The teacher's notifications and the student's Schedule showed the new time. 21. The student canceled. 22. Seats were back to 4 of 4 on the server, in the Center and Admin Dashboards; the teacher's roster emptied; the Admin Dashboard showed "Canceled … by the student".

**Regression (28 Nov 2026):** student app 0 analyzer issues, 1926 tests passed (54 skipped: the REST-tagged ones), REST contract and isolation 38/38 on local PostgreSQL + PostgREST, race tests passed, all 12 SQL suites passed locally; Center Dashboard 33, Teacher Dashboard 23, Admin Dashboard 29, kit 2.

| # | Action | Expected | Result |
|---|---|---|---|
| M1 | Run it yourself: in `apps/admin_dashboard`, `flutter run -d chrome --dart-define-from-file=../../env/supabase.json`; sign in as `thanawia.dev.admin1@example.com` (password and authenticator key from the scratchpad file above: add the key to an authenticator app as "Thanawia Admin") | the Overview opens after the 6-digit code | pending |
| M2 | Optional: add the dashboard's address (for example `http://localhost:8091`) under *Authentication → URL Configuration → Redirect URLs* | password reset links open the dashboard | pending (your choice) |
| M3 | Optional, later: delete the disposable accounts above when no longer needed (they are fictional development accounts) | their grants go with them | pending (your choice) |

**Development data left on purpose** (fictional, `is_demo`): "Phase 6 Demo Center" (listed, verified) with "Phase 6 branch", the class "Phase 6 group" and its December period (booking canceled; the 12 Dec lecture stays moved), its 2026–2027 registration policy and the development student's confirmed registration there; "Phase 6 Demo Teacher" (listed, verified, linked to teacher3); the grants above; three revoked and two accepted invitations; the audit entries. Existing demo centers and teachers show "To verify" (migration 16 added verification with that default; demo records may stay listed).

## N. Phase 7 (catalog, history, policy, live updates, security, performance) on the hosted development project

**State on 29 Nov 2026 (evening): built and verified by Claude; migration 24 applied by the owner and verified; migration 26 applied; migration 27 and its schedule prepared locally only.**

* **Migrations applied through the connector and compared kind by kind with a
  local database built from the same files:** 21 (class classification), 22
  (lifecycle history), 23 (student live updates), 25 (RLS performance). After
  25 the hosted schema is identical to migrations 1 to 23 plus 25: 312
  columns, 206 constraints, 155 functions, 128 function grants, 77 indexes,
  40 policies, 32 triggers, 51 table grants, RLS on all 35 tables. Versions
  21, 22, 23 and 25 recorded.
* **Migration 24, applied by the owner in the SQL editor, verified by Claude:**
  the hosted schema is identical, kind by kind, to a local database built from
  migrations 1 to 25 in file order (315 columns, 208 constraints, 158
  functions, 117 function grants, 79 indexes, 40 policies, 36 triggers, 51
  table grants, RLS on 36 tables), so applying 24 after 25 changed nothing
  else; 24's eight own-row policies and 25's nine set-based member policies
  are all present. Version 24 recorded afterwards (not executed again).
* **Migration 26** (lecture-change policy, performance advisor) applied,
  identical to migrations 1 to 26, recorded. **Migration 27** (maintenance
  jobs) is NOT applied on hosted, by instruction.
* **`security_hardening_test.sql` on hosted (rolled back): passed**, now with
  replay (same and another account) and expired-code checks.
* **Suspension with sessions issued before it (real sessions):** student,
  teacher, center staff and center owner: 42 of 44 checks, the 2 misses being
  the administrator part on `admin2`, whose grants an earlier test had
  revoked; repeated with a new staff administrator `admin7` (aal2): 12 of 12.
  Old tokens read nothing of their own, change nothing, lose every role
  function; new sign-in answers `user_banned`; refresh is refused; the
  student's Realtime subscription opened before the suspension received no
  signal although one was written for it (checked on the server); after
  reactivation everything works again and Realtime delivers again.
* **Advisors after 26:** see security review findings 45 to 47.
* **Regression on hosted:** unauthorized attempts 27 of 27 refused; the Phase
  6 security suite (now re-runnable, staff administrator restored at the end)
  58 of 58; a new four-role pass 13 of 13 (new period, request with retry,
  staff confirmation, Schedule, roster, admin report, lecture move seen by the
  student, the teacher and center staff, cancellation, seats back, history in
  three views, live signals throughout); the three dashboards sign in and show
  their data (screenshots `D:\Thanawia_review\phase7\verify\`).
* **Regression locally:** every SQL suite (16 files) passed; concurrency tests
  passed with the two new maintenance cases; REST contract and isolation tests
  38 of 38. No Dart code changed in this verification, so the Flutter suites of
  the previous run stand (student 1944, Center 39, Teacher 24, Admin 32, kit 5).
* **SQL tests on hosted (rolled back):** `class_classification_test.sql`
  passed; `lifecycle_history_test.sql` passed without its two checks that
  delete an `auth.users` row and disable a trigger (the connector declined
  them; they pass locally); `student_live_updates_test.sql` passed without the
  client-delete check (passes locally).
* **Real Realtime check:** the development student received both signals of a
  demo request and its cancellation (five columns only); a second student
  subscribing with the first student's filter received nothing.
* **Disposable development accounts added** (through the normal sign-up; passwords
  only in the scratchpad file named in M): `thanawia.dev.owner7@example.com`
  (owner of "Phase 7 Demo Center", by invitation), `thanawia.dev.staff7@example.com`
  (staff there, by the owner's invitation), `thanawia.dev.teacher7@example.com`
  (account of "Phase 7 Demo Teacher", by invitation).
* **Journey, 27 of 27 steps, real sessions, the functions the apps call:**
  1 admin creates and verifies a center; 2 owner accepts the invitation; 3
  owner invites staff; 4 staff joins and is refused branches and the policy; 5
  admin creates and verifies a teacher; 6 teacher accepts; 7 the center asks
  the teacher; 8 the teacher accepts; 9 the owner sets the 2026-2027
  registration policy; 10 a class without tracks for Secondary 3 is refused
  (`tracks_required`), the class for Science and Mathematics is saved; 11 times,
  a period of 4 lectures and 5 seats, listed, bookings open; 12 the
  development student (Thanaweya Amma, Secondary 3, Science) sees it and it
  fits; 13 registration sent; 14 staff confirms it; 15 the student sees the
  decision and a live signal; 16 booking requested (pending); 17 staff
  confirms; 18 the Schedule has the lectures and `confirmed_at`; 19 the
  teacher's roster lists the student (name only); 20 the admin report counts
  1 request, 1 confirmation, 1 enrollment; 21 the owner moves a lecture with a
  reason; 22 the student and the teacher both receive it; 23 the student
  cancels; 24 seats back to 5 of 5; 25 the roster is empty; 26 the history is
  requested, confirmed, canceled, with actors per viewer and no account ids
  for the student or the center; 27 the admin report shows the cancellation
  and no active enrollment.
* **Unauthorized attempts, 27 of 27 refused:** another student (booking,
  registration, history, signals, cancel); the student outside their role
  (decide, center and admin histories, direct writes and status changes,
  reading the history table); another center's owner (registration, booking,
  decision, history, class); staff (invite staff, admin report); owner (admin
  action); teachers (decide registrations, another teacher's roster and
  notifications, bookings); administrator at aal1 (`mfa_required`); visitors.
* **Phase 6 security checks re-run:** 57 of 57 passed after migrations 21 to 25.
* **Performance:** measured on the local synthetic workload only (Phase 7F).
* **Screens on hosted** (screenshots in `D:\Thanawia_review\phase7\`, outside
  the repository; no password, token or invitation code visible; the emails
  shown are the fictional development accounts): Center Dashboard: C1
  registration policy cards (this year first), C2 a registration's history, C3
  the policy dialog with "What a change does", C4 a booking's history, C5 the
  class with its classification and "Annual registration: needed before
  booking". Teacher Dashboard: T1 the class "For: Thanaweya Amma ·
  Mathematics, Science · 2026–2027", T2 the "Lecture moved" notification.
  Admin Dashboard: A1 the booking's lifecycle history (requested, confirmed by
  center staff, canceled by the student) and the audited view, A2 legacy
  classes under "Needs classification". Student app (Android emulator, debug
  build, `BOOKING_SOURCE=server`): S0 Home with the matching teacher first, S1b
  notifications (registration confirmed, booking confirmed, lecture moved),
  S1c the booking page with its History card, S2a/S2b Explore with "Classes for
  my studies" (7 teachers), S3 the teacher's class "For: … · Matches your
  studies".
* **Regression (29 Nov 2026, after everything above):** student app 0 analyzer
  issues, 1944 tests passed, 55 skipped (54 need the local REST stack and ran
  separately: 38/38 contract and isolation tests on local PostgreSQL +
  PostgREST; 1 is the benchmark, run on request); Center Dashboard 39, Teacher
  Dashboard 24, Admin Dashboard 32, kit 5, all analyzers clean; every local SQL
  suite (15 files) passed; concurrency tests passed.
* **Defect found while capturing and fixed** (commit `68a1db2`): the Supabase
  Dart client sorts descending by default, so the Center Dashboard showed next
  year's policy first and reversed branches, subjects, grades, areas, classes
  and the teacher search. Every `order()` now states its direction.

| # | Action | Expected | Result |
|---|---|---|---|
| N1 | Review and apply migration 24 on the development project | Claude compares and records it | **done** (owner applied, Claude verified and recorded, 29 Nov 2026) |
| N2 | Apply migration 27 and the schedules on the development project | both jobs run, not overdue | **done** (owner approved, 30 Nov 2026; section O) |
| N3 | Optional, later: delete the disposable Phase 7 accounts (owner7, staff7, teacher7, admin7) | their grants go with them | pending (your choice) |

**Development data left on purpose** (fictional, `is_demo`): "Phase 7 Demo
Center" (verified, listed) with "Phase 7 Branch", the class "Group A" and its
period (booking canceled; the first lecture moved), its registration policy and
the development student's confirmed registration there; "Phase 7 Demo
Teacher"; the grants and accepted invitations above; the history, signals and
audit entries of the journey; canceled demo requests from the Realtime checks;
from the verification: the period "Phase 7 verification month" (booking
canceled, one lecture moved to 18:00), one same-time "lecture change" on a demo
period of the Horizon center (needed to produce a signal during the suspension
check; the time is unchanged), suspension records (all lifted), the account
`thanawia.dev.admin7@example.com` (staff administrator by invitation, with an
authenticator), `admin2` left revoked by the Phase 6 revocation test.

## O. Maintenance jobs on the hosted DEVELOPMENT project (owner's approval, 30 Nov 2026)

**State: active and verified on development only.** Times below are UTC on
29 Nov 2026 (30 Nov in Cairo).

* **Target checked:** the only project in the organization, "Thanawia"
  (`aqrbdpgqtdbzohkoyzbb`, eu-central-1), the one the apps' development
  configuration points to.
* **Review before applying:** the jobs write only (1) an update of bookings
  that are `pending` and past `hold_ends_at` (status, ended by the system,
  expired hold, decision time; no delete); (2) a delete of `student_events`
  older than 14 days (nothing references that table); (3) their own run
  records. Existing triggers add one history row and one signal per expired
  hold (insert only); the teacher feed ignores pending-to-canceled; the
  suspension guard is inactive without a signed-in identity. Registrations,
  accounts, the audit log and the lifecycle history are never changed or
  deleted. **One change was made before applying:** the cleanup also deleted
  the jobs' own run records after 90 days; removed, so nothing beyond holds
  and old signals is affected.
* **Migration 27** applied, the hosted schema identical kind by kind to a
  local database built from migrations 1 to 27 (322 columns, 212 constraints,
  162 functions, 119 function grants, 81 indexes, 40 policies, 36 triggers,
  51 table grants, RLS on 37 tables); version recorded. Only the service role
  (and the database owner) can execute `run_maintenance`; the batch functions
  are not executable by any API role.
* **Hosted check before activation** (`supabase/checks/maintenance_hosted_check.sql`,
  rolled back): passed. A student, a center owner, an administrator and a
  visitor cannot run the jobs or read their records; an injected failure
  (the run carries a suspended account's identity) is recorded as `failed`
  with `23514` and changes nothing; the next run recovers (the hold closed,
  one history row, one signal); a repeated run finds nothing; the cleanup
  removes exactly the 5 old signals and nothing else; the administrator's
  status view answers and a center owner is refused.
* **pg_cron enabled; schedules active** (owned by `postgres`):
  `thanawia-expire-holds` `*/5 * * * *`, `thanawia-prune-signals` `30 1 * * *`.
* **Scheduled runs observed:** 22:35:00 `succeeded`, recorded `done`, 0 rows
  (nothing due); 22:40:00 while Claude held the job's lock: recorded
  `skipped`, the scheduler still `succeeded` (no waiting); 22:45:00 `done`
  again. The cleanup's first scheduled run is at 01:30 UTC and was not yet
  observed; its exact command was run once by hand as `postgres` (the
  scheduler's role): `done`, 0 rows.
* **Pause and resume** of `thanawia-prune-signals` with `cron.alter_job`:
  inactive, then active again, schedule unchanged.
* **Real sessions through the API:** the administrator's status view
  (staff administrator at aal2) shows both jobs `done`, not overdue, no
  backlog; an administrator at aal1 gets `mfa_required`; a center owner and a
  student get `not_found`; running a job is refused for a student (403), a
  visitor (401) and an administrator (403).
* **Regression after activation:** unauthorized attempts 27 of 27 refused;
  security suite 58 of 58; four-role pass 13 of 13; local SQL suites (16
  files) and concurrency tests (including the two maintenance cases) passed;
  analyzers of the student app and the three dashboards report no issues.

| # | Action | Expected | Result |
|---|---|---|---|
| O1 | Look at the cleanup's first scheduled run after 01:30 UTC: `select * from public.maintenance_runs order by started_at desc limit 5;` | a `prune_signals` row with outcome `done` | pending (time) |
| O2 | Decide alerts for overdue or failed jobs (production monitoring) | someone is told when a job stops | pending (Phase 8) |

## P. Pre-launch refinement: accounts and catalog onboarding (30 Nov 2026)

Record: `docs/decisions/prelaunch-accounts-and-catalog.md`.

**Done by Claude on the DEVELOPMENT project (30 Nov 2026):**

* **Migration 28 applied and recorded** (`20261130000028`, checksum md5
  `37df3d97…`). Before and after: 18 accounts, 18 student profiles (now 3
  active, 15 review, none deleted), 18 account profiles created, 1 active
  platform owner (unchanged), 4 MFA factors (unchanged).
* Hosted SQL tests, rolled back and checked for leftovers:
  `account_architecture_test.sql` steps 1 to 10 passed (step 11 deletes a test
  user and was left out); `invitation_activation_test.sql` passed.
* Real sessions with fictional `uat8.*@example.com` accounts: **21/21 passed**
  (student sign-up with WhatsApp; refused without it; bare account; metadata
  claiming a role ignored; staff activation; wrong-email, used and revoked
  codes refused; a student accepting a staff role; a staff account becoming a
  student; existing accounts working; a review profile cannot book).
* Through the real UIs against hosted: Center Dashboard activation (staff
  only, no student profile); the owner's business details and branch map
  position screens; Admin Dashboard activation form; the student app's
  WhatsApp field and "Complete your student profile" on the emulator.
  Screenshots: `D:/Thanawia_review/prelaunch/`.

**Not done: the connector declined migration 29.** Nothing was retried or
split to get around that.

| # | Action (owner) | Expected | Result |
|---|---|---|---|
| P1 | In the Supabase SQL editor of the **development** project, run the whole file `supabase/migrations/20261130000029_catalog_onboarding_and_agreements.sql` | "Success. No rows returned" | **done by the owner (1 Dec 2026)** |
| P2 | Tell Claude it is applied | Claude compares the hosted schema with the file, records version `20261130000029`, runs `catalog_agreements_test.sql` rolled back, and checks the real-booking gate with real sessions | **done (1 Dec 2026)**, see below; one function arrived with corrupted Arabic and was corrected by migration 30 |
| P3 | Decide how the administrator steps are tested: you invite a development administrator again from your Admin Dashboard (Permissions, Invite an administrator, a `@example.com` address Claude creates), or you run them yourself | center-owner, teacher and administrator activation tested with real sessions; agreement recording on a real or test center | **decided: you test them yourself** with your own accounts (guide below, P7 to P9) |
| P4 | Admin Dashboard, Approvals, "Student profiles to review": decide the 15 profiles (including your development accounts) | each kept as a student or as not a student, with a reason; nothing deleted | pending |
| P5 | Record a real center's written agreement only when you hold it signed by both sides (Centers, the center, Written agreement) | the center shows "In effect"; bookings still closed while the platform switch is off | pending (no real agreement exists) |

**Done by Claude on 1 Dec 2026 (after the owner applied migration 29):**

* **Schema:** hosted compared with migrations 1 to 29 kind by kind (columns
  357, constraints 238, indexes 87, policies 43, RLS 41, table grants 54,
  triggers 48, function grants 139: identical). Functions: 184 of 185
  identical; `normalize_search_text` differed because its Arabic letters had
  been re-encoded (UTF-8 read as Windows-1252) on the way into the SQL editor.
  **Migration 29 recorded without rerunning it. Migration 30
  (`…000030_search_text_ascii.sql`, the same function written with Unicode
  escapes only; identical results on 24 sample names) applied and recorded.
  Hosted = migrations 1 to 30 in every compared kind.**
* **Your account:** platform-owner grant active since 30 Nov 2026 11:37 UTC,
  unchanged; one verified authenticator factor, unchanged; not suspended or
  banned. The only active administrator. Not used by Claude.
* **Hosted SQL tests (rolled back, nothing left behind):** the catalog and
  agreement test (without its step that switches real bookings on: instead, a
  verified center with an agreement still cannot open a real class and a
  student cannot book); the invitation activation test (owner, teacher and
  administrator invitations accepted by an account without a student profile;
  administrator at the staff level and blocked until two-step verification).
* **Real sessions:** migration 29 functions 47/47 (agreements, eligibility,
  business details, positions, similar teachers, profile reviews: every role
  refused except the right one; a new account activated as staff only);
  journey 25/27 with 0 failures (the two administrator steps skipped: no
  development administrator); negative checks 26/27 refused for the expected
  reason, the 27th also refused but with "not found" instead of "two-step
  verification needed", because that former administrator no longer is one;
  integration 12/12 (administrator report skipped).
* **Search:** the student app's own catalog loader and search engine against
  hosted found the fictional Delta Study Hub by English and Arabic name,
  including hamza, vowel-mark and spacing variants; an unrelated Arabic query
  found nothing. Server normalization matched for the same variants.
* **State after all checks:** real-bookings switch off; no agreement; no real
  class open; no real booking; no mixed demo and real record; 27 accounts
  (fictional test accounts added: `uat8.*`, `uat9.staff@example.com`).
* **Defect found and fixed:** migration 29 made the API embed of `subjects`
  from `teachers` ambiguous, which broke the Center Dashboard's Teachers and
  Center profile pages and the Teacher Dashboard's profile (commit `6054d56`);
  verified through the UIs against hosted. The same commit makes the
  dashboards show an error at once instead of retrying for about 40 seconds.
* **The four applications against hosted:** student app on the emulator
  (sign-in, Home, Explore search, Schedule of server-confirmed bookings);
  Center and Teacher dashboards in the browser; Admin Dashboard sign-in and
  activation screens (its signed-in functions are for your own test, P7).
  Screenshots: `D:/Thanawia_review/prelaunch2/`.

**Your own tests** (guide: `docs/testing/prelaunch-onboarding-manual-test-guide.md`):

| # | Action (owner) | Expected | Result |
|---|---|---|---|
| P6 | Guide section 1: your platform-owner account | Overview opens; Platform owner | pending |
| P7 | Guide section 2: administrator onboarding | staff level only; two-step verification before anything opens | pending |
| P8 | Guide section 3: teacher onboarding (duplicate warning, Arabic name and subjects, activation) | linked to the chosen teacher profile; no school details | pending |
| P9 | Guide section 4: center owner and staff onboarding, business details, map position, address check | owner of that center only; staff limited; address check cleared by a change | pending |
| P10 | Guide section 5: an existing account accepts another role | one account, two roles | pending |
| P11 | Guide section 6: the real-booking gate (without recording an agreement) | reasons shown; real bookings refused | pending |
| P12 | Guide section 7: student sign-up with WhatsApp, Complete your student profile, Arabic search, profile reviews | as described | pending |

## Q. QR tickets, check-in, attendance and cash (2 Dec 2026)

Design, decisions, the 14-point matrix, the verification rounds and findings 59 to 76: `docs/decisions/qr-tickets-and-attendance.md` (§10, §11, §13). Manual tests: `docs/testing/qr-attendance-manual-test-guide.md`; the physical camera test step by step: `docs/testing/qr-physical-camera-test.md`. Retention (provisional, nothing changed): `docs/decisions/attendance-data-retention.md`. Tooling: `tool/hosted_qr_checks/`. The feature freeze is in force.

**Status (2 Dec 2026): the hosted QR backend verification is PROVISIONALLY ACCEPTED by the owner, pending the owner's personal manual acceptance testing. Migration 35 is applied, verified and recorded on the hosted development project; the hosted SQL tests, the real-session checks and the live-sync check pass. PENDING (all owner): Q1d, Q2, Q3, Q4, Q5 below.**

**Standing instructions until the owner finishes acceptance testing:** the hosted schema and migration history are preserved (migrations 1 to 35); real bookings stay disabled; the eight disposable accounts and the draft `rh-*` fixture are **kept and not deleted**; the `attendance_recorded` cleanup proposal (`supabase/proposed/`) stays inactive; account-deletion and retention behaviour stay unchanged; the feature freeze is in force; no accounts are created and nothing is pushed, merged, deployed or purchased. **Next milestone, after manual acceptance:** production infrastructure and preparation for the first real educational center pilot.

### Done (actual results)

- [x] Migrations 1 to 35 on the hosted development project and recorded. **Migration 35 (applied by the owner by hand) was verified against the file**: the schema fingerprint matches the local database for every kind (functions 218 / `6641b6f7…`, constraints, indexes, policies, triggers, table privileges; columns except the known `ticket_keys.secret` default display), and the eight functions it touches have identical bodies, settings and privileges. The history row was added without executing the migration again.
- [x] Hosted SQL tests (rolled back, through the connector): `cash_payments_test.sql`, `qr_verification_test.sql` and `attendance_views_test.sql` **passed**. (`tickets_attendance_test.sql` passed on hosted for the owner as Q1 before migration 35.)
- [x] **Real authenticated sessions on hosted** (owner, staff, other-center staff, teachers, students; fictional data; no administrator): **49 of 51 checks passed in the main run, the other 2 being faults in my script that a separate 5-check run disproved; plus 4 access-phase checks.** Wrong center, wrong branch and wrong lecture; the two-step confirmation and every bypass attempt (garbage, forged, foreign, another staff member's, altered, QR for code); replay; expiry (`confirmation_expired`); teachers read-only (`permission denied`); 8 simultaneous scans → 1 check-in; 8 simultaneous identical receipts → 1; over-payment refused; seats unchanged; audit rows; revoked and suspended staff, teachers and students.
- [x] **Live sync on hosted with real Realtime subscriptions:** student, teacher and center sessions each heard one check-in about 0.9 s after it was confirmed.
- [x] Local: every migration (1 to 35) and every SQL test ALL OK; race tests passed; student app 1992 tests (55 skipped), Center 56, Teacher 28, Admin 40.
- [x] Reviews and a prepared, **not activated** cleanup proposal for `attendance_recorded` signals (`supabase/proposed/`, tested locally). Financial-record retention documented; account deletion and retention untouched.

### Remaining, in this order

- [ ] **Q1d (owner). Run the updated `supabase/tests/tickets_attendance_test.sql` in the hosted SQL editor.** The connector declined it twice (it contains a `delete from auth.users`, which it tests); it rolls back. Success: `ticket and attendance tests passed`; afterwards `select count(*) from public.centers where id like 'tk-%'` returns 0. (The same file passes locally; the other three tests passed through the connector.)
- [ ] **Q2 (owner). Physical camera test:** `docs/testing/qr-physical-camera-test.md`. The only item that no synthetic run can replace.
- [ ] **Q3 (owner). The student app on hosted** (guide A), including airplane mode: the app's screens against hosted were not driven in this round (the calls behind them were).
- [ ] **Q4 (owner). The Center and Teacher Dashboards in a browser against hosted:** the center's preview/confirm flow and wrong-lecture message; the teacher's read-only Attendance page following a scan. Use the `studenta`-style disposable accounts only if you want; or your demo accounts.
- [ ] **Q5 (owner, owner-only). Admin Dashboard Attendance** with your own account at two-step verification (guide D) and a future-dated agreement reading "Starts <date>". Not run by Claude: no administrator account may be created or used.
- [ ] **Q6 (owner). Decisions:** the cleanup of `attendance_recorded` signals (prepared; approve to apply); retention and privacy R1 to R7 including the cash-receipt cascade; whether teachers should ever edit attendance (today: no); the allow-list change in `delete_account_test.sql` (finding 63).
- [ ] **Housekeeping: nothing to do until you finish testing.** The eight disposable accounts (`qvhost-cc3893-*@example.test`, passwords in the git-ignored `env/hosted_test_accounts.json`) and the `rh-*` fixture rows (draft, demo-flagged, invisible in the catalog) are **kept on the development project by your instruction**. The `rh-p1` lecture was today only: for new manual tests make a lecture for the day you test (guide section A) or use your own demo data. Removal later needs your approval.
- [ ] **Physical-testing requirements still open:** a physical Android phone running the student app against hosted; real lighting, glare and distance for QR reading; a second browser (Safari, Firefox) for the camera permission prompt; iOS in a cloud build.

## R. Phase 8: production transition (3 Dec 2026, local; nothing hosted changed)

Evidence is in `docs/production/transition-audit.md`. **Pending items from Q are NOT claimed as passed: Q1d, Q2, Q3, Q4, Q5 stay pending (owner).**

| # | Check | Result |
|---|---|---|
| R1 | Build-environment verification (19 unit tests; refusal screen in all four apps) | Passed (automated) |
| R2 | `tool/build/verify_env_file.dart` refuses the development project as production, a release file without `APP_ENV`, a placeholder reference | Passed (run) |
| R3 | Release APK (development environment, server booking) built and scanned: no demo catalog, demo repositories, prototype screens, books, or secret key | Passed: none of 23 markers; a debug APK as control contains them |
| R4 | Production web builds of Center, Teacher and Admin dashboards (placeholder production address) built and scanned | Passed: none of 23 markers in each |
| R5 | Widget tests: production surface (no books, no staff console, no routes) and an empty world (reference data only) on Home, Explore, Schedule, Notifications, Registrations | Passed (automated) |
| R6 | Migration 36 on a local PostgreSQL (SQL test; whole suite) | Passed (local). **Not applied to any hosted project** |
| R7 | Supabase advisors on the development project (read-only) | Reviewed: `docs/production/security-review.md` §2; leaked-password protection off (plan feature) |
| R8 | Full regression on 3 Dec 2026 (after the last code change except a lint comment in `tool/build`) | Passed: format clean; analyze 0 issues in the root, three dashboards and kit; tests: root 2019, Center 56, Teacher 28, Admin 40, kit 11; the whole SQL suite on local PostgreSQL (including migration 36) ALL OK |
| R9 | Production project created, migrations applied, auth settings, first owner, empty-project dashboard walk-through, cross-center isolation, development account refused on production | **Not done: needs the owner's approval and accounts** (`deployment-plan.md`) |
| R10 | Physical Android and iOS devices; Android release signed with an upload key; app identifier decided | **Not done** (owner) |

## S. Phase 9: production provisioning preparation (3 Dec 2026, local; nothing hosted changed)

**Q1d and Q2 to Q5 remain pending (owner); nothing here claims them.**

| # | Check | Result |
|---|---|---|
| S1 | Identifier availability: Google Play listing and Apple lookup for `com.thanawia.app` | Free today (Play 404; App Store `resultCount: 0`). Neither is a reservation |
| S2 | Namespace ownership: `thanawia.com` | **Registered by a party I cannot identify** (created 14 Aug 2025, registrar Global Domain Group LLC). Owner to confirm: open |
| S3 | Debug APK identity after the configuration change | Passed: `com.thanawia.app.dev`, label "Thanawia Dev" |
| S4 | Release APK with the development suffix, and with the production identity (placeholder production address, no key) | Passed: development release `com.thanawia.app.dev` "Thanawia Dev"; production release `com.thanawia.app` "Thanawia"; both scanned clean (none of 23 markers) |
| S5 | Migrations 1 to 36 on a clean local database, promoted with `01_mark_production.sql` | Passed: accepted, audit empty, business tables empty, reference data counts as expected, bookings closed |
| S6 | Supabase CLI 3.5.0 reachable through `npx`; `db push` is local by default and needs `--remote`; `db dump` flags checked | Done (read-only help output) |
| S7 | Cloudflare Pages Free compatibility of the three builds | Passed for the measurable parts: 45 to 47 files, 44 MB, largest file 7.2 MB (limits 20,000 files and 25 MiB per file); SPA fallback is automatic per the documentation; **Flutter's web build skips `_headers` (underscore file), found and fixed: `tool/build/build_release.ps1` copies it**, and the real script run (`-Environment production -Target dashboards`, placeholder production file, since removed) built all three, scanned them clean and left `_headers` in each. **Not tested:** an actual Cloudflare deployment |
| S8 | Hosted production project, migrations on production, Auth settings, owner account, MFA, real e-mail, domain, deployment, store accounts, iOS build | **Not done: nothing is created until the owner approves `cost-breakdown.md`** |

## T. Real-catalog refinement and geography (3 Dec 2026; hosted verification 7 Dec 2026)

**Q1d and Q2 to Q5 remain pending (owner); nothing here claims them.**

| # | Check | Result |
|---|---|---|
| T1 | Migration 36 applied to the hosted development project (by Claude), history version corrected | Done: environment `development`, triggers installed, audit lists 18 fictional rows as expected |
| T2 | Migrations 37 and 38 on the hosted development project | **Done (7 Dec 2026):** applied and recorded by the owner with the CLI |
| T3 | Migrations 1 to 38 on a clean local database; whole local SQL suite | Passed |
| T4 | SQL test of geography and real-catalog mode | Passed (rolled back) |
| T5 | Real local PostgREST: anonymous, with and without `x-thanawia-catalog: real` | Passed: 4 centers (3 fictional) to 1 real; teachers 8 to 1; classes 13 to 0; child tables follow; unknown header value ignored |
| T6 | App repository over the local API (`test/supabase_integration/local_real_catalog_test.dart`) | 4 of 4 passed |
| T7 | Full regression on 3 Dec 2026: format clean; analyze 0 issues in the root, three dashboards and kit; tests root 2049 (62 skipped: integration and screenshot tests that need a local API or `THANAWIA_SHOTS`), Center 56, Teacher 28, Admin 45 (2 skipped screenshot tests), kit 11; whole local SQL suite ALL OK | Passed |
| T8 | Hosted: `geography_real_catalog_check.sql`, fingerprint, real-session isolation checks, apps in real mode, screenshots | **Done (7 Dec 2026):** 12 of 12 check lines, schema matches, 19 of 19 REST checks; student app on the emulator; dashboards from non-releasable builds (Smart App Control). Report: `docs/refinement/hosted-verification-2026-12-07.md` |
| T9 | Admin Dashboard → Geography with your administrator session: list, add, edit, deactivate; delete the unused "Verification Area (test)" if you wish | **Pending (owner)** |
| T10 | Teacher Dashboard in real mode with a real teacher account | **Pending** |
| T11 | Apply migration 39 (registration follows the booking gate, finding 85), then verify on hosted | **Done (7 Dec 2026):** applied by the owner with the CLI; verified on hosted, 26 of 26 REST checks |
| T12 | Complete builds on this computer (Smart App Control blocked `impellerc.exe`, later `gen_snapshot.exe`) | **Done (7 Dec 2026):** files verified against Google's originals; three web builds, release APK, bundle and debug APK built; no setting changed; the block can recur |
| T13 | Apply migrations 40 (Arabic names of academic items, track rule) and 41 (real-catalog statistics): `npx supabase@latest db push --remote --dry-run` must list only those two, then without `--dry-run` | **Done:** applied by the owner; verified by Claude on 8 Dec 2026 (history recorded, 11 functions identical to the files) |
| T14 | After T13: Admin Dashboard → Catalog (Arabic name, track options) and Overview/Students counts with your session | **Pending (owner)** |
| T15 | Upload a wide cover photo for the real center and put its logo in the logo field | **Pending (owner)** |
| T16 | Release APK on a physical Android phone | **Pending** |
| T17 | Apply migration 42 (subject icons): the dry run must list only `20261208000042_subject_icons.sql` (`docs/refinement/ui-refinement-01-2026-12-08.md`) | **Pending (owner)** |
| T18 | Admin Dashboard → Catalog → Track subjects: link the new subjects to their tracks; choose icons (after T17) | **Pending (owner)** |
| T19 | Your manual test of the Geography dialogs, the location picker and the subject bar | **Pending (owner)** |

## E. Production-only items (tracked here, not blocking development)

- **Admin Dashboard before real use:** the first production platform owner made by a reviewed one-time operation after checking the person's identity, with two-step verification set up at once; a written recovery procedure for a lost authenticator (today only the Supabase console can remove a factor; no dashboard function resets it); deliver invitation codes by email (same provider as below); decide the JWT expiry (a suspended account keeps reading its own rows until its token expires, up to one hour); turn on leaked-password protection (security advisor; plan-dependent, your decision); deploy the dashboard only behind HTTPS and add its address to the Auth redirect allow-list; limit the number of administrators and name their access in the privacy notice.
- **Teacher Dashboard password reset** (migration 15 phase): the deployed dashboard address in the Auth redirect allow-list, and reset emails through the production provider below.
- **Staff invitation emails** (migration 14): in development the owner copies the one-time code from the dashboard and passes it on; no email is sent. Before real centers, the code must reach the invited address by email (an Edge Function using the same transactional email provider as Auth, below, or Supabase Auth's mailer). The acceptance rules do not change. Needs the domain and provider below; nothing is bought by Claude.
- Thanawia-owned **domain** (not bought by Claude); then Resend: add the domain, publish its DNS records, create a sending-only API key, enter the Resend SMTP details in Supabase → SMTP Settings, set the sender (for example `no-reply@<domain>`).
- Cloudflare Turnstile account: site key (public, goes into the app's git-ignored `env/supabase.json` as `TURNSTILE_SITE_KEY`) and secret key (only in the Supabase dashboard, never in the repository or the app).
- Verified **Android App Links** and **iOS Universal Links** on the domain (association files, release signing fingerprint, Associated Domains); iOS can only be confirmed in a cloud build.
- Legal review: parental consent and legal basis for minors (A6), minimum age (A5), data location (A7, the development project is in Frankfurt), privacy policy, retention.
- Support email, privacy-policy URL and account-deletion web page (A9): **you provide the real contact details**; none are invented.
- `INTERNET` permission, backup protection and encrypted storage are done in code; confirm on a physical Android phone before release.

## Teacher password recovery (8 Dec 2026)

- A test teacher account uses an address that cannot receive mail (Gmail does not allow underscores), so "Forgot password?" can never reach it. Use `supabase/dev/set_account_password.ps1` (development only; the secret key and the password are typed at hidden prompts).
- Fixed: the Teacher and Admin Dashboards sent the reset return address with a trailing `?#`.
- Checked in a real browser against a local stand-in for Supabase Auth: request, recovery link, new password, old password refused, new password accepted. **Not checked:** a real recovery email from the hosted project.
- Open: a used or expired reset link shows the sign-in page without saying why.
- A reset link works only in the same browser and at the same address (port included) that asked for it.

## U. Teacher independence (8 Dec 2026; local only)

Done locally (fixtures, not hosted): the real-application run, the upgrade test and the security review.

Superseded by section V. Opening a real class needs a separate approval (`docs/refinement/first-real-class-checklist.md`).

## V. Hosted upgrade to migrations 43 to 51 (9 Dec 2026)

Approved by the owner. Commands: `docs/refinement/migration-readiness-43-51.md`, section 6. Nothing below is claimed as passed.

- [ ] V1 Install the new student app; run the dashboards from this branch.
- [ ] V2 `tool/backup/backup_hosted_database.ps1` ends with BACKUP VERIFIED.
- [ ] V3 `db push --remote --dry-run` lists exactly 43 to 51.
- [ ] V4 Push; `migration list --remote` shows 51 equal rows.
- [ ] V5 `tool/backup/verify_hosted_upgrade.ps1` ends with UPGRADE VERIFIED (39 fingerprints, 15 checks, 39 of 39 API checks).
- [ ] V6 Schema compared with the files, read only (Claude).
- [ ] V7 Student app and three dashboards load; teacher and center accounts see only their own records.
- [ ] V8 `docs/refinement/manual-actions-after-43-49.md`, sections 1 to 7.

## W. Migrations 52 to 54: missed conditions, booking settings, link icons (9 Dec 2026)

Commands: `docs/refinement/migration-readiness-52-54.md`. Nothing below is claimed as passed.

- [ ] W1 `tool/backup/backup_hosted_database.ps1` ends with BACKUP VERIFIED.
- [ ] W2 `db push --remote --dry-run` lists exactly 52, 53 and 54.
- [ ] W3 Push; `tool/backup/verify_hosted_upgrade.ps1` ends with UPGRADE VERIFIED.
- [ ] W4 Schema compared with the files, read only (Claude).
- [ ] W5 Admin Dashboard with your session: Booking settings shows **Switched off**; a class's Booking dialog lists what is missing.
- [ ] W6 Student app: the teacher with links shows the Facebook and WhatsApp logos; the learning platform card has its icon.
- [ ] W7 Teacher Dashboard: add or change a link, choosing the platform; approve it in the Admin Dashboard.
- [ ] W8 Only if you decide to: `docs/refinement/first-real-class-checklist.md`.

## X. Migration 55: booking packages and accurate pricing (9 Dec 2026)

Commands and acceptance steps: `docs/refinement/migration-readiness-55.md`. Apply **52 to 55 together**. Nothing below is claimed as passed.

- [ ] X1 Backup ends with BACKUP VERIFIED; `db push --remote --dry-run` lists exactly 52, 53, 54 and 55.
- [ ] X2 Push; `verify_hosted_upgrade.ps1` ends with UPGRADE VERIFIED (migration 55 expected).
- [ ] X3 Schema compared with the files, read only (Claude).
- [ ] X4 Center Dashboard: **Edit package and seats** on the December period of Physics, Tamer El-Qady, Sec 3 G1 (no bookings): Calculated, EGP 150 gives EGP 450 for three lectures. Only if you want it; nothing changes it automatically.
- [ ] X5 Center and Teacher Dashboards: new packages of each type with a live preview; term and year refuse missing or out-of-year dates.
- [ ] X6 Student app against a local or disposable setup: package list, price breakdown, shared seats between a single session and a month, `terms_changed` after a price edit.
- [ ] X7 QR tickets: one per included lecture, none for lectures outside the booking.

