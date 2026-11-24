# R4 · Booking a place in a group (Gate 1 draft, Phase B)

| | |
|---|---|
| Status | **DRAFT 3 for the owner's Gate 1 review (24 Nov 2026), updated with the owner's decisions of 23 and 24 Nov (plan §0). Not approved. No code beyond the B1 demo foundation.** |
| Based on | `phase-b-plan.md` §3–§5 · R2 (group selection), R3 (registration), R5 (Schedule) |
| Screens | R4a Review booking · R4b Result · R4c Booking details · (registration steps reuse R3) |

## 1. Purpose
Reserve **one place** in **one booking period** of one group: a **month** or a **course** (a single lecture only where a center enables it, default off). A booking is a **request**: it is `pending` until center staff decide (plan §4.2). It never claims a confirmed seat or a payment.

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
A read-only summary:
- Group (teacher, subject, grade), format (in person: center and branch; online: platform).
- **The booking period and exactly what it includes:** "Monthly package: December 2026", **"8 sessions"**, first and last date, and **See all sessions** (the full dated list, Africa/Cairo, 12-hour). The seat is reserved **for this period only**.
- The **price with its unit** and the fee line ("Fee due at the center"); registration status ("Registered for 2026–2027" / "Registration pending: this booking will wait for the center to approve it").
- **Two exact times:** "**Held until** {date, time} if the center hasn't decided" (the hold end, default 48 hours, never later than the period's booking deadline) and "**You can cancel in the app until** {date, time}" (24 hours before the period's first session; if the first session is moved, both are updated and you are told).
- Next steps: "The center confirms your booking. You'll see the result here, in Schedule and in notifications." "Payment is arranged with the center. Thanawia doesn't take payments."

Primary action **Submit booking request**; secondary **Change group or period**. A pending state on the button while the server answers (no optimistic update).

## 4. Result (R4b)
| Server answer | Screen |
|---|---|
| Accepted (`pending`) | "Booking request sent" + "Awaiting confirmation from {center}" + "Held until {date, time}" + **View booking** + **Go to Schedule**. Not called confirmed or booked |
| Seats ran out for the period | "No seats are left through Thanawia for this period." + the period updated + **Choose another period or group** + **Contact center** (the center may still have places through other channels); **no booking exists** |
| Seat availability no longer confirmed / group closed or ended | "This class can't be booked right now." + reason + Contact |
| Already booked, or an overlapping period of the same group | "You already have a booking for this class in these dates" + View booking |
| Period closed, not open yet, or joining closed | "Booking for this period is closed" / "opens on {date}" |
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
| pending | Cancel request (any time), Contact center; "Held until {date, time}" (an expired hold reads "Expired" and offers Request again). If waiting on registration: View registration |
| confirmed | View in Schedule, Add reminders (R5), **Cancel booking** until the shown deadline; after it, or once the period has started: "Contact the center to cancel" + the Contact action |
| rejected | The reason, Contact center, Choose another period or group |
| canceled | Who canceled and why; Book again (if still bookable) |
| completed (derived) | **Renew** for the next period when it is open; otherwise nothing |

**Renewals and courses already started:** each month is a separate booking with its own deadline; there is **no automatic renewal**. **Renew** (on a confirmed month, from the day the next month opens, default 14 days before it starts) opens the next period's review as a **new request**. Canceling the next month never touches the current one. Once a period has started it cannot be canceled in the app; a course that has started likewise. Canceling always asks for confirmation and states the effect ("Your place for {period} will be released"). Refunds and fees are not handled in the app (the screen says so, RB-4).

## 7. Unavailable and blocked states
Not enabled for this center or group (no written agreement, RB-16; no designated representative, RB-18): "Online booking isn't available for this class yet" + Contact; **real bookings stay disabled until fulfillment is established (D1)**. Registration window closed or rejected: explained with the matching action. Quota not confirmed, no seats through Thanawia or period closed: shown in R2 and the button is disabled. **A stale or missing quota confirmation blocks new requests only; it never hides or changes a confirmed booking, its sessions or its Schedule entries.** Student's grade not allowed: server refusal with its message.

## 8. Concurrency and "someone took the last seat"
The client may show an older count; **only the server decides** (plan §5.4, per booking period, under a lock; expired holds count as free at read time). A refusal because the period's seats ran out is a normal result (R4b), not an error: the period updates, the selection clears, the student is offered other periods or groups, nothing is half-created. After a network failure the same idempotency key is reused, so the student never ends up with two bookings.

## 9. Notifications caused by booking changes (summary; R5)
Confirmed, rejected, canceled by the center, hold expired, registration decided: each creates an **in-app activity item** and, when push is available and permitted, a notification (B9). Wording is exact in R5 §5. The app never sends a notification for a demo booking.

## 10. Demo simulation (plan §10)
The whole booking journey is demonstrable **locally**: group, period, review, submit, pending with a hold end, simulated decisions from the labelled **Demo controls** (confirm, reject, cancel by the center, expire the hold, change a session, advance the demo clock), the booking appearing in Schedule, a **Renew** request, and cancellation inside and after the deadline. Every screen carries "**Demo simulation: nothing is sent and no money is collected.**"; results say "**Demo only: nothing was sent to a center.**"; demo quotas and seat numbers are fictional and labelled. **No real request, payment or notification exists:** the demo implementations import no network or messaging code and never call the operating system; reminders appear only as in-app "Demo notification" items. Release builds refuse demo data and the controls.

## 11. Loading and error states
Skeleton for the review and details; offline disables submit with a reason; "We couldn't load your booking" with Try again; empty "My bookings" ("No bookings yet" + "Explore teachers") in Schedule (R5).

## 12. Accessibility
The review is a plain list with headings; the pending button announces "Sending"; results are announced; status badges carry text and icon; focus returns to the result heading; 48-dp targets; 200% text wraps; sticky action rules and snackbars above the bar as elsewhere.

## 13. Acceptance criteria
1. A booking is created only on the server's acceptance, as `pending`; no screen calls it confirmed, booked or paid before a center confirms it (and "paid" never). The hold end is shown; an expired hold is **excluded from availability and from every booking and confirmation check at read time**, shown as **Expired** (never as awaiting) and not confirmable, even before cleanup has run.
2. A student with a pending or confirmed registration never sees the registration form again; one without it is guided through R3 inside the flow, and the booking waits for approval.
3. Periods that are closed, not open, not confirmed or without seats cannot be submitted; seats that run out during the flow return the "no seats left through Thanawia" result with nothing created; availability and overlap checks use the applicable period.
4. A retry after a lost response never creates a second booking.
5. Every status of §6 renders with the right actions; cancellation states its effect and the **exact deadline is shown before booking**; hold expiry produces the canceled state with its reason; renewal and started courses behave as §6.
6. The period, its session count and list, and the price unit are stated on the review and the details.
7. The demo simulation is complete, labelled and sends nothing; unavailable, loading, offline and error states exist.
8. Nine size combinations pass; the View has no data access or formatting.
