# Onboarding real centers and teachers: step by step

Everything below is done in the dashboards. **No SQL is needed**, and nothing is invented: every value comes from the center or teacher, with who confirmed it and when. Do **not** copy information from other websites. (Templates for preparing data in a spreadsheet and a checker: `docs/data-collection/templates/`, `dart run tool/catalog_csv/validate.dart <folder>`; an import is a separate reviewed step.)

## Roles in this workflow

| Who | Dashboard | Does |
|---|---|---|
| You (platform owner) | Admin | Creates the center draft, verifies it, records the written agreement, invites the center owner |
| Administrator (staff) | Admin | Monitors; verifies teachers and centers; cannot record agreements |
| Center owner | Center | Branches, classes, staff, prices, schedules, registration policy |
| Center staff | Center | Decides registrations and bookings, scans tickets, records cash |
| Teacher | Teacher | Profile and photo, sees their classes, schedule, confirmed students and attendance (read-only) |

## A. A new center (about 30 minutes, after the center has agreed)

1. **Agreement first.** Sign the written partnership agreement with the center (`privacy-retention-decisions.md` lists what it must cover). Keep the signed copy.
2. **Admin Dashboard, Centers, New center.** Enter the name and description. It starts as a **draft: unverified and unlisted** (nobody sees it).
3. Open the center: add its contact details as the business gave them, the official address, and its branches with the area. Mark each contact as verified only after calling it.
4. **Invite the center owner** (Permissions or the center page): enter their e-mail. The code is shown **once**; give it to them directly (not in a public chat). It works once and expires in 7 days.
5. The owner opens the **Center Dashboard**, chooses **Activate your account**, creates or uses their account, confirms the e-mail, signs in and enters the code.
6. **The owner completes the center**: logo and photo, Arabic and English names, branches and opening hours, **classes/groups** (teacher, subject, grades, track, academic year, weekly times, price, seat quota, booking periods), the annual registration policy, and invites staff (Team: invite by e-mail and code).
7. A class can only be published when its classification is complete (system, grades, tracks, subject, academic year).
8. **Verify the center** (Admin, Approvals): check the documents you hold, then verify. Verified and published centers appear to students; classes show what each center may do.
9. **Record the written agreement** (platform owner only): signing date, effective dates, a statement of where the signed copy is kept. The agreement status shows "Starts <date>" until effective.
10. **Opening real bookings is not part of onboarding.** It needs the pilot approval (`first-center-pilot-plan.md`). Until then students see the center and its classes; booking says why it is not open.

## B. A new teacher

1. **Admin Dashboard, Teachers, New teacher**: name (Arabic and English), main subject, approved subjects, biography. The system warns about a possible duplicate. Teachers start as drafts.
2. **Invite the teacher** by e-mail with a teacher invitation (single use, 7 days). They activate in the **Teacher Dashboard** (their account never needs a student profile), add their photo and biography.
3. A **center asks the teacher** to teach there (Center Dashboard, Teachers) or an administrator links them; the teacher **accepts or declines** in Invitations. Only accepted assignments appear to students.
4. Verify the teacher (Admin, Approvals) before publication.

## C. Daily operations at a center

* **Registrations and bookings:** Center Dashboard lists requests. Accept (needs a confirmed registration and a free seat), reject (a reason is required and shown to the student), or ask for a correction. Holds expire at read time; an expired hold never blocks a seat.
* **Check-in:** open the lecture's Check-in, scan the student's QR with the browser camera (or type the backup code), confirm. Duplicates are refused. Late is marked after 15 minutes.
* **Cash:** record the receipt at the desk (separate from attendance). No online payment exists.
* **Changes:** moving or cancelling a lecture notifies students; a center can cancel a booking with a reason.

## D. Stopping things

* Administrators can **suspend** a center or teacher (hidden, no new requests, confirmed bookings kept) or turn off a catalog item. Nothing is deleted; every action is in the audit log with a reason.
* A single class can have bookings closed by its center at any time.

## E. What you check after each onboarding

Open the student app as a real student account in the center's area: the center, its branches, teachers and classes appear exactly as entered; a class not yet published is invisible; the booking button explains why booking is not open.
