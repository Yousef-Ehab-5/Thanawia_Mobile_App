# R2 · Teacher profile v2 (Gate 1 draft, Phase B)

| | |
|---|---|
| Status | **DRAFT for the owner's Gate 1 review (23 Nov 2026). Not approved. No code.** |
| Supersedes | S07 (Teacher profile) **in part**, only if approved: the location card and schedule/price blocks become a group picker with a booking summary. Header, About, verified data, Contact, Directions and demo rules of S07 are kept. |
| Based on | The owner's reference image · `phase-b-plan.md` · S07, S07-S08 addendum · R3, R4 · FR-1, FR-4, FR-13 |

## 1. Purpose
A student chooses how they want to learn (in person or online), sees the groups the teacher runs in that format with their real schedule, verified seats and price, selects one, understands exactly what they are booking, and starts the booking (R4).

## 2. What is taken from the reference, and what is not

| Reference element | Decision |
|---|---|
| Photo, name, subject and grades | **Kept** (placeholder photo until D6) |
| Rating, review count, "12 years teaching" | **Left out** (owner decision) |
| Short biography | **Kept** (the teacher's "About", only when present) |
| "Watch a sample lesson" | **Left out** (video lessons are out of scope) |
| In person / Online selector | **Kept** (segmented control) |
| "Choose your group" selectable cards with seats, price and a radio indicator | **Kept** |
| "Schedule reminders included" row | **Shown only when reminders are implemented for that booking** (B6, R5): "You can turn on lecture reminders after your booking is confirmed." Otherwise **omitted** |
| "Selected: {center}, Sunday, Nov 22 · EGP 120" summary | **Kept** as the booking summary (§6), with the booking scope stated |
| Sticky "Book your seat" | **Kept**, enabled only for a valid selection |
| Bookmark and share icons | **Left out** |

## 3. Layout
```
 ← Teacher profile
 [photo]  Mariam Adel [Demo]
          Physics · Secondary 2 & 3
 About text (2 lines, expandable)
 ┌ In person | Online ┐        segmented control
 Choose your group
 ┌ ◉ Horizon · Shoubra branch ─────────────────────────┐   selected: 2-dp primary border + filled radio
 │ Secondary 3 · Sun & Tue · 4:00–5:30 PM              │
 │ Starts 6 Dec 2026                       [8 seats left]│
 │ EGP 120 / lecture                                   │
 └─────────────────────────────────────────────────────┘
 ┌ ○ Horizon · Ain Shams branch ───────────────────────┐
 │ …                                           [Full]  │   dimmed, not selectable
 └─────────────────────────────────────────────────────┘
 ┌ Your booking ───────────────────────────────────────┐
 │ Monthly package · Horizon, Shoubra branch           │
 │ Sunday and Tuesday, 4:00–5:30 PM from 6 Dec 2026    │
 │ EGP 120 / lecture (paid at the center)              │
 │ Needs your registration at Horizon for 2026–2027    │
 └─────────────────────────────────────────────────────┘
 [ Book your seat ]                                       sticky
```

## 4. Behavior
- **Format selector:** In person shows groups held at branches (grouped by center and branch); Online shows online groups. **Switching the format updates the list and clears a selection that does not belong to the new format** (the summary and the button return to their unselected state). The default format is the one the student last used on this teacher, else In person when the teacher has in-person groups, else Online. A format with no groups is shown disabled with "No online groups yet" / "No in-person groups yet".
- **Group card (in person):** center and branch (center name opens the center profile on that branch); grade(s); days and times (12-hour, Saturday first, Africa/Cairo); starting date and, for courses, the end date; verified seats for **that group**; exact price with its **billing unit** ("/ lecture", "/ month", "/ course").
- **Group card (online):** "Live online class" and the **platform** (for example a named app) **only when the group records it**; the joining link is never shown before a booking is confirmed; same grade, days, times, start date, seats and price.
- **Selecting a group** (tap anywhere on the card; radio indicator) highlights it with a primary border and a check; only one at a time. **Full**, **not confirmed**, **closed** and **ended** groups are shown but cannot be selected, with the reason in text and an icon (never color alone).
- **Grade:** groups outside the student's grade are shown after the matching ones with their grade label (the student may book another grade only if the group says so; the server decides).
- **Deep link and class cards:** opening this screen from a Center profile "Select class" preselects that group if it is still bookable; otherwise nothing is selected and a notice explains why ("This class is full now.").

## 5. Booking scope (always explicit)
Each group has exactly one booking scope, shown in the card and the summary:

| Scope | Wording | What the student reserves |
|---|---|---|
| Single lecture (only where the group enables drop-in seats, RB-7) | "One lecture" + the date chosen from the group's upcoming sessions | One seat for one session |
| Monthly package | "Monthly package: {month}" | A seat in every session of that month |
| Full course | "Full course: {start} to {end}" | A seat for the whole course |

The price shown always names its unit; the summary states "You are booking {scope}". A group never mixes scopes; the unit and the scope must agree (the data layer rejects a group where they do not).

## 6. Booking summary
Shown once a group is selected. It reflects the **actual selection**: scope, center/branch or "Online · {platform}", days, times, start date, the price with its unit, and **what is still needed** ("Needs your registration at {center} for {year}" when not registered; "Registered for {year}" when registered; "Registration pending: your booking will wait for approval"). It also says **what happens next**: "The center confirms your booking. Until then it is pending and holds your place for 48 hours" (the number comes from the hold setting). It never says "reserved", "booked" or "paid".

## 7. Sticky action
"Book your seat": disabled until a bookable group is selected (reason shown above the button when none is selected: "Choose a group to continue"). Pressing it starts the booking flow (R4): sign-in if needed → registration if needed and not yet done → review → submit. Messages float above the bar (G0-19). Contact and Directions: kept from S07 (Contact for the teacher or the center when authorized, Directions for in-person groups' branches), placed under the header as outline buttons; disabled with the demo note for demo listings.

## 8. States
| State | Screen |
|---|---|
| Loading | Skeleton: header, segmented control, two group cards |
| No groups at all | "No groups listed yet" · "This teacher's classes are shown for information. Contact to ask about places." (the teacher's verified schedule and price blocks of S07 remain as information) |
| Groups exist but booking is not enabled (no agreement, RB-16, or no confirming party, RB-18) | Cards shown as information; the button reads "Booking isn't available yet" (disabled) with "Contact" |
| A group filled while viewing | Pull-to-refresh or booking submit returns "This class is full now" (R4 §8); the card updates to Full; the selection clears |
| Seat availability not confirmed | Card disabled with "Seat availability not confirmed. Ask the center." |
| Error | Full-page error with Try again; a failed seat refresh keeps the page and shows a message above the bar |
| Offline | "You're offline" with Try again; booking is disabled |

## 9. Accessibility
The format selector is a two-option segmented control (selected state announced). The group list is a single-choice group ("Choose your group, radio group"); each card is one item with a full sentence and its state ("selected", "full, not available"). Selecting and format changes are announced ("Online selected. 2 groups."; "Group selected: Sunday and Tuesday, 4 PM, 8 seats left"). Focus moves to the summary after a selection only for screen-reader users who request it; otherwise focus stays on the card. 200% text: cards stack their lines, the summary wraps, the bar goes to the end of the content (T-3).

## 10. Data and display (informational)
`ClassGroup` (offering + capacity, scope, billing unit, start and end dates, platform, `acceptsBookings`) with `GroupAvailability` (sealed: `Seats(n)`, `Full`, `NotConfirmed`). `TeacherProfileData` gains `formats`, `groups` per format, `selectedGroupId`, `bookingSummary`. The ViewModel owns the selection and clears it when the format changes; the display layer builds every string; the View renders only.

## 11. Acceptance criteria
1. In person and Online each show only their own groups; switching clears an incompatible selection and resets the summary and button.
2. Every group card shows grade, days, times, start date, seats for that group, and the price with its billing unit; online cards show a platform only when recorded.
3. Full, not confirmed, closed and ended groups are visible, explained and not selectable; "Book your seat" is disabled without a valid selection.
4. The summary reflects the selected group and states the booking scope; it never claims a reservation, payment or reminder that does not exist.
5. No rating, review, experience, video, bookmark or fake availability appears; demo groups are labelled Demo and disabled for real submission.
6. A group that fills meanwhile is handled (R4 §8) without a crash or a false success.
7. Nine size combinations pass; snackbars above the bar; the View has no data access or formatting.
8. Contact and Directions behave as in Steps 5.1 and 5.2.
