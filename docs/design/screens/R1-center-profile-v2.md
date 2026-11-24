# R1 · Center profile v2 (Gate 1 draft, Phase B)

| | |
|---|---|
| Status | **DRAFT 3 for the owner's Gate 1 review (24 Nov 2026), updated with the owner's decisions of 23 and 24 Nov (plan §0). Not approved. No code.** |
| Supersedes | S08 (Center profile) and the F8 amendment **in part**, only if approved: the layout, the tabs and the sticky action. Branch selector, Contact, Directions, verified data and demo rules of S08 are kept. |
| Based on | The owner's reference image (visual direction) · `phase-b-plan.md` · S08, F8, S07-S08 addendum · design system · PRD FR-1, FR-4, FR-13 |
| Depends on | R3 (registration), R4 (booking), plan §4–§5 (statuses, seats), new Gate 0 components (§12) |

## 1. Purpose
A student sees what a center offers, whether registration is open, what they have already done there, and which classes have verified seats. They can register once for the year and then choose classes (booking is done on the Teacher profile, R2).

## 2. What is taken from the reference, and what is not

| Reference element | Decision |
|---|---|
| Cover image, name, location | **Kept** (neutral placeholder cover until photos are authorized, D6) |
| Rating and review count | **Left out** (owner decision) |
| Directions and Contact buttons under the header | **Kept**, with the existing verified-channel sheet, the destination rules and demo disabling. They move out of the sticky bar |
| "Annual registration" card (year, explanation, fee, Start registration) | **Kept**, with the real states in §4 |
| Tabs Classes / Teachers / About | **Kept** (§5–§7) |
| Grade dropdown on Classes | **Kept**; defaults to the student's grade (Study preferences) |
| Class card: subject, teacher, time, seats, branch and format, price/unit, "Select class" | **Kept**; seats only when verified (§5.2) |
| "Annual registration does not reserve a class seat" | **Kept** (plain wording, §3) |
| Sticky "Register at this center" | **Kept**, changes with the student's state (§4.2) |
| Bookmark and share icons | **Left out** (Saved and the bookmark are removed from the product, 24 Nov 2026; share: not in V1) |
| Branch selector | **Added back** (the reference omitted it; FR-1 requires it): under the name, as in S08 |

## 3. Registration versus booking (explained in the screen)
Short text in the registration card and again in the registration flow:

> **Registration** creates your record at this center for the academic year. It is done once a year.
> **Booking** reserves a place in one class. You book each class separately.
> Registration does not reserve a class seat.

## 4. The registration card and the sticky action

### 4.1 Layout
```
┌ pale blue card (primarySoft, radius 12) ───────────────┐
│ 📋  Annual registration                                 │ titleMedium
│     Academic year 2026–2027                             │ bodyLarge
│     Register once online to join this center for the    │ bodyMedium
│     year. You don't need to visit to fill in the form.  │
│     Registration fee: EGP 150 (paid at the center)      │ chip, only if a fee applies
│     [ Start registration ]                              │ outlined button
└─────────────────────────────────────────────────────────┘
```
The fee line appears only when the center's settings record a fee, and says it is **collected by the center, outside the app** (pilot policy: confirm now, fee due at the center, plan §4.3): "paid at the center". The fee never changes the registration status; the app never says the fee was paid unless staff marked it received.

### 4.2 States (card and sticky bar change together; both open the same flow, R3)

| Student state | Card shows | Card action | Sticky bar |
|---|---|---|---|
| Signed out | Same card | "Start registration" opens **Sign in**, then returns here | "Register at this center" (opens Sign in first) |
| Not registered, window open | Year, explanation, fee | **Start registration** | **Register at this center** |
| Pending | "Registration pending" + date submitted + "The center will review your registration. You can edit it until then." + fee note if due. With the correction flag: "The center asked for a correction." | "View registration" (or "Correct and resubmit") | "View registration" (secondary style) |
| Confirmed | "Registered for 2026–2027" (check icon) + fee status line if relevant | "View registration" | "Browse classes" (switches to Classes) |
| Rejected | "Registration not approved" + the center's reason | "Contact center" · "Correct and resubmit" (a new, prefilled application) if the window is open and the attempt limit is not reached | "Correct and resubmit" or "Contact center" |
| Canceled | "Registration canceled" | "Register again" if open | same |
| Registration window closed | "Registration for 2026–2027 is closed" + dates | none | disabled with the reason |
| Center not accepting registrations yet (no agreement, RB-16, or flag off) | "Online registration isn't available for this center yet." + "Contact the center" | none | none; the Contact bar remains |
| Past year only | "Registered for 2025–2026" + "Registration for the new year isn't open yet" or Start | as the window | as the window |
| Demo center | Card labelled **Demo**; action opens the flow's **Demo** mode (R3 §9), never a real submission | | |
| Status unavailable (offline, error) | "We couldn't load your registration status." + Retry; the registration action is disabled meanwhile | Retry | disabled |

## 5. Classes tab
- **Grade filter** (dropdown sheet, one choice or "All grades"), default the student's grade; the choice is local to this screen.
- **One card per group at the selected branch** (extends F8's offering card), ordered by most recently verified teacher, then name, then group:
```
┌────────────────────────────────────────────────────────┐
│ ⚛  Physics · Mariam Adel  [Demo]                       │
│    Secondary 3 · Sun & Tue · 4:00–5:30 PM              │
│    📍 In person · Shoubra branch                       │
│    Next period: Dec 2026 · 8 sessions                  │
│    [8 seats available through Thanawia]                │
│    EGP 800 / month                    Select class ›   │
│    Schedule, price and seats last verified 8 Nov 2026  │
└────────────────────────────────────────────────────────┘
```
- **Format:** "In person · {branch}" or "Online · {platform}" (platform and joining method only when the group records them).
- **Next period:** the next **open booking period** of the group (a month or a course, with its session count, plan §5A); a group with no open period shows "Booking opens on {date}" or "Booking closed".
- **Seats (§5.2):** under the **seat quota model** (plan §5.2, Model Q, the pilot default) the chip reads **"{n} seats available through Thanawia"** and, at zero, **"No seats left through Thanawia"** with **Contact center** (the app never says the class is full or shows the center's total, because other enrollments are not counted). Only a group on the optional **shared inventory** model (Model S, owner approval needed) may read "{n} seats left" or "Full", and only while reconciled. "Seat availability not confirmed" when the verification is not fresh (reason shown, "Select class" disabled, Contact center offered). No "few seats left" thresholds.
- **Price:** exact verified price with its **billing unit** ("/ month", "/ course", and "/ lecture" only where single lectures are enabled); "Price not available" when unverified (as T-4).
- **Select class** opens the **Teacher profile (R2)** with this group preselected (not the booking directly).
- A note under the list: "Annual registration does not reserve a class seat. Choose a class to book a place."
- **Empty:** "No classes listed at this branch yet" · "We're adding verified classes for this branch." (as F8). **Empty after filtering:** "No classes for {grade} at this branch" + "Show all grades".

### 5.2 Seat display rules (FR-4 extended)
A number is shown **only** for a pool Thanawia can account for completely (plan §5): the center's **seat quota** for Thanawia, confirmed within 14 days, or a reconciled shared inventory (7 days). It is computed by the server, labelled "as of {time loaded}", never a guess and never a cached number presented as live; pull-to-refresh and re-opening reload it, and booking re-checks on the server.

## 6. Teachers tab
The existing teacher rows of S08 (photo placeholder, name, subject, "From EGP X at this branch"), each opening the Teacher profile on this branch. Same ordering and "See all" rules as S08 §4.5. Empty: "No teachers listed at this branch yet."

## 7. About tab
Description; address and verified opening information (F8, unchanged rules); **facilities** only when the center's record has verified facilities (a list of plain labels such as "Air-conditioned rooms"; nothing is invented, the section is hidden otherwise); the center's contact channels as information (numbers only through the contact sheet); "Branch information last verified {date}". Empty: "We're adding information about this center."

## 8. Header (above the tabs)
Cover (placeholder 3:1) · name + Demo chip · area of the selected branch · description (2 lines, expandable) · **branch selector** (several branches) · address and opening row · **Directions** and **Contact** buttons (disabled with the demo note for demo listings; hidden or explained as in S08 §4.7). Switching the branch updates the header, the Classes tab, the Teachers tab, the address, Directions and Contact together (FR-1). The registration card is **per center, not per branch**; the Classes tab shows the selected branch's groups.

## 9. Sticky bar
Fixed at the bottom, or at the end of the content when taller than 35% of the screen (T-3). Messages (snackbars) float above it (G0-19). Safe areas, keyboard and 200% text as before.

## 10. Loading, error, unavailable
- **Loading:** skeleton for cover, name, card and three class cards.
- **Error:** full-page "Something went wrong" with Try again (profile); **registration status failing alone** keeps the page and shows the status error in the card (§4.2).
- **Offline:** "You're offline" with Try again; nothing saved is claimed.
- **Center or branch no longer listed:** the S08 rules (C-5) apply unchanged.

## 11. Accessibility
Reading order: header, branch selector, Directions, Contact, registration card, tabs, tab content, sticky action. Tabs are a tab list ("Classes, tab, 1 of 3, selected"). Each class card is one item with a full sentence ("Physics, Mariam Adel, Secondary 3, Sunday and Tuesday 4:00 to 5:30 PM, in person, Shoubra branch, December 2026 with 8 sessions, 8 seats available through Thanawia, 800 Egyptian pounds per month, last verified 8 November 2026. Demo listing."). Status changes (for example after registering) are announced. 48-dp targets; no truncation at 200% text.

## 12. New design-system components (Gate 0 amendment)
Tab bar (3 tabs, underline selection), registration status card (pale blue, status icon), seat indicator chip, status badge (pending, confirmed, rejected, canceled, full) with icon + text (never color alone), grade filter dropdown button. All built from existing tokens.

## 13. Data and display (informational)
`CenterProfile` gains: `RegistrationPolicy` for the current academic year (open window, fee amount and who collects it, enabled flag), optional verified `facilities`. `AvailableClass` gains `seats` (a sealed type: verified count, full, not confirmed), `format` and `platform`. The student's `Registration` comes from `RegistrationRepository`. Display builders produce all strings; the View formats nothing.

## 14. Acceptance criteria
1. Each state of §4.2 renders correctly and the card and sticky bar agree; both entry points open the same flow.
2. No rating, review, experience, video or bookmark appears.
3. Seat wording follows the inventory model ("{n} seats available through Thanawia" / "No seats left through Thanawia" for the quota model); a count appears only with a fresh verification; "not confirmed", closed and ended periods disable "Select class"; the center's total is never shown unless reconciled.
4. Switching branches replaces classes, teachers, address, Directions and Contact together and leaves the registration card unchanged.
5. A signed-in student already registered (pending or confirmed) is never asked to register again.
6. Demo center: every label says Demo, actions are demo-only, nothing is sent.
7. Loading, empty, error, offline and unavailable states exist for the page and for the registration status.
8. Nine width and text-size combinations (393/360/320 dp at 100/130/200%): no overflow, truncation or overlap; snackbars above the bar.
9. Contact and Directions behave exactly as in Steps 5.1 and 5.2.
10. The View has no data access or formatting (ADR-001).
