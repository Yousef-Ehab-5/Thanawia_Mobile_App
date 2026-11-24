# R3 · Annual center registration (Gate 1 draft, Phase B)

| | |
|---|---|
| Status | **DRAFT 3 for the owner's Gate 1 review (24 Nov 2026), updated with the owner's decisions of 23 and 24 Nov (plan §0): student accounts only, configurable submission limit with a staff-assisted retry. Not approved. No code beyond the B1 demo foundation.** |
| Based on | `phase-b-plan.md` §3–§4, §6 · R1, R4 · S03 (study details) · PRD FR-9, FR-12 · the owner's reference (registration card only) |
| Screens | R3a Registration form · R3b Review · R3c Result · R3d Registration details (status, edit, correction, history) |

## 1. Purpose
Create the student's **record at one center for one academic year**, once. It is separate from booking a class: registration does not reserve a seat. It can be completed from the Center profile **or inside the booking flow** (R4); both open the same screens.

## 2. Entry points and preconditions
- "Start registration" and the sticky "Register at this center" (R1), "Book your seat" when registration is needed (R4), "View registration" (status).
- **Student account required** (RB-10, decided 24 Nov 2026). **This phase supports student-owned registrations and bookings only.** The account holder is the student. Parent-managed student accounts are **deferred** until verified relationships, permissions and whose details appear on each booking are defined; nothing in the form or the app lets any person see or act on another student's records. In the demo, a clearly labelled simulated student stands in for the account. A guest is sent to Sign in and returned to the same place with the form's earlier input kept on the device only until they leave.
- The center must have **registration enabled** and the **window open** for the academic year; otherwise the screen shows the matching unavailable state (§8) and no form.
- **Already registered or applied:** if the student has a `pending` or `confirmed` registration for this center and year, the **blank form is never shown**: the flow opens **R3d** (view, and edit while pending) or, inside booking, **skips registration** (R4 §5). A partial unique index and the submit RPC refuse a duplicate ("You already have an application for this year").

## 3. Form (R3a)
Single scrolling form, **one page**, inline validation, English only. Fields (RB-9, minimum data):

| Field | Source | Rule |
|---|---|---|
| Student's full name | Account name, editable | Required; 2–80 characters |
| Grade, education system, academic track | **Prefilled from Study preferences**, editable here (changes also apply to this registration only, not silently to Study preferences) | Required; the S03 rules (track options follow grade and system; "Not decided yet" only in Secondary 1) |
| Area | Prefilled from Study preferences | Required |
| Parent or guardian name | blank | Required (secondary-school students are minors for this purpose) |
| Parent or guardian phone | blank | Required; Egyptian mobile format check; **never verified by call in the app**. A guardian **contact detail only**: it creates no account and gives the guardian no access to any record |
| Student's phone | blank | Optional |
| School | blank | Optional; free text |
| Note for the center | blank | Optional; 300 characters |
| Consent | unchecked | Required: "I agree that {center} can see these details to process my registration. Thanawia does not share them with anyone else." + link to the privacy notice |

No national ID, no photo, no address, no payment details. **Reuse of the profile:** prefilled values are **always shown for review** before submitting; nothing is sent from the profile without the student seeing it on the review page.

The registration card's explanation is repeated at the top: "Registration creates your record at {center} for {year}. It does not reserve a class seat."

## 4. Review (R3b)
A read-only summary of every value, the center and academic year, the **fee line** if any ("Registration fee: EGP 150. You pay this at the center. Thanawia does not take payments. The fee does not change your registration status."), what happens next ("The center reviews your registration. You'll see the result here and in Schedule."), and two actions: **Submit registration** (primary) and **Edit** (back to the form). Submitting shows a pending state on the button (no optimistic update): the result appears only after the server answers.

## 5. Result (R3c)
| Server answer | Screen |
|---|---|
| Accepted (`pending`) | "Registration submitted" + "The center will review it. You can view or edit it until then." + the date + **View registration** + (inside booking) **Continue booking**. It is **not** called "confirmed" |
| Already registered or applied | "You already have an application at {center} for {year}" + View registration (no new record) |
| Submission limit reached (after rejections) | "You've used all the submissions the center allows this year." + **Ask the center to allow another submission** (retry request) + Contact. Never a dead end |
| Window closed / center not accepting | The matching unavailable state (§8) |
| Validation refused by the server | Field errors shown inline on the form, values kept |
| Network or server error | "We couldn't submit your registration. Try again." with Try again; the draft is kept; **nothing is shown as submitted** |
| Duplicate tap / retry after a lost response | Idempotent: the same request returns the same record |

## 6. Status page (R3d), correction, rejection and resubmission
Shows the center, year, status badge (icon + text), **version number and the history of versions**, submitted date, the center's decision date and **reason** when rejected, the fee line and fee status (information only; it never changes the status), and the actions that fit the status.

### 6.1 Statuses and actions
| Status | Message | Actions |
|---|---|---|
| pending | "Registration pending. The center hasn't decided yet. You can edit it until then." | **Edit application**, Cancel registration (confirm dialog), Contact center |
| pending with the correction flag | "The center asked for a correction: {message}" | **Edit and resubmit for review**, Cancel, Contact center |
| confirmed | "Registered for 2026–2027" + fee status ("Fee due at the center: EGP 150" / "Fee received at the center on 3 Oct 2026") | Browse classes, **Edit contact details**, **Request a correction**, Cancel registration (with the effect on bookings explained), Contact center |
| rejected | "Registration not approved" + the reason | **Correct and resubmit** (new linked application, if the window is open and the submission limit is not reached), **Ask the center to allow another submission** (when the limit is reached), Contact center |
| canceled | "Registration canceled" + who | Submit a new registration (if open) |
| expired (past year) | "Registered for 2025–2026" | Register for {new year} when open |

### 6.2 Editing a pending application
Any field can be edited. **Saving creates a new version** (v2, v3 …); the status stays `pending`; the center is told the application was **updated**. The center's decision names the version it decided: if the student saves while staff are deciding, the server refuses the decision on the old version and the staff screen shows the latest (no approval or rejection is ever applied to data the student has since changed). A change is shown to the student only after the server has saved it (no optimistic update). Cancelling the edit keeps the saved version.

### 6.3 Return for correction
Staff may return an application with a message (R6 §4.1). The student is notified, edits and presses **Resubmit for review**; the flag clears and staff are notified. While the flag is set the center cannot confirm (it may still reject or cancel).

### 6.4 Rejection and resubmission
Rejection is **final for that application** and shows the reason. **Correct and resubmit** opens the form **prefilled from the rejected application**, flagged as a new application linked to it; the student reviews every value, can change anything, consents again and submits. It is allowed while the registration window is open and while the number of submissions of that student for that center and year is below the center's **configurable submission limit** (a center setting; the default is 3, RB-21). **A student is never permanently blocked from correcting a legitimate application:** when the limit is reached the screen offers **Ask the center to allow another submission** (a message to the center, the **retry request**). Staff answer it with **Allow another submission** (R6 §4.1), which adds one submission to that student's limit for that center and year, is audited and notifies the student; the student then uses **Correct and resubmit** as above. Until staff answer, the student sees "Waiting for the center to allow another submission" and the center's Contact action. The rejected application stays in the history and does not count as active, so the duplicate rule is unaffected.

### 6.5 After confirmation
**Contact details** (phones, school, note) can be edited directly (versioned; the center sees the change). **Name, grade, system and track** are corrected with **Request a correction** (the proposed values and a note); staff apply it with an audit entry (R6 §4.1) and the student is notified. Bookings are unaffected unless the correction changes eligibility, in which case the center decides.

**Cancel registration** (pending or confirmed) warns: "Your bookings at this center for {year} will also be canceled" and lists them; it needs confirmation and the server applies the cascade (plan §4.2). A student who is registered and books another class **never** sees the form again for the same center and year.

## 7. Where registration also appears
- **R4 booking flow:** step "Registration" appears only when needed (§R4 §5).
- **Schedule (R5):** a pending or rejected registration shows as an item in "Awaiting confirmation" / "Needs attention" so the student does not miss a decision.
- **Profile:** a "My registrations" list (center, year, status) opens R3d.

## 8. States
Loading (skeleton form or status), **unavailable** (window closed; center not enabled; no academic year defined; "Online registration isn't available for this center yet. Contact the center."), offline (form viewable from the draft but Submit disabled with the reason), error with Retry, session expired (Sign in again, draft kept), empty ("My registrations": "You haven't registered at any center yet" + "Explore centers").

## 9. Demo simulation (plan §10)
In demo builds the **complete** flow is local: form, review, submit, pending, edit with versions, simulated decisions (confirm, reject with a reason, return for correction, cancel) from the labelled **Demo controls** panel, correction and resubmission, and the effects on Schedule. Every screen carries the banner "**Demo simulation: nothing is sent and no money is collected.**" and the Demo chip, and the result says "**Demo only: nothing was sent to a center.**" Demo repositories import no network or messaging code and send no real request or notification; the controls are unreachable in release builds (DS-9).

## 10. Data and privacy (informational)
Server-side snapshot of the submitted form (`registrations.form`, versioned); readable by the student and by that center's staff only; account deletion removes the personal fields and keeps an anonymized record for the center's counts (RB-9). Consent text version and time are stored. `RegistrationRepository` returns `Result<Registration>`; statuses are a sealed type; the ViewModel never builds a status itself.

## 11. Accessibility
Labels and errors per field, error summary announced and focus on the first error, "I am" as a radio group, consent checkbox with a descriptive label, 48-dp targets, correct keyboard types (phone, name), form restored after rotation or app restart, 200% text without overflow, sticky action bar rules (T-3, snackbars above it).

## 12. Acceptance criteria
1. A signed-in, unregistered student can submit the form; a student with a pending or confirmed registration for that center and year never sees the form and cannot create a duplicate (UI and server).
2. Study preferences prefill the form and are shown on the review page; nothing is sent without review and consent.
3. After submit the status is **pending**, never confirmed; a failed submit shows an error and keeps the draft.
4. Each status and action of §6 renders; a pending application can be viewed and edited with versions; a decision on a stale version is refused; the correction flag blocks confirmation until resubmitted.
5. A rejection shows its reason; **Correct and resubmit** creates a new linked, prefilled application within the window and the configurable submission limit; at the limit the student can send a retry request and staff can allow another submission, so no legitimate student is permanently blocked; the duplicate rule still holds; canceling states its cascade.
6. Fees are described as paid at the center and **never affect the status**; "received" appears only when staff marked it.
7. All unavailable, loading, offline and error states of §8 exist.
8. The demo simulation is complete, labelled, sends nothing and is absent from release builds.
9. Nine size combinations pass; the View has no data access or formatting.
