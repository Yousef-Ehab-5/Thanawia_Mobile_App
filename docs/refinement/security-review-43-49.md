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

## Still public on purpose (tell me if any should not be)

* Contact phone numbers published as listing contacts (real, non-demo listings).
* A center's business email and website.
* Verification status and date, and whether a teacher or center is suspended or archived.
* Booking period seat quotas and registration policy fields (fees, dates).
* Teacher experience, qualifications and approved links.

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

## Open: center staff editing their own class

Teacher proposals and independent periods are protected against existing bookings. A center's **own** direct editing of its classes and periods (older functions) can still change price and class facts while students hold bookings. I did not change it: it is an existing center workflow and needs your rule (block, warn, or allow with notification).
