# R5 · Schedule tab, reminders and notifications (Gate 1 draft, Phase B)

| | |
|---|---|
| Status | **DRAFT 3 for the owner's Gate 1 review (24 Nov 2026), updated with the owner's decisions of 23 and 24 Nov (plan §0). Not approved. No code beyond the B1 demo foundation.** |
| Supersedes | S10 (Saved) is **withdrawn** (owner decision, 24 Nov 2026). |
| Based on | `phase-b-plan.md` · R3, R4 · PRD FR-3 (Schedule display), FR-8, FR-12 · design system |

## 1. Purpose
One place to see **what the student has confirmed**, **what is waiting for a center**, and **what needs attention**, with lecture reminders and booking-change notifications **only where they truly work**.

## 2. Navigation change
Tabs become **Home · Explore · Schedule · Profile** (calendar icon, label "Schedule"). The route `/saved` and the Saved placeholder are removed. **There is no Saved list, bookmark or favorites feature anywhere in the planned experience** (owner decision on RB-13, 24 Nov 2026): the bookmark and Saved are removed, favorites are not relocated into Profile, and Phase 8 no longer includes them. The bottom navigation rules (floating bar, labelled or icon-only by width, keyboard traversal, back behavior) are unchanged. PRD §8 and the reference "Saved" are amended accordingly (amendments document).

## 3. Layout
```
 Schedule
 ┌ Needs attention (only when something does) ──────────┐
 │ ⚠ Registration not approved · Horizon                 │ → R3d
 └──────────────────────────────────────────────────────┘
 Upcoming                                    (Africa/Cairo)
 Today
 ┌ 4:00–5:30 PM · Physics · Mariam Adel ────────────────┐
 │ In person · Horizon, Shoubra branch   [Confirmed]     │ → R4c
 └──────────────────────────────────────────────────────┘
 Tomorrow · Tue 24 Nov
 ┌ 6:00–7:30 PM · English · Online (Zoom) ... ──────────┐
 Awaiting confirmation (2)                       ← separate section, never mixed with confirmed
 ┌ Physics · Mariam Adel · Dec monthly   [Pending]       │
 Past and canceled                               ← collapsed by default
```
- **Confirmed sessions** are the **stored session list of the booked period** (plan §5A.2), grouped by date (Today, Tomorrow, then "Sun 29 Nov"), sorted by start time, in **12-hour Africa/Cairo** time (FR-3). A monthly booking shows every session of that month; a course booking every session of the course; a single-lecture booking (disabled by default) its one date. If the center cancels, moves or adds a session, the list updates and the student is notified. Sessions in the past move to "Past".
- **An expired hold is never shown as awaiting.** A pending request whose hold has ended is shown as **"Expired"** (derived at read time, whether or not the cleanup job has run), leaves "Awaiting confirmation" for "Past and canceled" with **Request again**, and appears in no count of pending items.
- **Expired verification never hides confirmed bookings:** a stale seat-quota confirmation blocks only **new** requests (R2, R4); confirmed bookings, their sessions and their Schedule entries are unaffected.
- **Pending** bookings and registrations appear **only** in "Awaiting confirmation" with their status badge and hold time; they are **never** shown as scheduled sessions and never trigger reminders.
- **Rejected and canceled** items appear in "Past and canceled" with the reason.
- Tapping an item opens its details (R4c or R3d). A session row for an **online** class shows the platform; the **joining link** appears **only for confirmed bookings** and only when the center provided one.
- A short **calendar strip is not part of this phase**; the list is the schedule. (A month calendar and "add to phone calendar" are deferred.)

## 4. States
| State | Screen |
|---|---|
| Signed out | "Sign in to see your schedule" · "Your confirmed classes and booking requests appear here." · **Sign in** · **Explore teachers** |
| Signed in, nothing yet | Empty: "No classes yet" · "When a center confirms your booking, it appears here." · **Explore teachers** |
| Loading | Skeleton rows |
| Error | "We couldn't load your schedule." · Try again; items last loaded are **not** shown as current |
| Offline | "You're offline." · Try again; **already scheduled reminders still fire** (§6); the list says it may be out of date and shows when it was last loaded |
| Demo build | The simulated journey only (plan §10): demo bookings and sessions, every row labelled **Demo** and the banner "Demo simulation: nothing is sent and no money is collected."; **no reminder or notification is scheduled with the operating system**; reminders appear as in-app "Demo notification" previews in Activity |

## 5. Notifications

### 5.1 Two kinds, kept separate
1. **Lecture reminders** (local, on the device): "Physics with Mariam Adel starts at 4:00 PM at Horizon, Shoubra branch." Offered only for **confirmed** bookings.
2. **Booking-change notifications** (from the server): booking confirmed, rejected, canceled by the center, hold expired, registration approved, rejected or canceled, group time or place changed, fee marked received.

### 5.2 Exact wording (English)
| Event | Title | Body |
|---|---|---|
| Registration confirmed | Registration confirmed | You're registered at {center} for {year}. |
| Registration rejected | Registration not approved | {center} couldn't approve your registration. {reason} |
| Booking confirmed | Booking confirmed | {center} confirmed your place in {subject} with {teacher}. |
| Booking rejected | Booking not confirmed | {center} couldn't confirm your booking. {reason} |
| Booking canceled by center | Booking canceled | {center} canceled your booking for {subject}. {reason} |
| Hold expired | Booking request expired | No decision was made in time, so your request for {subject} was canceled. |
| Schedule changed | Class time changed | {subject} with {teacher} now runs {days} at {time}. |
| Reminder | {subject} starts soon | Starts at {time} at {place}. |
No payment, "reserved" or "paid" wording appears in any notification.

### 5.3 Reminder behavior (local)
Default **1 hour before** each confirmed session, options 30 minutes, 3 hours, off (RB-12); set per booking and as a global default in Profile → Notifications. Reminders are **scheduled on the device from the confirmed bookings' session lists**, rescheduled when a session changes, **removed when a booking is canceled or ends**, and **never created for pending, rejected or demo bookings**. Until real bookings exist (B7+), only the **pure planning rules and the in-app preview** are built (B6); the operating-system adapter is built and verified with real notifications in B9. They use Africa/Cairo time and survive restart. **The UI promises reminders only after they are implemented and tested (B6); before that, the "reminders" row of the reference is omitted.** Limits stated in Profile → Notifications: the phone's battery and notification settings can delay or block them.

### 5.4 Permissions and settings
Notification permission is requested **in context** (when the student first turns on a reminder or after a first confirmed booking), with a short reason, never at launch. If denied: Schedule shows "Notifications are off for Thanawia. Turn them on in your phone settings to get reminders." with an **Open settings** action; the in-app activity list still works. Profile → Notifications shows each channel (Reminders, Booking updates) and the timing.

### 5.5 Reliable record: in-app activity
Every booking-change event is stored server-side and shown in an **Activity** list (Schedule header action, bell icon with an unread dot), so a missed push never loses information. Push (B9) is an extra, not the only way to learn about a decision.

## 6. Technical notes (informational, subject to dependency verification)
Local reminders need a notification package and timezone handling; push needs a push service, device tokens, Android 13+ notification permission, and for iOS an Apple Developer account and APNs setup (decision D7). **Each package follows the dependency verification procedure and the owner's approval before it is added.** Exact-alarm permissions are avoided if inexact scheduling is acceptable (reminders may fire within a short window); this is a verification item.

## 7. Accessibility
Date headings are headings; each session row is one item with a full sentence ("Today, 4:00 to 5:30 PM, Physics with Mariam Adel, in person, Horizon, Shoubra branch, confirmed"); status uses icon and text; the Activity list announces new items; Schedule empty and signed-out states have clear actions; 200% text wraps; the floating navigation never covers the last row.

## 8. Acceptance criteria
1. The tabs read Home / Explore / Schedule / Profile everywhere (routes, tests, labels, documents); Saved and the bookmark are gone from the product and no favorites feature remains.
2. Only confirmed bookings produce scheduled sessions, taken from the booked period's stored list; pending items appear only under "Awaiting confirmation"; rejected and canceled under "Past and canceled".
3. Times follow FR-3 in Africa/Cairo; online joining links appear only for confirmed bookings.
4. Reminders are scheduled only for confirmed, non-demo bookings, removed on cancel, never promised before implemented; **the demo simulation never calls the operating system**.
5. The notification wording of §5.2 is used; no payment or "reserved" wording.
6. Permission is requested in context; denial is handled with Open settings; Activity works without push.
7. Signed-out, empty, loading, error, offline and demo states exist.
8. Nine size combinations pass; the View has no data access or formatting.
