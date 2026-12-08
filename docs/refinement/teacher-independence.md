# Teacher independence, class management and booking control (8 Dec 2026)

**State:** implemented and tested locally on branch `prototype-and-accounts`. **Hosted development has migrations 1 to 42. Migrations 43 to 49 are not applied.** Nothing was pushed, deployed or activated, and no existing record was changed.

## What was built

* **Classes:** center-hosted, private group and online, with delivery (in person, online, hybrid) separate from hosting. A teacher proposes center classes (active affiliation only); center staff decide. A verified teacher drafts independent classes; an administrator reviews them before students see them. No dummy centers or branches.
* **Booking control:** each real class is closed until a platform owner opens it (open, pause, close, reopen; reason required; history kept). The platform switch stays the master. Closing never cancels a confirmed booking.
* **Registration (migration 48):** the platform switch used to open annual registration at every eligible center too. Each real center now needs its own authorization, closed by default.
* **Teachers:** archive, restore, disconnect, and permanent deletion only when nothing depends on the record.
* **Profiles and links:** experience, qualifications and modes (optional, shown as the teacher's own words); https links approved by an administrator.
* **Student app:** redesigned teacher profile, class tabs, private groups and online classes in discovery, per-course prices, and address, join link and payment instructions for confirmed students only.
* **Dashboards:** keep the page on refresh and show an error with Retry instead of an endless splash.

## Decisions

* **Approved (8 Dec):** the architecture; class booking and annual registration authorized separately; both closed by default; independent teachers separate from centers; center approval for center classes; keep who reviewed and authorized after account deletion ([security review](security-review-43-49.md)); keep historical records.
* **Class list:** the profile now lists **every** published class, grouped by place, with filters All, Educational centers, Private groups, Online. This replaces "one place at a time" (spec S07).
* **No Share button:** there was no existing sharing workflow to reuse.
* **Real center classes also require** a published, verified, unsuspended teacher.

## Added after the first report

* Teacher proposals to change a center class, applied only on center approval; editing of independent booking periods; protection of existing bookings (migration 49).
* Booking state on each class (open, closed, paused, fully booked) from the server.
* Security fixes and review ([security-review-43-49.md](security-review-43-49.md)).
* Defects found by running the real applications, all fixed: wrong "Taking bookings" labels (teacher and center), change proposals blocked on older classes, an independent in-person class listed twice, independent classes labelled "Online", "Change: null", the student's chosen group and period lost on a background refresh, and admin lists not refreshing after the new actions.

## Limitations

* No QR ticket or attendance for independent or online classes. The app may still offer "My ticket" for such a lecture; it then says there is no ticket.
* No payment processing; payment instructions are text from the teacher.
* A center's **own** editing of its classes and periods is not protected against existing bookings until the proposed migration 50 is approved and applied (owner's rule: block).
* Student app builds made before this change cannot read the catalog after migration 43.
* A browser reload loses unsaved form input; people searches are not kept in the address.
* Seen in the local run and not fixed: a center booking request shows "Student" without a name when the class needs no annual registration; the booking choice of a private group is read with a doubled full stop by screen readers; the private venue card uses a building icon; "1 bookings" in an admin text. The booking review and booking detail pages show a brief spinner when they refresh.
* The new features have **not** been run against the hosted project.

## Archiving Reda Elfarouk (your action, after migration 44)

Why still listed: the login account and the marketplace profile are separate records. The login account no longer exists; the profile stayed, suspended and unlisted, so students do not see it. I changed nothing.

1. Open the Admin Dashboard and sign in with two-step verification.
2. **Teachers**, open **Reda Elfarouk**.
3. Press **Archive the profile**, type a reason (3 characters or more), confirm.

**What remains:** the teacher record with its verification, the suspension and its reason, the one class, the ended center assignment, registration and booking history (there are no bookings) and the audit log, which gains an "archive" entry with your reason. Pending invitations for this teacher would be revoked (there are none). **What changes:** the profile is marked archived and stays hidden; it cannot get new classes, assignments or invitations. **Undo:** **Restore (unlisted)**; the suspension stays. **Permanent deletion** is refused because a class and an assignment depend on the record.

## Applying, activating and checking

* Migrations 43 to 51: [migration-readiness-43-51.md](migration-readiness-43-51.md).
* Opening booking for one real class: [first-real-class-checklist.md](first-real-class-checklist.md).

## Local verification in the real applications (8 Dec 2026, fixtures, not hosted)

Android emulator and the three dashboards in headless Chrome, against a local PostgreSQL and PostgREST with a stand-in sign-in service (`supabase/local-postgres/local_gateway.py`: any 6-digit code, no live updates, no photo storage) and invented records (`review_fixtures.py`). Screenshots: `D:\Thanawia_review\2026-12-08\`.

## Manual acceptance (after the migrations)

1. Restart the dashboards; refresh a deep page (F5) and use back and forward.
2. Teacher: edit experience and add a link; Admin: approve it; student app: see it on the profile and open it.
3. Teacher: create an online class and a private group, submit; Admin: approve; student app: find them in Explore.
4. Teacher: propose a center class and a change to one; Center: approve.
5. Admin: open a class's Booking dialog and confirm it stays closed and says why.
6. Admin: try archive and restore on a test teacher (not a real one).

## Automated results (8 Dec 2026, local)

* `dart format`: no change. `flutter analyze`: no issues in the app, three dashboards and two packages.
* Tests: app 2103 passed, 63 skipped; Center 63; Teacher 34; Admin 69 passed, 2 skipped; dashboard kit 21.
* Server tests against local PostgreSQL + PostgREST: contract and isolation 38 passed; real-catalog 5 passed. Run them on separate fresh databases: together, contract rows push the catalog rows off the first page and two catalog tests fail.
* SQL tests: all passed. Concurrency tests: passed. Upgrade test 42 to 49: passed.
* Development builds: APK, app bundle and the three web dashboards; the demo-content scan was clean.
* Hosted: nothing was run.

## Test counts: why 2133 became 2103 (checked test by test)

Compared the test names of the two revisions: **74 removed, 44 added, net 30 fewer**.

| File | Removed | Added |
|---|---|---|
| `teacher_profile_screen_test.dart` | 39 | 19 |
| `teacher_profile_data_test.dart` | 18 | 14 |
| `teacher_profile_notifier_test.dart` | 16 | 10 |
| booking selection | 1 | 1 |

The removed tests belonged to the one-location selector and its sheet on the teacher profile, which the venue list you asked for replaced (including 18 layout checks of that sheet and selector). Layout with several venues is still checked at all nine screen sizes. One behaviour had lost its test: each venue's Contact button reaching its own number. It is restored, so the app now has **2104 passed, 63 skipped**.

## Server tests (isolated)

`python supabase/local-postgres/run_server_tests.py` gives each group its own new database and API: catalog 5 passed, booking and isolation 38 passed, in either order.

