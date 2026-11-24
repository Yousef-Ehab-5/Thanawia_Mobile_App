# R6 · Center-staff workflow: the minimum (Gate 1 draft, Phase B)

| | |
|---|---|
| Status | **DRAFT 3 for the owner's Gate 1 review (24 Nov 2026), updated with the owner's decisions of 23 and 24 Nov (plan §0). Not approved. The staff screens are built on demo data only (B6); no real staff function exists.** |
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
| **A. Operator on the center's behalf** | The owner performs decisions through **authenticated, center-scoped, audited functions** (never raw table edits), when a center messages or calls | No new UI, fastest to pilot | Not scalable; slow decisions; the operator holds students' data; weaker proof of "who at the center decided" |
| **B. Web console** | A separate Flutter web or web app for staff | Best for office use | **Adds a web platform (needs approval, CLAUDE.md rule 8)** and a second build |
| **C. In-app staff mode** | Three role-gated screens in the same mobile app | No new platform; same auth and codebase; centers act themselves; RLS-protected | More app code; a phone is a modest tool for long queues |

**Decided by the owner (RB-2): in-app staff screens (C).** **A is allowed only as a fallback and only as §8 describes.** Original proposal: **C**, with **A as the first-pilot fallback** (a center that has not set up staff accounts yet). B is revisited when a center has more than one staff member working daily or more than about 30 decisions a week (matching D4's trigger style).

## 4. Screens (all "Staff" area, Profile → Staff; English only)

### 4.1 Registrations queue
List of registrations for the center and year, filters **Pending** (default) / Confirmed / Rejected / Canceled / All, newest first. A row shows the student's name, grade, the date submitted, fee status badge. **Detail:** all submitted fields (the shared form), consent timestamp, the fee line. **Actions:** **Approve** (decides the **version shown**; refused with "This application was updated" if the student saved a newer version; **not available while the correction flag is set**; **never blocked by the fee**, because status and fee are separate, RB-5), **Return for correction** (a message is required; sets the correction flag; the student is notified), **Reject** (a reason is required, from a short list plus free text, shown to the student), **Mark fee received** (records date and who; changes only the fee status), **Apply a requested correction** (name, grade, system or track, with the student's proposed values shown; audited; the student is notified), **Allow another submission** (answers a student's retry request after the center's submission limit was reached: adds one submission to that student's limit for that center and year; audited; the student is notified; a **Retry requests** filter lists them), **Cancel** (reason required; states the cascade to bookings). Every action asks for confirmation and writes an audit event. Staff cannot otherwise edit a student's data.

### 4.2 Bookings queue
List filtered **Pending** (default) / Confirmed / Rejected / Canceled, grouped by group and period, with the **hold end** time and the student's registration status. **Detail:** student, group, scope, period, price and unit, registration state, seats available through Thanawia now for that period, the **hold end**. **Actions:** **Confirm** (blocked unless the registration is confirmed or the hold has expired, and re-checked against the period's quota **on the server under the period lock**, so a stale screen cannot overbook), **Reject** (reason required), **Cancel** a confirmed booking (reason required, student notified). Pending items nearing hold expiry are marked.

### 4.3 Groups and capacity
List of the center's groups and, under each, its **booking periods** (month, course; single lecture only where enabled) with, per period: the **Thanawia seat quota** (the pool the app counts, plan §5.2 Model Q), **seats taken through Thanawia** (confirmed + live holds), seats available, **quota confirmed on {date}** and a **freshness warning** ("Confirm the quota: the last check was 12 days ago"). **Actions:**
- **Set quota** (raise any time; lower only down to the seats taken; each change records who, when, old and new value, and is the quota's verification record), **Confirm quota** (confirm the current number unchanged).
- **Open or close bookings** for a period or a group; set the **joining deadline** (default the first session) and the period's **opening date**.
- **Session exceptions:** cancel, move or add a session of a period (the student's Schedule and a notification follow; no refunds or credits in the app).
- **Model S only (shared inventory, after owner approval, RB-20):** **Record direct enrollment** (a count or roster entry, date, reason) and **Inventory check** ("all direct enrollments are recorded as of today", valid 7 days). Under Model Q these actions do not exist, and direct enrollments are never counted.
- **See roster** (confirmed students: name, grade, parent phone, for the center's own use).
Groups themselves (teacher, times, price) are **not edited here**: they come from the verified listing workflow (PRD §9, Phase 9); a **Report a change** action asks the operator.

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

## 8. Operator fallback (option A): authenticated, scoped and audited (owner condition on RB-2)
- **Authenticated:** only a signed-in account with the **operator role** in `staff_roles`, with multi-factor authentication. No service-role key, no anonymous call, nothing in the app or the repository.
- **Scoped:** every `operator_*` function takes an **explicit center** and acts only on that center's records; it cannot touch another center in the same call.
- **Audited:** each call records the operator, the center, the record, the decision, the **reason**, the **source** (phone, WhatsApp, in person), **the name and a reference of the center staff member who asked**, and the time, insert-only; the student sees "Decided by Thanawia on behalf of {center}".
- **Limited:** `operator_decide_registration`, `operator_decide_booking`, `operator_set_period_quota` (same transition and seat rules as staff; an expired hold still cannot be confirmed). No data export, no edits of student data.
- **Temporary:** used only until the center's staff accounts exist; reviewed at every pilot checkpoint; a checklist documents the process.

## 9. Accessibility and layout
Queue rows are single items with full sentences; actions are buttons with confirmation dialogs; reasons have a labelled text field; 48-dp targets; 200% text; sticky action bars follow T-3 and G0-19.

## 10. Acceptance criteria
1. A user without a `staff_roles` row cannot see or call any staff function (UI **and** server); a staff user cannot read or decide another center's records.
2. A booking cannot be confirmed without a confirmed registration, beyond the quota or capacity, or after its hold expired, even with stale data or two staff acting at once; a registration cannot be decided on a version the student has since changed or while the correction flag is set.
3. Rejection, cancellation and "return for correction" require a reason or message that the student sees.
4. Quota changes cannot drop below seats taken; every change is recorded with who and when; a stale quota confirmation disables booking for the period; the center's total is never shown under Model Q.
4b. Marking a fee changes only the fee status; no status depends on it (RB-5).
5. Every decision is audited and creates the correct student notification event.
6. The operator fallback is authenticated (operator role and MFA), scoped to one center per call, audited with its source and requester, and documented as temporary.
7. Demo and release rules hold; the screens have loading, empty, error, offline, conflict and failed-action states.
