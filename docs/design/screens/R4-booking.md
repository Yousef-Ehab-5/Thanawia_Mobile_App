# R4 · Booking a place in a group (Gate 1 draft, Phase B)

| | |
|---|---|
| Status | **DRAFT for the owner's Gate 1 review (23 Nov 2026). Not approved. No code.** |
| Based on | `phase-b-plan.md` §3–§5 · R2 (group selection), R3 (registration), R5 (Schedule) |
| Screens | R4a Review booking · R4b Result · R4c Booking details · (registration steps reuse R3) |

## 1. Purpose
Reserve **one place** in **one group** for the scope the group defines (one lecture, a month, or a course). A booking is a **request**: it is `pending` until a center decides (plan §4.2). It never claims a confirmed seat or a payment.

## 2. Flow
```
Book your seat (R2)
   │  signed out? → Sign in → back
   │  group still bookable?  (server re-check on submit, §8)
   ▼
 Registration needed for {center}, {year}?
   ├─ not registered   → R3 form → review → submit  (registration pending)   ┐
   ├─ registration pending → continue (booking waits for approval)           ├→ R4a Review booking → Submit → R4b
   ├─ registration confirmed → skip                                          │
   └─ rejected / closed / not enabled → blocked with the reason (§7)         ┘
```
Online groups at a **center** need that center's registration; online groups run by an independent teacher (RB-18) need none unless the group says so (the server's group record says whether registration is required: `requires_registration`).

## 3. Review booking (R4a)
A read-only summary: group (teacher, subject, grade), format (in person: center and branch; online: platform), **scope** ("Monthly package: December 2026"), days and times, start date (and end date for a course, or the chosen lecture date), the **price with its unit**, the fee line, registration status ("Registered for 2026–2027" / "Registration pending: this booking will wait for the center to approve it"), and the next-steps text: "The center confirms your booking. Until then it is pending and holds your place for 48 hours. You'll see the result here, in Schedule and in notifications." Fees: "Payment is arranged with the center. Thanawia doesn't take payments." Primary action **Submit booking request**; secondary **Change group**. A pending state on the button while the server answers (no optimistic update).

## 4. Result (R4b)
| Server answer | Screen |
|---|---|
| Accepted (`pending`) | "Booking request sent" + "Awaiting confirmation from {center}" + hold time + **View booking** + **Go to Schedule**. Not called confirmed or booked |
| Group became full | "This class is full now." + the group card updated to Full + **Choose another group**; **no booking exists** |
| Seat availability no longer confirmed / group closed or ended | "This class can't be booked right now." + reason + Contact |
| Already booked | "You already have a booking for this class" + View booking |
| Registration problem (rejected, canceled, closed) | Explains and links to R3d |
| Network or server error | "We couldn't send your request. Try again." Retry; the request key makes a retry safe (no double booking); a lost response is resolved by looking the request up on the next load |
| Session expired | Sign in again, selection kept |

## 5. Registration inside booking (and not asking twice)
- **Not registered:** after the group is chosen, the flow shows "Register at {center} first" with one sentence on the difference ("Registration is once a year; booking is per class") and opens R3. After the registration is **submitted** (pending), the flow continues to R4a with the notice that the booking waits for approval. Both records are created as **separate requests**: the registration (R3) and the booking (R4), in that order, in one guided flow.
- **Already registered (pending or confirmed) for that center and year:** the registration step is **skipped silently**; R4a shows "Registered for 2026–2027". The form is never shown again; the server refuses a duplicate registration.
- If the registration is later **rejected or canceled**, the dependent booking is rejected or canceled by the server with that reason and the student is notified (§9).

## 6. Booking details and statuses (R4c)
Shows group, scope, period, price and unit, status badge (icon + text), requested time, hold end (while pending: "Held until {time}"), the center's decision and **reason** (rejected or canceled), who canceled, and actions by status:

| Status | Actions |
|---|---|
| pending | Cancel request (confirm), Contact center. If waiting on registration: View registration |
| confirmed | View in Schedule, Add reminders (R5), Cancel booking (inside the window, RB-4; otherwise "Contact the center to cancel" with the Contact action) |
| rejected | Contact center, Choose another group |
| canceled | Book again (if still bookable) |
| completed (derived) | Book the next month / term when the center opens it |

Cancellation always asks for confirmation and states the effect ("Your place will be released"). Refunds and fees are not handled in the app (the screen says so, RB-4).

## 7. Unavailable and blocked states
Not enabled for this center/group (no agreement, RB-16; no confirming party, RB-18): "Online booking isn't available for this class yet" + Contact. Registration window closed or rejected: explained with the matching action. Capacity record stale or group full: the card states it in R2 and the button is disabled. Booking outside the group's open window: "Booking opens on {date}" / "Booking closed". Student's grade not allowed: server refusal with its message.

## 8. Concurrency and "someone took the last seat"
The client may show an older seat count; **only the server decides** (plan §5.2). A refusal because the group filled is a normal result (R4b), not an error: the card updates, the selection clears, the student is offered other groups, nothing is half-created. After a network failure the same idempotency key is reused, so the student never ends up with two bookings.

## 9. Notifications caused by booking changes (summary; R5)
Confirmed, rejected, canceled by the center, hold expired, registration decided: each creates an **in-app activity item** and, when push is available and permitted, a notification (B9). Wording is exact in R5 §5. The app never sends a notification for a demo booking.

## 10. Demo mode
Demo groups can be walked through R4a, ending in "**Demo only: nothing was sent to a center.** No booking was created." Demo seat numbers are fictional and labelled; no pending, confirmed or hold state is ever shown as real; debug-only "Demo status" views show each status for review. Release builds refuse demo data.

## 11. Loading and error states
Skeleton for the review and details; offline disables submit with a reason; "We couldn't load your booking" with Try again; empty "My bookings" ("No bookings yet" + "Explore teachers") in Schedule (R5).

## 12. Accessibility
The review is a plain list with headings; the pending button announces "Sending"; results are announced; status badges carry text and icon; focus returns to the result heading; 48-dp targets; 200% text wraps; sticky action rules and snackbars above the bar as elsewhere.

## 13. Acceptance criteria
1. A booking is created only on the server's acceptance, as `pending`; no screen calls it confirmed, booked or paid before a center confirms it (and "paid" never).
2. A student with a pending or confirmed registration never sees the registration form again; one without it is guided through R3 inside the flow, and the booking waits for approval.
3. Full, not confirmed, closed and ended groups cannot be submitted; a group that fills during the flow returns the "full now" result with nothing created.
4. A retry after a lost response never creates a second booking.
5. Every status of §6 renders with the right actions; cancellation states its effect; hold expiry produces the canceled state with its reason.
6. Scope (lecture, month or course) and the price unit are stated on the review and the details.
7. Demo flows are labelled and send nothing; unavailable, loading, offline and error states exist.
8. Nine size combinations pass; the View has no data access or formatting.
