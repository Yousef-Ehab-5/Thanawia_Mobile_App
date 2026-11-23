# R6 · Center-staff workflow: the minimum (Gate 1 draft, Phase B)

| | |
|---|---|
| Status | **DRAFT for the owner's Gate 1 review (23 Nov 2026). Not approved. No code.** |
| Amends | PRD §4 (roles), §5.3 ("no teacher or center dashboards") and §9 (operations), only for the minimum described here |
| Based on | `phase-b-plan.md` §4–§7 · CLAUDE.md rules 7 and 8 · D4 (pilot admin approach) |

## 1. Why this is needed
Registrations and bookings are requests. Without someone at the center who can **approve or reject registrations, set and verify capacity, and confirm or reject bookings**, nothing can ever become confirmed and seats cannot be verified. This is the **smallest** workflow that makes the product real. It is not a dashboard product: no analytics, no revenue, no messaging, no teacher self-service.

## 2. Roles
| Role | Who | Scope | Granted by |
|---|---|---|---|
| `center_staff` | A person at a pilot center | **One center** (all its branches and groups) | `staff_roles` row created by the operator; never through sign-up, never by client code |
| `group_representative` (RB-18, optional) | A teacher who runs online or independent groups | **Named groups only** | Same |
| Operator | The owner | All, audited, MFA | Supabase project owner |

A user is **signed in with the same account type** as students; the role makes the **Staff** area appear in Profile. The role is checked **on the server for every call** (RLS and RPCs); hiding a screen is never the control (CLAUDE.md rule 7, PRD FR-14).

## 3. Tooling options and the proposed default (RB-2)
| Option | What it is | For | Against |
|---|---|---|---|
| **A. Operator on the center's behalf** | The owner performs decisions in the Supabase dashboard through **audited SQL functions** (never raw table edits), when a center messages or calls | No new UI, fastest to pilot | Not scalable; slow decisions; the operator holds students' data; poor audit of "who at the center decided" |
| **B. Web console** | A separate Flutter web or web app for staff | Best for office use | **Adds a web platform (needs approval, CLAUDE.md rule 8)** and a second build |
| **C. In-app staff mode** | Three role-gated screens in the same mobile app | No new platform; same auth and codebase; centers act themselves; RLS-protected | More app code; a phone is a modest tool for long queues |

**Proposed default: C**, with **A as the first-pilot fallback** (a center that has not set up staff accounts yet). B is revisited when a center has more than one staff member working daily or more than about 30 decisions a week (matching D4's trigger style).

## 4. Screens (all "Staff" area, Profile → Staff; English only)

### 4.1 Registrations queue
List of registrations for the center and year, filters **Pending** (default) / Confirmed / Rejected / Canceled / All, newest first. A row shows the student's name, grade, the date submitted, fee status badge. **Detail:** all submitted fields (the shared form), consent timestamp, the fee line. **Actions:** **Approve** (blocked under fee policy B until the fee is marked received, with the reason shown), **Reject** (a reason is required, from a short list plus free text, shown to the student), **Mark fee received** (records date and who), **Cancel** (reason required; states the cascade to bookings). Every action asks for confirmation and writes an audit event.

### 4.2 Bookings queue
List filtered **Pending** (default) / Confirmed / Rejected / Canceled, grouped by group and period, with the **hold end** time and the student's registration status. **Detail:** student, group, scope, period, price and unit, registration state, seats left now. **Actions:** **Confirm** (blocked unless the registration is confirmed, and re-checked against capacity **on the server under the group lock**, so a stale screen cannot overbook), **Reject** (reason required), **Cancel** a confirmed booking (reason required, student notified). Pending items nearing hold expiry are marked.

### 4.3 Groups and capacity
List of the center's groups with capacity, **seats taken** (confirmed + holds), seats left, **capacity verified on {date}** and a **freshness warning** ("Verify capacity: the last check was 12 days ago"). **Actions:** **Set capacity** (cannot go below seats taken; every change writes a verification record: who, when), **Verify capacity** (confirm the current number without changing it), **Open / close bookings** for the group, **See roster** (confirmed students: name, grade, parent phone for the center's own use). Groups themselves (teacher, times, price) are **not edited here**: they come from the verified listing workflow (PRD §9, Phase 9); a change request is sent to the operator through a "Report a change" action.

## 5. Rules shared by all staff screens
- Staff see **only their center's** (or named groups') data; the server enforces it; cross-center access returns nothing.
- **Reasons are required** for rejection and cancellation and are shown to the student; wording guidance is shown ("Explain briefly why. The student will see this.").
- Decisions are **final transitions** per the status tables (plan §4); no undo. A mistaken rejection is handled by the student submitting again or by the operator through an audited function.
- **Audit trail:** every decision records who, when, from and to status, reason; insert-only.
- **No payments**, no edits of prices, no editing of student data, no messaging.
- **Demo:** staff screens in demo builds work on demo data only, are labelled Demo, and are absent from release builds unless real staff roles exist.

## 6. States
Loading skeleton; empty queues ("No pending registrations" with a count of confirmed); error with Retry; offline (read-only, actions disabled with the reason); **action failed** (the decision is not shown as applied; a message above the bar says why: for example "This booking can't be confirmed: the group is full"); **conflict** (another staff member decided first: "This request was already decided" and the list refreshes); role removed (the Staff area disappears and calls fail safely).

## 7. Notifications caused by staff actions
Each decision creates the student-facing event of R5 §5.2. Staff receive an in-app indicator of new pending items (push to staff is deferred; the operator may be reminded after the SLA, RB-3).

## 8. Operator fallback (option A), minimum
Audited SQL functions only: `operator_decide_registration`, `operator_decide_booking`, `operator_set_capacity`, each recording "decided by operator on behalf of {center staff name}, source: phone/WhatsApp, reference". A checklist and a CSV template document the process. This is explicitly temporary.

## 9. Accessibility and layout
Queue rows are single items with full sentences; actions are buttons with confirmation dialogs; reasons have a labelled text field; 48-dp targets; 200% text; sticky action bars follow T-3 and G0-19.

## 10. Acceptance criteria
1. A user without a `staff_roles` row cannot see or call any staff function (UI **and** server); a staff user cannot read or decide another center's records.
2. A booking cannot be confirmed without a confirmed registration or beyond capacity, even with stale data or two staff acting at once.
3. Rejection and cancellation require a reason that the student sees.
4. Capacity changes cannot drop below seats taken; every change is recorded with who and when; a stale capacity record disables booking for the group.
5. Every decision is audited and creates the correct student notification event.
6. Operator fallback exists, is audited and is documented as temporary.
7. Demo and release rules hold; the screens have loading, empty, error, offline, conflict and failed-action states.
