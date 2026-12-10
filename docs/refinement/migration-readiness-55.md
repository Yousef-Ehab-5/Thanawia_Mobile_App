# Booking packages and accurate pricing: migration 55 (9 Dec 2026)

**Not applied.** Hosted is at migration 51 (50 in its earlier form). Migrations 52, 53 and 54 are also still waiting for you ([guide](migration-readiness-52-54.md)). **Apply 52 to 55 together, in order, after the backup.** Nothing on hosted was read for writing, changed or opened for this work; the one hosted look was read only (the December period, section 1).

## 1. The pricing problem: what happened and why

Physics, Tamer El-Qady, Sec 3 G1, EL-Ra3y Center, Khalafawy: the class costs EGP 150 per session; the December period has three lectures (14, 21, 28 December); the period was saved at EGP 600.

* **Cause.** Nothing on the server related a period's price to its lectures. `booking_periods.price_piasters` was a free number, and the Center Dashboard's new-period form **pre-filled "session price x 4"**, which is correct only for a month with four lectures. December 2026 has three Mondays in the period, so EGP 600 was a number somebody accepted, not a calculation. The student app then showed the stored total ("EGP 600 per month").
* **Fix (migration 55, server-side).** A period now has a pricing model. In the **calculated** model the server sets `price = session price x the lectures actually included` and recalculates whenever its lectures change. A **fixed** package price exists only when an organizer types it, and is never inferred. Nothing is hardcoded and no month is assumed to have four lectures. The dashboard pre-fill was removed.
* **Existing periods are not repriced.** Old periods keep their stored price and are labelled fixed; a banner on a period whose total differs from the class rate times its lectures explains the difference (EGP 600 against 3 x 150 = EGP 450) and offers the correction. No booking on any period changes its agreed price (section 5).

### Correcting the hosted December period (you do this, only if you want to)

The hosted period has no booking commitments (read only, 9 December: no booking holds a seat on it), so its price may still be changed. Neither I nor the migration changes it.

1. Apply 52 to 55 (section 4).
2. Center Dashboard, signed in as the EL-Ra3y owner: **Classes**, the class **Physics, Tamer El-Qady, Sec 3 G1**, the December period, **Edit package and seats**.
3. Price: choose **Calculated from the sessions**, set **Price of one session (EGP)** to 150. The preview must read **3 lectures x EGP 150 = EGP 450**. Save.
4. If the dashboard says the price is fixed ("a student holds a seat or has paid"), a booking exists: stop. That booking keeps its agreed EGP 600, and the period is left alone.

(Without migration 55 the older dashboard's period dialog can also set the price to EGP 450; use the first way when 55 is on.)

## 2. What was built

| Area | Change |
|---|---|
| **Booking types** | Single session, monthly package, full term, full year. A term or year package is tied to an academic year from the existing reference data and needs an explicit schedule and dates inside that year; nothing is assumed about term dates or lecture counts. Annual **center registration** is a separate workflow and is untouched. |
| **Pricing** | Calculated (session price x included chargeable lectures, integer piasters, by the server) or fixed (typed total, optional session price to show the saving). A discount is shown only when the fixed price is below the calculated one. |
| **Seats** | One seat count per class, applied **to each lecture** (`class_capacity`; a teacher's own class uses its capacity). A package is available only if **every** lecture it includes has a free seat. Held and confirmed bookings count; cancelled and expired holds release. The class row is locked before the package row everywhere, so a package request is atomic (all its lectures or none) and there is no deadlock. No lecture is duplicated for a package. |
| **Overlap** | A student cannot hold two live bookings that share a lecture, and the earlier date-range rule is kept. |
| **Agreed terms** | Each booking stores its price, lecture count, type and pricing model at the moment it is requested (`agreed_*`, immutable by trigger, backfilled for existing bookings from their period). |
| **Quote** | `booking_quote(period)` gives the server's price, lectures and seats. `request_booking` accepts the price and lecture count the student reviewed and refuses with `terms_changed` if they no longer hold; the app then shows the updated terms for a new review. |
| **Organizer tools** | `center_save_package`, `teacher_save_package`, `package_preview` (live preview without saving) and `class_packages`; refusal reasons are explained in the dashboards (no sessions, dates outside the year, capacity below what is taken, price or dates committed, and so on). Existing period functions still work. |
| **Reschedule** | `center_reschedule_session` changes every package that includes the lecture; booked terms stay blocked as before. |
| **QR and attendance** | `my_tickets` and the check-in block rule follow the lecture entitlement of a confirmed booking: single session = that lecture, packages = every included lecture; a lecture outside the booking is refused; an online-only class issues no in-person ticket. Windows, signing, duplicate protection, the confirmation step and receipts are unchanged. |
| **Student app** | The booking review shows the type, each date and time, lecture count, session price, package total, discount, seats, cancellation, hold expiry, payment instructions and confirmation requirements. No "EGP 600 per month" text; the figure shown is the quote. |
| **Dashboards** | Shared package editor in `packages/thanawia_dashboard_kit` used by the Center Dashboard (**New booking package**, **Edit package and seats**) and the Teacher Dashboard (own classes): booking type, calculated or fixed, live preview with lectures and total, opening and closing dates, capacity, academic year, availability. |

Files: [migration](../../supabase/migrations/20261209000055_booking_packages.sql), tests in `supabase/tests/booking_packages_test.sql`, `supabase/local-postgres/booking_packages_concurrency.py`.

## 3. Verified locally (not on hosted)

| Check | Result |
|---|---|
| Three lectures at EGP 150 | EGP 450 (server trigger) |
| One, four and five lectures; recalculation when a lecture is added or removed | EGP 150, 600, 750 |
| Fixed price; fixed never recalculated; discount shown only when real | pass |
| Single, monthly, term and year packages; year-bound term and year | pass |
| Overlapping packages share one seat count per lecture | pass |
| Atomic package refusal when any lecture is full | pass |
| Duplicate lecture entitlement per student refused | pass |
| Expired hold and cancellation release capacity | pass |
| Booked terms preserved after a price or lecture change | pass |
| QR entitlement per booking type; lecture outside the booking refused; online-only class has no ticket | pass |
| Annual registration unchanged (its SQL tests, authorization and fees) | pass |
| Race: 12 students on 3 overlapping packages for 3 seats | 3 requested, 9 refused `no_seats`, held per lecture never above 3 |
| Race: one student, three overlapping packages at once | 1 requested, 2 refused `overlapping` |
| Race: one package request sent 8 times | 1 booking |
| Race: five singles against a cancellation of a month | capacity never miscounted |
| Control run without the lock | the race **is** lost (overbooked, miscounted), so the test would catch a missing lock |
| Booking against concurrent edits of the class's price and weekly times (protection suite) | pass: the edit waits, no booking is lost |
| Upgrade 51 to 55 on invented records | agreed prices preserved, capacity filled from the largest quota, capacity table closed to visitors and students |
| All SQL tests (`run_sql.py all`) and server tests (`run_server_tests.py`, catalog and booking) | ALL OK |
| Student app | 2132 tests passed (63 skipped: need a local REST server); analyze clean |
| Center Dashboard / Teacher Dashboard / Admin Dashboard / kit | 65 / 34 / 74 (2 skipped) / 34 passed; analyze clean |

Not done: a Dart test of package booking through the real REST repository (the SQL, race and widget tests cover the same rules), and no browser session of the Admin Dashboard (it does not use packages). Screenshots are in section 7.

## 4. Your commands

Do the backup first. Type the database password only at the prompt; never after `-p`, in an address, a variable or a file.

```powershell
cd D:\Thanawia_app
D:\Thanawia_tools\pg17\bin\pg_ctl.exe -D D:\Thanawia_tools\data -o "-p 54399" -l D:\Thanawia_tools\pg_run.log start
powershell -ExecutionPolicy Bypass -File tool\backup\backup_hosted_database.ps1
```

Continue only if it ends with **BACKUP VERIFIED**. Then preview (**it must list exactly 52, 53, 54 and 55**):

```powershell
npx supabase@3.5.0 db push --remote --dry-run
```

Apply and verify (never `--include-seed`, never `db reset` or `config push`):

```powershell
npx supabase@3.5.0 db push --remote --skip-vault
npx supabase@3.5.0 migration list --remote
powershell -ExecutionPolicy Bypass -File tool\backup\verify_hosted_upgrade.ps1
```

Expected: 55 equal rows and **UPGRADE VERIFIED** (the check file expects 55 migrations, last version 20261209000055).

Then run the dashboards from this branch and install the new student app. The old dashboards cannot edit packages; the new ones need migration 55.

If something fails, stop and send me the message, never the password.

## 5. Booking protection and what is not supported

Preserved: migrations 50 and 52 (booked terms, request locks, held requests, cancellation promises), the platform switch, per-class real booking opening, per-center registration opening, RLS, role grants and suspension.

* Once a request exists its price, lecture count and cancellation rule are fixed, whatever happens to the period afterwards. Nobody silently recalculates it.
* Capacity cannot be lowered below what a lecture already holds; dates and price of a package with committed students cannot be edited; a lecture a student has booked cannot be moved (earlier owner decision).
* If a package changes between review and submit, the request is refused with `terms_changed` and the student sees the new price.

**Not supported, deliberately (no financial rule was invented):**

1. **Refunds and credits.** Payment is direct and recorded only as cash receipts; Thanawia does not refund, pro-rate or credit. If a lecture of a booked package is cancelled by the center, the booking keeps its agreed price; any adjustment between student and center is outside the system.
2. **Switching a booking to another package type** (single to monthly, month to year). Cancel and request again, within the cancellation rule.
3. **Partial attendance discounts** or paying per attended lecture for a package.
4. **Several simultaneous packages with different seat counts per lecture**: one class capacity applies to every lecture.
5. **Independent-class lecture rescheduling** stays the earlier limitation (section 1 of the 43-51 guide).
6. **The default local demo simulation** (no backend) does not share a lecture's seats between packages. It labels itself a simulation; the server is the real rule. Run the app with `BOOKING_SOURCE=server` against the local database to see the real behavior.
7. Subscriptions, automatic renewal and online payment do not exist.

## 6. Manual acceptance

Use a local or disposable setup first; do not create real bookings on hosted.

1. **Center Dashboard**, a demo or test class: **New booking package**. Choose Monthly, **Calculated**, session price 150, a period with three lectures: the preview says 3 lectures x EGP 150 = EGP 450. Change to a four-lecture period: EGP 600. Switch to **Fixed** and type EGP 500: the preview shows the lectures, the total and the saving.
2. Choose **Full year** with no academic year or with dates outside it: the dashboard refuses with a reason. Choose a valid year and a schedule: it saves.
3. Add a **Single session** package for one of the same lectures. Set seats to 1. In the student app, book the monthly package with one account, then try the single session for the same lecture with another: it must say no seats. Cancel the first: the second succeeds.
4. As a student, open a package: the review lists each date and time, lecture count, session price, total, seats, cancellation, hold expiry, payment instructions and that the center confirms. Change the price in the dashboard before pressing Request: the app must ask you to review the new price.
5. Confirm the booking in the Center Dashboard: **Schedule** lists every included lecture; **My ticket** shows a QR for each lecture; a lecture outside the booking has none.
6. Teacher Dashboard, an independent class: create a monthly package; confirm it appears with the same preview.
7. Annual registration: its page and the center's opening switch are unchanged.

## 7. Run on the real applications (local database only) and screenshots

Student app (debug build, fixtures configuration) against the local PostgreSQL through PostgREST, with the real Supabase repositories, on the Android emulator. Center Dashboard (web, profile build) against the local gateway and an isolated fixture center. Nothing hosted was contacted.

| Step | Result |
|---|---|
| Teacher, group, **Choose what to book** | Single session, Monthly package, Full term and Full year are listed with sessions, dates, total, saving (fixed year package) and seats |
| Review of a 26-lecture term | Booking type, 26 sessions with dates, days and times, session price EGP 200, included sessions, **total EGP 200 x 26 = EGP 5200**, payment direct to the center, seats, cancellation deadline, hold period, "pending until the center confirms", list of all sessions, registration |
| Request | Server stored `agreed_kind = term`, `calculated`, 520000 piasters, 26 sessions; the booking stays pending |
| Center decision, then Schedule | Confirmed by the center operator function; the Schedule tab lists the term's Mondays; `my_tickets` returns four tickets for January (one per included lecture) |
| Center Dashboard | **New booking package** with Single session / Monthly / Full term / Full year, calculated or fixed pricing, live preview ("EGP 200 x 5 lectures = EGP 1000"), seats, availability; fixed pricing shows the total and the saving |

Two small defects seen in this run were fixed afterwards (tests rerun: kit 34, Center 65, Teacher 34, analyze clean): the **Monthly package** segment label wrapped and was clipped (now **Monthly**), and the fixed-price note read "EGP 200 less than EGP 200 each" (now "EGP 200 less than 5 x EGP 200"). The dashboard screenshots below show the earlier wording.

Not captured: the Teacher Dashboard package panel (same editor, covered by widget tests) and the Admin Dashboard (unchanged).

Screenshots, outside the repository in `D:/Thanawia_review/2026-12-09/`: `03-packages`, `05-package-chooser` (booking types, year package saving), `06-review-a` and `07-review-b` (price breakdown and terms), `08-requested`, `09-schedule`, `11-center-classes`, `12-center-new-package` (calculated preview), `13-center-fixed-package` (fixed preview).
