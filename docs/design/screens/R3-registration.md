# R3 · Annual center registration (Gate 1 draft, Phase B)

| | |
|---|---|
| Status | **DRAFT for the owner's Gate 1 review (23 Nov 2026). Not approved. No code.** |
| Based on | `phase-b-plan.md` §3–§4, §6 · R1, R4 · S03 (study details) · PRD FR-9, FR-12 · the owner's reference (registration card only) |
| Screens | R3a Registration form · R3b Review · R3c Result and status · R3d Registration details (status page) |

## 1. Purpose
Create the student's **record at one center for one academic year**, once. It is separate from booking a class: registration does not reserve a seat. It can be completed from the Center profile **or inside the booking flow** (R4); both open the same screens.

## 2. Entry points and preconditions
- "Start registration" and the sticky "Register at this center" (R1), "Book your seat" when registration is needed (R4), "View registration" (status).
- **Signed-in account required** (RB-10). A guest is sent to Sign in and returned to the same place with the form's earlier input kept on the device only until they leave.
- The center must have **registration enabled** and the **window open** for the academic year; otherwise the screen shows the matching unavailable state (§8) and no form.
- **Already registered:** if the student has a `pending` or `confirmed` registration for this center and year, the form is **never shown**: the flow opens **R3d** (status) or, inside booking, **skips registration** (R4 §5). The check is made by the server on submit too (a duplicate is refused with "You are already registered").

## 3. Form (R3a)
Single scrolling form, **one page**, inline validation, English only. Fields (RB-9, minimum data):

| Field | Source | Rule |
|---|---|---|
| Student's full name | Account name, editable | Required; 2–80 characters |
| Grade, education system, academic track | **Prefilled from Study preferences**, editable here (changes also apply to this registration only, not silently to Study preferences) | Required; the S03 rules (track options follow grade and system; "Not decided yet" only in Secondary 1) |
| Area | Prefilled from Study preferences | Required |
| I am | Student / Parent or guardian | Required |
| Parent or guardian name | blank | Required when the student is under 18 (the grade implies it) or "Parent" is chosen |
| Parent or guardian phone | blank | Required when the above is required; Egyptian mobile format check; **never verified by call in the app** |
| Student's phone | blank | Optional |
| School | blank | Optional; free text |
| Note for the center | blank | Optional; 300 characters |
| Consent | unchecked | Required: "I agree that {center} can see these details to process my registration. Thanawia does not share them with anyone else." + link to the privacy notice |

No national ID, no photo, no address, no payment details. **Reuse of the profile:** prefilled values are **always shown for review** before submitting; nothing is sent from the profile without the student seeing it on the review page.

The registration card's explanation is repeated at the top: "Registration creates your record at {center} for {year}. It does not reserve a class seat."

## 4. Review (R3b)
A read-only summary of every value, the center and academic year, the **fee line** if any ("Registration fee: EGP 150. You pay this at the center. Thanawia does not take payments." and, under policy B, "Your registration is confirmed after the center receives the fee."), what happens next ("The center reviews your registration. You'll see the result here and in Schedule."), and two actions: **Submit registration** (primary) and **Edit** (back to the form). Submitting shows a pending state on the button (no optimistic update): the result appears only after the server answers.

## 5. Result (R3c)
| Server answer | Screen |
|---|---|
| Accepted (`pending`) | "Registration submitted" + "The center will review it" + the date + **View registration** + (inside booking) **Continue booking**. It is **not** called "confirmed" |
| Already registered | "You're already registered at {center} for {year}" + View registration (no new record) |
| Window closed / center not accepting | The matching unavailable state (§8) |
| Validation refused by the server | Field errors shown inline on the form, values kept |
| Network or server error | "We couldn't submit your registration. Try again." with Try again; the draft is kept; **nothing is shown as submitted** |
| Duplicate tap / retry after a lost response | Idempotent: the same request returns the same record |

## 6. Status page (R3d) and statuses
Shows the center, year, status badge (icon + text), submitted date, the center's decision date and **reason** when rejected, the fee line and fee status, and the actions that fit the status:

| Status | Message | Actions |
|---|---|---|
| pending | "Registration pending. The center hasn't decided yet." (+ "Awaiting fee" under policy B) | Cancel registration (confirm dialog), Contact center |
| confirmed | "Registered for 2026–2027" + fee status ("Fee due at the center: EGP 150" / "Fee received at the center on 3 Oct 2026") | Browse classes, Cancel registration (with the effect on bookings explained), Contact center |
| rejected | "Registration not approved" + reason | Contact center, Register again (if open) |
| canceled | "Registration canceled" + who | Register again (if open) |
| expired (past year) | "Registered for 2025–2026" | Register for {new year} when open |

**Cancel registration** warns: "Your bookings at this center for {year} will also be canceled" and lists them; it needs confirmation and the server applies the cascade (plan §4.2). A student who is registered and books another class **never** sees the form again for the same center and year.

## 7. Where registration also appears
- **R4 booking flow:** step "Registration" appears only when needed (§R4 §5).
- **Schedule (R5):** a pending or rejected registration shows as an item in "Awaiting confirmation" / "Needs attention" so the student does not miss a decision.
- **Profile:** a "My registrations" list (center, year, status) opens R3d.

## 8. States
Loading (skeleton form or status), **unavailable** (window closed; center not enabled; no academic year defined; "Online registration isn't available for this center yet. Contact the center."), offline (form viewable from the draft but Submit disabled with the reason), error with Retry, session expired (Sign in again, draft kept), empty ("My registrations": "You haven't registered at any center yet" + "Explore centers").

## 9. Demo mode
In demo builds the flow can be walked end to end, every screen labelled **Demo**, with the review page ending in "**Demo only: nothing was sent to a center.** No registration was created." The demo never shows a pending or confirmed registration as real; status pages can be reviewed from a clearly labelled "Demo status" picker available only in debug builds. Release builds refuse demo repositories (DS-9).

## 10. Data and privacy (informational)
Server-side snapshot of the submitted form (`registrations.form`, versioned); readable by the student and by that center's staff only; account deletion removes the personal fields and keeps an anonymized record for the center's counts (RB-9). Consent text version and time are stored. `RegistrationRepository` returns `Result<Registration>`; statuses are a sealed type; the ViewModel never builds a status itself.

## 11. Accessibility
Labels and errors per field, error summary announced and focus on the first error, "I am" as a radio group, consent checkbox with a descriptive label, 48-dp targets, correct keyboard types (phone, name), form restored after rotation or app restart, 200% text without overflow, sticky action bar rules (T-3, snackbars above it).

## 12. Acceptance criteria
1. A signed-in, unregistered student can submit the form; a student with a pending or confirmed registration for that center and year never sees the form and cannot create a duplicate (UI and server).
2. Study preferences prefill the form and are shown on the review page; nothing is sent without review and consent.
3. After submit the status is **pending**, never confirmed; a failed submit shows an error and keeps the draft.
4. Each status of §6 renders with its message and actions; canceling states the cascade.
5. Fees are described as paid at the center; "received" appears only when staff marked it.
6. All unavailable, loading, offline and error states of §8 exist.
7. Demo mode is labelled, sends nothing and is absent from release builds.
8. Nine size combinations pass; the View has no data access or formatting.
