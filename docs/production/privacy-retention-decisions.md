# Privacy, legal and retention: decisions needed before real users

An engineer cannot decide these; each is for you (and counsel where noted). Until decided, **nothing was changed**: account deletion, retention and signal cleanup behave as before. Recommendations are engineering input, not legal advice.

## 1. Documents that must exist (by you or counsel)

| Document | Must cover | Needed for |
|---|---|---|
| Privacy notice | Who the controller is; what is collected (every account: name, mobile, e-mail; students: WhatsApp, area, grade, track, date of birth, guardian name and phone on registration forms); what each party sees (centers see their applicants' forms; teachers see confirmed students' names only; administrators see names, studies and statuses, audited); QR check-in, attendance and cash receipts; the history of each booking and registration; retention; deletion; contact | Stores, sign-up |
| Terms of use | Account rules, acceptable use, suspension | Sign-up |
| Booking terms | A booking is a request until a center confirms; seat holds expire; cancellation and refund responsibility sits with the center (Thanawia processes no payments) | Real bookings |
| Center partnership agreement (RB-16) | Fees and cash handling responsibility, data duties, what Thanawia displays, cancellation by the center, suspension, term; **recorded by a platform owner in the Admin Dashboard** | Each real center |
| Teacher terms | Accuracy of the profile, consent to appear, photo rights | Each teacher |
| Support and complaints procedure | An address and a response time; who handles a data request | Stores |

## 2. Decisions

| # | Decision | Options | Recommendation (engineering) |
|---|---|---|---|
| 1 | **Minors**: minimum age, whether a guardian must consent and how it is recorded (students are under 18) | Self-registration from an age you set; guardian consent at registration with a record | Counsel decides. The registration form already collects guardian name and mobile; a consent record exists (`consent_at`, text version) |
| 2 | **Cash receipts on account deletion** | Keep cascade; anonymize receipts; refuse deletion within a period; soft-delete | **Anonymize** (keep amount, date, center and class; remove the student link) so a center's records survive and the student's data is gone: a small migration once you agree. Final period is a legal call |
| 3 | **Attendance and scan-log retention** | Until account deletion; fixed period (for example one academic year after the end); then anonymize | Fixed period tied to the academic year, then anonymize. See `docs/decisions/attendance-data-retention.md` |
| 4 | **Audit-log retention** | Indefinite (no personal data except staff e-mails and reasons); fixed period | Keep while the platform operates; it is the safety record |
| 5 | **Ended registrations and bookings** | Keep until deletion; purge after a period | Keep for the period you set in 3 |
| 6 | **Signals/notifications** | 14 days in code today | Keep |
| 7 | **`attendance_recorded` signal cleanup** (`supabase/proposed/`) | Activate, change or drop | **Reviewed separately** after 3; **inactive** |
| 8 | **Data requests** (access, correction, deletion by someone who cannot use the app, e.g. a guardian) | A support e-mail and an administrator procedure | Define the identity check; I did not find a data-export function in the dashboards; building one is a feature, outside the freeze |
| 9 | **Where data lives** (Frankfurt) and whether an Egyptian data-protection rule requires something else | Counsel | Ask |
| 10 | **Analytics and crash reports** | None now; Sentry later | Disclose in the notice before enabling |

## 3. What the code already does

* Deleting an account removes the student's profile, registrations, bookings, history and signals (tested). Receipts: see decision 2.
* Teachers never see payments or contact details of students; administrators monitor attendance and cash totals but cannot record or edit them.
* Access to a student's registration form (which holds the guardian's phone) is limited by the database to that student, the staff of the center the registration belongs to, and administrators (RLS and function checks, tested). A review of exactly which fields each dashboard displays is part of the counsel review of the privacy notice.
* Nothing is sold, shared with advertisers or used for profiling; no third-party analytics SDK is in the apps.

## 4. Who reviewed or authorized, after an account is deleted

Approved by the owner (8 December 2026): keep the account identifier and the time, so a decision can still be attributed to one account. Takes effect with migration 49.

| Question | Answer |
|---|---|
| What is kept | `review_authorship`: the action (teacher archived, link reviewed, class reviewed, proposal decided, registration authorized), the record's ID, the account's ID, the time |
| What is not kept | Name, e-mail, phone, role, any other detail of the person. A proposal's proposer is not a reviewer and is not copied |
| Other places an account ID stays without a link | Class booking authorizations and their events, agreements, verification and suspension actors, registration and booking history. The older general audit log clears its actor on deletion (unchanged) |
| Who can read it | No client. Only the database owner (Supabase dashboard, backups) |
| Can it grant access | No. Roles live in `role_grants`, removed with the account; only the writing trigger names the table; a token issued before deletion gets "not found" (tested in `supabase/tests/teacher_independence_test.sql`). A new account always gets a new ID |
| Is it personal data | Treat it as pseudonymous personal data: alone it identifies nobody, but a backup or another record could link it |

Requirements before real users (open, for you and counsel):

* The privacy notice must say that an identifier and times of review and authorization decisions are kept after deletion, why (accountability), and for how long.
* Set the retention period. **None is set and nothing is deleted automatically today.** Engineering suggestion: the same period as the audit log (decision 4).
* A person who asks what is held about them, after deletion, can only be matched if they can show the old account ID; say so in the request procedure.
* Backups keep their own copies for the backup retention period.
