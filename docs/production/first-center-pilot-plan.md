# First real center pilot plan

**Real bookings stay disabled. This plan is for your approval; nothing here is switched on.** No pilot center, quota, agreement, fee policy or launch date is invented: the blanks below are yours to fill.

## The gate (unchanged)

A real class accepts bookings only when **all** hold, enforced by the database and not by the apps:

1. the center is **verified**;
2. the center is **not suspended**;
3. a **written agreement** is in effect (recorded by a platform owner with dates and a statement; "Starts <date>" until then);
4. the class is **configured and published** (classification complete, an eligible booking period with seats and a Thanawia quota, bookings enabled by the center);
5. the platform switch `real_bookings_enabled` is on. It is created off and **no function turns it on**: opening it is a single statement you run in the SQL editor after approving the pilot.

Nothing else opens booking: other centers and classes stay closed because condition 3 and 4 are per center and per class.

## Pilot description (to complete)

| Item | Value |
|---|---|
| Center | *you choose* |
| Branch(es), area | |
| Teachers and classes included | *a small, named list; only these classes get bookings enabled* |
| Seat quota per period for Thanawia | *agreed with the center in writing* |
| Registration policy (fee, annual) | *the center's real policy* |
| Agreement reference, signed date, effective date | |
| Start date and end of the first review | |
| Center staff accounts (named, with their own mailboxes) | |
| Support contact for the center and for students | |
| Who watches on day 1 | |

## Before the switch

1. Production project ready and verified (`deployment-plan.md`), your manual acceptance (Q1d to Q5) reported.
2. Privacy notice, terms, booking terms published; the center's staff briefed on cash handling (Thanawia records receipts; money never passes through the app) and on the check-in procedure.
3. Onboarding of the center, teachers and the chosen classes complete (`onboarding-guide.md`); everything else for that center left as draft.
4. Agreement recorded, effective; `booking_block_reasons` for the center returns only `real_bookings_not_open`.
5. A dry run with the center's staff and two consenting real students on a class whose seat quota is 2, with the switch on **only after your explicit approval in writing**.

## Opening

1. You approve in writing: the center, the classes, the quota, the date.
2. You run the switch statement (Claude prepares it and the verification query; you execute it).
3. Verify with a real student account: the class shows booking available; another center's class still shows why it is closed.
4. Watch the first requests together (Center Dashboard requests page, audit log, Admin Overview).

## Closing bookings quickly

* One class: the center disables bookings on the group.
* One center: suspend it in the Admin Dashboard (hidden, no new requests, confirmed bookings kept) or end its agreement.
* The whole platform: set `real_bookings_enabled` back to false (one statement).
Confirmed bookings, tickets and attendance stay readable in every case.

## Success criteria and review (suggested)

No wrong-center or wrong-student access; no overbooking; every request decided by staff within an agreed time; check-in works at the door with the browser scanner on the center's own device; cash receipts reconcile at the end of each week; students and staff reports collected. Review after two to four weeks before adding another center.
