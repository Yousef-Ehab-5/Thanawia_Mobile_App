# Security review for migrations 43 to 49 (8 Dec 2026)

Local database and local fixture applications only. Nothing here has been verified on hosted.

## Found and fixed

| Finding | Fix |
|---|---|
| Visitors could read who asked for and who decided a teacher-center assignment (account IDs) | Columns hidden (43) |
| Visitors could read the center's agreement reference on booking settings | Column hidden (43); the student app no longer asks for it |
| Anyone could call seat availability for any period at any pretended time | Direct call revoked (49) |

## What was checked

* Every public-schema function a signed-in account may call that runs with elevated rights was called by an account with no role: every administrator, center and teacher function answers "not found" or empty.
* Visitors can call only three such functions: class booking states, group availability and whether registration is visible.
* Clients have no direct write privilege on tables; every elevated function sets a fixed search path.
* New test `supabase/tests/public_exposure_test.sql` fails if a role function opens up to an account without the role (134 checked).
* Through the API with fixture accounts: a teacher, center, student or outsider cannot open a class; another center or a student gets "not found"; a visitor is refused account IDs, the agreement reference, private class data and seat availability.
* Through the applications: another center sees nothing even with the first center's ID in the address; an account without a role is refused.

## Public information, reviewed against your rules (8 December)

| Visible to visitors | Your rule | Result |
|---|---|---|
| Listing phone numbers (`contact_channels`) | Professional or business numbers designated for public display | Meets it. Only an administrator adds one, in a dialog that says students see it. Account phone numbers are never copied there |
| A center's business email and website | Explicitly public business contacts | The field now **says it is public** (both dashboards). Check any value already entered: it was entered before the wording |
| Teacher name, photo, biography, experience, qualifications, approved links, subjects, classes | Allowed | Meets it |
| Teacher `verification_status` | Needed for the "Verified" badge | Stays |
| Teacher and center verification, suspension and archive **dates**; center verification status; when a class was classified; when a teacher's center assignment was asked and decided | Moderation information: restrict | **Proposed migration 51** removes them from visitors and ordinary accounts. No application reads them directly. Not applied |
| Period seat quota (the seats given to Thanawia), prices, dates; registration policy fees and dates | Published class information | Stays |
| Internal IDs of listings (teacher, center, class) | Needed to link records | Stays. They are not account identifiers |

Already restricted by migration 43: login account IDs, verification notes and reviewers, suspension reasons, assignment requesters, agreement references.

## The six account-deletion exceptions

**Correction to my earlier report.** These references are "set null": when the account is deleted the record stays but the reference is **cleared**. So they keep no access and no personal data, but they also did **not** keep who reviewed or authorized, which you approved preserving.

| Reference | Why the record must stay | Who did it, after deletion |
|---|---|---|
| `teachers.archived_by` | The teacher stays archived | Kept in `review_authorship` |
| `teacher_links.reviewed_by` | An approved link stays public | Kept |
| `class_details.reviewed_by` | An approved class stays listed | Kept |
| `class_proposals.decided_by` | The applied change stays | Kept |
| `center_registration_authorizations.updated_by` | Registration stays open or closed as decided | Kept |
| `class_proposals.proposed_by` | The proposal and its decision stay | **Not kept on purpose:** the proposer is not a reviewer |

`review_authorship` (migration 49) holds the action, the record, the account's ID and the time. No name, email or phone. No client can read or write it. It grants nothing: roles come from `role_grants`, which are removed with the account.

Limits you should know:

* After deletion the ID can no longer be turned into a person. Keeping a name would be a privacy decision for you (with legal advice).
* How long these rows are kept is undecided (same open retention question as attendance).
* The ID of an account is also already kept without a link in class booking authorizations and events, agreements, verification and suspension actors, and registration and booking history.
* The older general audit log still clears its actor on deletion (unchanged behaviour). Say if it should keep it too.

## Center staff editing their own class (migration 50, approved)

The owner's rule (8 December): **block** price and schedule changes that affect existing bookings. Migration 50 does this and was approved on 9 December; until it is applied, a center's direct editing can still change booked facts. No real class can be booked today. The final conditions and the remaining limitations are in section 1 of the [upgrade guide](migration-readiness-43-51.md).

