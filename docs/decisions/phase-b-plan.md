# Phase B plan record: Annual registration, booking and Schedule

| | |
|---|---|
| Status | **Draft 3 (24 Nov 2026). The owner approved the product direction, the roadmap and every RB decision with the conditions in §0; the governing-document amendments were applied on 24 Nov 2026; step B1 (demo foundation) is authorized.** **D1 (all of D1-A and D1-B) is open. Real bookings are disabled until fulfillment is established; the authorization covers local demo development only.** |
| Branch | `phase-b-registration-booking-planning`, from `phase-5-discovery-completion` (`54a9823`). **Phase 5 remains unapproved and unmerged**; this plan is not Phase 5 Gate 2 approval. Local only, not pushed. |
| Owner direction (23 Nov 2026) | Annual center registration completed in the app; booking a place in a specific teacher's group; in person and online; verified seat availability; Saved replaced by Schedule (**Home / Explore / Schedule / Profile**); confirmed booked sessions in Schedule; lecture reminders and booking-change notifications. Ratings, reviews, experience claims and video lessons stay out. The rule against fabricated data stays. **Build and review the demo experience first, then connect real services; Books and Ordering follow Phase B.** |
| What this plan does **not** claim | That any center agreement, fulfillment arrangement or payment arrangement exists. **D1 stays open** (§14). Online payments are outside Phase B (§8). |
| Companion documents | Gate 1 drafts `R1`–`R6` in `docs/design/screens/` · `phase-b-document-amendments.md` (proposed, not applied) |

## 0. Owner decisions of 23 Nov 2026

| ID | Decision | Owner's conditions, and where they are specified |
|---|---|---|
| Direction and roadmap (RB-19) | **Approved:** demo experience first, then real services; Books and Ordering after Phase B | §9 |
| RB-1 | **Approved:** registrations and bookings are confirmed **manually by center staff**, never automatically | §4 |
| RB-2 | **Approved:** in-app staff screens. **Any operator fallback must stay authenticated, scoped and audited** | R6 §8: operator functions require an authenticated operator account (MFA), take an explicit center scope, record the reason and the source, and are never run with a service-role key from the app |
| RB-3 | **Approved as a configurable pilot default (48 h).** Show the expiry clearly; **release expired holds even if the cleanup job is delayed** | §4.2 and §5.4: the hold end is shown everywhere; availability and every status read treat an expired hold as released **at read time**; the job only records the cancellation |
| RB-4 | **Approved for the pilot, provided the exact deadline is shown before booking; clarify monthly renewals and courses already started** | §5A.4: the deadline is computed per booking period and shown on the group card, the summary and the review |
| RB-5 | **Approved:** "confirm now, fee due at the center". **Confirmation and payment status stay separate** | §4.3: two independent fields; the pilot uses this policy only; the alternative "confirm after fee received" is **not** part of the pilot unless the owner approves it later (RB-5b) |
| RB-7 | **Approved:** monthly and course bookings; **single-lecture bookings disabled by default**; **define exactly which dates and sessions each booking includes** | §5A |
| RB-9 | **Approved:** minimal registration fields, review before submission, **no national ID** | R3 §3 |
| RB-16 | **Approved:** a written center agreement is required before real bookings are enabled | §3, §14 |
| RB-18 | **Approved:** online groups without a center need a designated representative | R6 §2 |

### Decisions of 24 Nov 2026

| ID | Decision | Owner's conditions, and where they are specified |
|---|---|---|
| RB-5b | **Approved:** no "confirm after fee received" policy in the pilot | §4.3 |
| RB-6 | **Approved:** no waitlist initially | §5.3 |
| RB-8 | **Approved:** center-defined academic year and registration window | §6 |
| RB-11 | **Approved:** the freshness thresholds (14 days quota confirmation) | **Expired verification blocks *new* bookings; it never hides existing confirmed bookings or their schedules** (§5.2) |
| RB-12 | **Approved:** reminder default **1 hour before**, options 30 minutes, 3 hours, off, plus an in-app activity list | B1–B6 demonstrate them **locally without real notifications**; push is a later integration subject to §9.1 (R5 §5) |
| RB-13 | **Changed: Saved and the bookmark are removed from the planned experience.** Favorites are **not** relocated into Profile | Navigation is **Home / Explore / Schedule / Profile**; Phase 8 no longer includes favorites (R5 §2) |
| RB-10, RB-15 | **Changed: student accounts first.** Registrations and bookings are **student-owned**; **parent-managed accounts are deferred** until verified relationships, permissions and whose details appear on each booking are defined. "Parent" is never an access choice | Real flows need authentication; **the demo uses a clearly labelled simulated student** (R3 §2, §10) |
| RB-14 | **Approved:** confirmed sessions in Schedule; pending requests in a separate "Awaiting confirmation" section | R5 §3 |
| RB-17 | **Approved:** center Contact and app support. **No live support email is invented** | Profile shows an app-support entry only when a verified support contact exists (RB-17 stays open for the contact itself) |
| RB-20 | **Approved:** Thanawia seat quotas for every pilot group | §5.2 Model Q only; Model S is not built |
| RB-21 | **Approved with a change:** versioned pending applications and audited corrections; **the permanent limit of 3 is replaced by a configurable submission limit and a staff-assisted retry path**; students are never permanently blocked from correcting a legitimate application | §4.1 item 5, R3 §6.4, R6 §4.1 |
| RB-22 | **Approved:** calendar-month periods, no renewal priority, next month opens 14 days ahead; **enrollment and cancellation deadlines are clearly shown** | §5A |
| RB-23 | **Approved:** demo controls only in debug and demo builds | §10 |
| Booking expiry | **Expired holds are excluded consistently from availability and from every booking and confirmation check, even before cleanup runs; the UI shows them as Expired, not as awaiting confirmation** | §4.2, §5.4, R4, R5 |

**Points the owner asked to resolve in the specifications** (all resolved in this draft, pending the owner's review): (1) seat availability: §5; (2) registration correction, rejection and resubmission: §4.1; (3) booking periods: §5A; (4) demo simulation: §10; (5) what the dependencies mean: §9.

## 1. What exists today (inspected)

| Area | Today | Gap for Phase B |
|---|---|---|
| Discovery | Home, Explore, Teacher profile, Center profile (Available classes, branch selector), Contact, Directions, onboarding, Study preferences. All on labelled **demo** data behind repository interfaces; release builds refuse demo data (DS-9). | Redesign of the two profiles (R1, R2) |
| Data model | `Offering` (teacher, location, subject, grades, **group label**, price, slots, verification) is the closest thing to a group. `Price` has `PriceUnit.perSession / perMonth`. | No academic year, **no capacity or quota**, no periods, no registration, no booking, no online platform field |
| Navigation | Tabs Home / Explore / **Saved** / Profile. Saved is a placeholder. | Replace Saved with Schedule |
| Backend and accounts | None (Phases 7 and 8 not started). | Registration and booking need an account and a server (§9) |
| Notifications | None. | New dependencies (verification), permissions, Apple account for iOS push (D7) |
| Admin | PRD §9: the owner uses the Supabase dashboard; no center or teacher accounts or dashboards in V1 | A minimal center-staff workflow (R6) |
| Rules that block this today | CLAUDE.md rule 3 and PRD §5.3; PRD §1 positioning; PRD FR-4; D1 | Amendments (summary in the amendments document, not applied). FR-4 is **kept** and extended |

## 2. Product scope of Phase B

**In scope:** annual center registration (R3) · group booking in person and online with verified availability (R2, R4) · registration inside the booking flow, never asked twice · Schedule tab of confirmed sessions (R5) · lecture reminders and booking-change notifications (R5) · minimal center-staff workflow (R6) · redesigned Center and Teacher profiles (R1, R2) · a complete, clearly labelled **demo simulation** (§10).

**Out of scope:** ratings, reviews, experience claims, video lessons, **online payments and refunds** (§8), wallets, QR attendance, teacher self-service beyond the representative role, chat, cross-group time-conflict detection (PRD §5.3), books and ordering (after Phase B), Arabic UI, web.

## 3. Principles (non-negotiable)

1. **No fabricated data.** A number of seats is shown only when it is backed by a fresh verification record **and** the inventory model of §5 makes the number true. Demo flows are isolated, labelled **Demo**, and never reach release builds.
2. **No fake success.** Done means the server accepted it. A request is `pending` until a center decides.
3. **Server-enforced rules** (CLAUDE.md rule 7, PRD FR-14): statuses, seats, periods and "who may decide" live in the database and RPCs.
4. **Approval gates** for every major screen (Gate 1 spec, Gate 2 screenshots).
5. **Architecture A1** is unchanged.
6. **No real booking is enabled for any center** until its written agreement exists and the per-center and per-group flags are switched on (RB-16, §14).

## 4. Statuses

### 4.1 Registration (one active record per student, center and academic year)

Statuses (as approved): **pending, confirmed, rejected, canceled**; *expired* is derived when the year ends. A **correction flag** and **versions** support corrections without adding statuses.

| Status | Meaning | Student sees |
|---|---|---|
| *(none)* | Never submitted | "Not registered" |
| **pending** | Submitted; waiting for the center | "Registration pending" (with "Correction requested" when the flag is set) |
| **confirmed** | Approved by center staff | "Registered for {year}" |
| **rejected** | Declined, with a reason | "Registration not approved" + reason |
| **canceled** | Withdrawn by the student, or by the center with a reason | "Registration canceled" |

**Duplicates are impossible:** a partial unique index allows only one `pending` or `confirmed` record per student, center and year; the server also refuses a second submit ("You're already registered").

**Viewing and correcting a pending application** (decision for the owner's review, RB-21):
1. **View:** the student opens the application at any time (R3d): every submitted value, the version, the dates, the status.
2. **Edit while pending:** the student may edit any field; **each save creates a new version** (v1, v2 …) and keeps the status `pending`. Staff are notified that the application was **updated**. The decision always records **which version** it decided; if a student saves while staff are deciding, the server refuses the decision on the old version ("This application was updated. Review the latest version.") so nothing is approved or rejected on stale data.
3. **Return for correction:** staff may **return an application for correction** with a message. This sets the **correction flag** (status stays `pending`); the student is notified, edits and presses **Resubmit for review**, which clears the flag and notifies staff. While the flag is set staff cannot confirm (they may still reject or cancel).
4. **Cancel:** the student may withdraw a pending application (status `canceled`); a new application can then be submitted.
5. **Rejection is final for that record.** The student sees the reason. **Resubmission** creates a **new application** prefilled from the rejected one for correction and review, linked to it (`previous_registration_id`), allowed while the registration window is open and while the student's submissions for that center and year are below the center's **configurable submission limit** (a center setting, default 3; RB-21). **There is no permanent block:** at the limit the student can send a **retry request** and staff can **allow another submission** (audited, notified), after which the student corrects and resubmits. The rejected record stays in the history; the duplicate rule is unaffected because a rejected record is not active.
6. **Corrections after confirmation:** the student may edit **contact fields** (phones, school, note) directly (versioned, the center sees the change); **name, grade, system and track** are corrected through **Request a correction** (a message with the proposed values) that **staff apply** with an audit entry and a notification to the student (R6 §4.1).
7. **Cancel a confirmed registration:** allowed; the effect on bookings is shown before confirming (plan §4.2).

### 4.2 Booking (one per student, group and **booking period**)

Statuses: **pending, confirmed, rejected, canceled**; *completed* is derived when the period has ended; *expired hold* is derived at read time (below).

| Status | Meaning | Seat effect |
|---|---|---|
| **pending** | Requested; **holds a seat in that period** until a center decides or the hold ends | holds 1 |
| **confirmed** | Confirmed by center staff; the period's sessions appear in Schedule | consumes 1 |
| **rejected** | Declined with a reason, or its registration was rejected or canceled | releases |
| **canceled** | By the student (inside the deadline, §5A.4), by the center (reason shown), or by hold expiry | releases |

**Holds (RB-3):** the hold ends at the **earlier** of *request time + hold hours* (default 48, configurable per center within 12–72) and *the period's join deadline*. The **end time is shown** on the group summary, the review, the result and the booking details ("Held until Mon 7 Dec, 6:00 PM"). **An expired hold is released at read time:** availability, duplicate and overlap checks, the request and confirmation checks and every status read treat it as free and show it as **"Expired" (never as awaiting confirmation)**, **whether or not the cleanup job has run**; staff cannot confirm an expired hold ("This request expired"); the job (cron, or a scheduled function) afterwards records `canceled (reason: hold expired)` and notifies the student. Correctness never depends on the job.

**Registration dependency:** a booking can be confirmed only when the student's registration for that center and year is `confirmed`. It may be *requested* while the registration is `pending` (shown as "Awaiting registration approval"). If the registration is rejected or canceled, the booking is rejected or canceled with that reason. For an online group without a center (RB-18) the group's record says whether registration is required.

### 4.3 Fees: confirmation and payment status are separate (RB-5)

Two independent fields: **`status`** (the table above) and **`fee_status`** (`not_applicable`, `due`, `received`). **Pilot policy: confirm now, fee due at the center.** A registration or booking is confirmed on the center's decision alone; the fee field is information that staff update when they receive money **outside the app**. The app shows "Fee due at the center: EGP X" and "Fee received at the center on {date}" (only when staff set it), **never "paid" otherwise**, and never takes money. No status is derived from the fee. The alternative "confirm after the fee is received" is **not in the pilot**; it needs a new owner decision (RB-5b) because it would link the two fields. Booking prices (per lecture, month or course) are information; payment is arranged with the center.

## 5. Seat availability (resolves owner point 1)

### 5.1 The problem
A capacity number, even verified, does not prove availability: students may enroll **directly or offline**, through **other channels**, and staff may change things. Showing "8 seats left" would then be false. The app therefore shows a **count only for a pool that Thanawia can account for completely**.

### 5.2 Two inventory models (per group and booking period; the center chooses in its agreement)

**Model Q: Thanawia seat quota (proposed default).**
- The center **allocates a quota of N seats per booking period to Thanawia**, in the written agreement and in the staff screen (`thanawia_quota`). Direct, phone, walk-in and other-channel enrollments are **outside** this allocation by definition; they never reduce it and the app never tries to count them.
- `seats available through Thanawia = quota − (confirmed Thanawia bookings + live holds)`.
- **What is shown:** "**{n} seats available through Thanawia**" (never "seats left in the class", never the center's total). When it reaches 0: "**No seats left through Thanawia**" with **Contact center** (the center may still have places through other channels; the app does not say the class is full).
- Staff may raise the quota at any time and lower it **down to the seats already consumed**, never below; each change is recorded (who, when, old and new value) and is the quota's **verification record**.

**Model S: shared inventory (optional, only after the owner approves it, RB-20).**
- One pool for all channels. **Every non-Thanawia enrollment must be recorded in the staff screen** ("Record direct enrollment": a count or a roster entry, date, reason). `seats left = capacity − (direct enrollments + confirmed Thanawia bookings + live holds)`.
- The center total is shown (as "{n} seats left in this class") **only while the inventory has been reconciled**: staff confirm "all direct enrollments are recorded" (an **inventory check**) within **7 days**. Otherwise: "Seat availability not confirmed" and booking is disabled.
- Reductions of capacity are refused below enrollments plus holds; every change is audited.

**Expired verification (RB-11):** a stale or missing quota confirmation blocks **new** bookings for that period; it **never hides or changes existing confirmed bookings, their sessions or the Schedule**.

**Both models:** a number is shown only with a **fresh verification** (quota confirmation within 14 days in Model Q, inventory check within 7 days in Model S, RB-11); otherwise "Seat availability not confirmed", booking disabled, **Contact center** offered. The count is always labelled "as of {time loaded}" and re-checked by the server at submit.

### 5.3 What the student sees

| Situation | Model Q | Model S |
|---|---|---|
| Fresh, seats remain | "{n} seats available through Thanawia" | "{n} seats left" |
| Fresh, none remain | "No seats left through Thanawia" + Contact | "Full" |
| Not fresh | "Seat availability not confirmed" | same |
| Booking closed, ended, or not enabled | the reason | the reason |

### 5.4 Overbooking prevention (server side, per booking period)
1. **`request_booking`** runs in one transaction: it **locks the booking-period row** (`SELECT … FOR UPDATE`), re-reads the quota or capacity, the consumers and the holds (treating expired holds as free), checks the rules (group open, period joinable, verification fresh, no duplicate or overlapping booking, registration state) and only then inserts. Two requests for the last seat are serialized: exactly one wins.
2. **`decide_booking`** re-checks under the same lock; a stale screen cannot overbook; an **expired hold cannot be confirmed**.
3. **Quota, capacity and direct-enrollment changes** take the same lock and are refused if they would leave consumed seats above the new limit.
4. **Constraints:** a partial unique index (one active booking per student, group and period), an **exclusion constraint** against overlapping periods of the same group for one student, and a constraint trigger that rejects an insert exceeding the quota or capacity.
5. **Idempotency keys** make a retry after a lost response safe.
6. **Tests:** a concurrency test (N parallel requests, K seats, exactly K successes, also with confirmations and capacity edits racing), RLS tests, transition property tests, hold-expiry tests **with the cleanup job disabled**, and app tests for "someone took the last seat".

## 5A. Booking periods (resolves owner point 3 and RB-7)

### 5A.1 A seat is reserved for a **booking period**
A group offers **booking periods**, published by the center (`group_periods`), each with a **kind**, exact dates and its own quota or capacity. **A seat belongs to one period.** Availability, duplicate checks and overlap checks always use the period.

| Kind | What it is | Pilot |
|---|---|---|
| **Month** | One calendar month: the sessions of the group that fall between the 1st and the last day of that month | **Enabled** |
| **Course** | One defined course: first session to last session, with an explicit list | **Enabled** |
| **Single lecture** | One session on one date, from a separate **drop-in quota** | **Disabled by default**; the center enables it per group; the drop-in quota is separate, so period bookings and drop-ins never share a count |

### 5A.2 Exactly which dates and sessions a booking includes
- A period has an **explicit session list** generated from the group's weekly slots in **Africa/Cairo**, within the period's start and end dates, **minus session exceptions** staff record (holidays, canceled sessions) **plus added make-up sessions**. The list is stored with the period.
- The booking **includes every session on that list as it stands when the booking is confirmed**. The review and the booking details show the **count, the first and last dates, and the full list** ("8 sessions: Sun 6 Dec, Tue 8 Dec, …").
- If staff later change a session (cancel, move, add), the change is applied to confirmed bookings, the student is **notified** (R5), the Schedule updates, and the booking's price is unchanged; the app does not handle refunds or credits (arranged with the center).
- A **monthly** booking covers only that month's sessions; the next month is a different period and a different booking.

### 5A.3 Joining, renewals and overlap
- **Joining deadline:** each period has `joinable_until`, default the **first session's start**. After it, the period is "Booking closed". A center may set a later date to allow late joining; the review then states "You join {n} of {m} sessions" and the center must publish the price for that case (no automatic proration). Pilot default: late joining **off**.
- **Renewals:** there is **no automatic renewal**. A month's **next period opens for booking** at `opens_at` (default 14 days before it starts) as a new booking request, with a **Renew** shortcut for a student with a confirmed booking in the current period. Pilot default: **no renewal priority** (first requests first); a short priority window for current students is an option for the owner (RB-22).
- **Overlap rules** (server): one active booking per student, group and period; **no two active bookings of the same group for one student with overlapping dates** (for example a month and a course covering the same days); bookings in **different groups** may overlap in time (cross-group conflict detection is out of scope, PRD §5.3).
- **Availability and every check use the applicable period:** a full January does not affect December; a drop-in never consumes period seats.

### 5A.4 Cancellation (RB-4) and its exact deadline
- **Pending request:** the student may cancel at any time (the hold is released).
- **Confirmed booking, in the app, per period:** until **24 hours before that period's first session** (the **exact date and time is computed and shown** on the group summary, the review and the booking details: "You can cancel in the app until Sat 5 Dec, 4:00 PM"). If the first session is moved, the deadline moves and the student is told.
- **Monthly renewals:** each month's booking is separate. Cancelling the **next** month's booking before its own deadline does not touch the current month. **Once a period has started, it cannot be cancelled in the app** ("Contact the center"); other months are unaffected.
- **Courses already started:** cannot be cancelled in the app; before the start, the 24-hour rule applies.
- **Single lecture (when enabled):** until 24 hours before that session.
- **After the deadline:** only the center can cancel (staff action, reason required). **Refunds, credits and fees are not handled in the app** and the screens say so. A center may set a **longer** deadline, never a shorter one than the pilot rule without the owner's approval.

## 6. Backend changes (outline; detailed design in step B7)

New tables (names provisional): `academic_years`; `center_registration_settings` (window, fee amount, text, hold hours, attempt limit, enabled flag); `registrations`, `registration_versions`, `registration_events`; `class_groups` (offering extension: scope kinds allowed, online platform and joining method, `inventory_model` Q or S, `accepts_bookings`, `requires_registration`); **`group_periods`** (kind, start and end, `joinable_until`, `opens_at`, `thanawia_quota` or `capacity`, `drop_in_quota`) with **`period_sessions`** and **`session_exceptions`**; `quota_verifications` and `inventory_checks` (who, when, value); `direct_enrollments` (Model S only: count or roster entry, date, reason, who); `bookings` (student, group, period, status, hold end, idempotency key, reason, decided by/at), `booking_events`; `notification_outbox`, `activity_items`, `device_tokens`, `reminder_preferences`; `staff_roles` with a **center scope** (and group scope for representatives).

New RPCs (`SECURITY DEFINER`, fixed `search_path`, validated input, no raw SQL from clients): `submit_registration`, `edit_registration` (new version), `resubmit_registration`, `cancel_registration`, `decide_registration` (names the version), `return_for_correction`, `apply_correction`, `request_booking`, `cancel_booking`, `decide_booking`, `set_period_quota`, `record_direct_enrollment` (Model S), `record_inventory_check`, `set_session_exception`, `period_availability`, plus the audited `operator_*` functions of R6 §8.

### 6.1 Access control (RLS summary)

| Who | May | May not |
|---|---|---|
| Guest | Read published listings and `period_availability` (only a count that is allowed to be shown) | See any registration, booking or student data |
| Student (signed in) | Read and edit-through-RPC **only their own** registrations, bookings, preferences and notifications | Write any status column directly; read another student; decide anything |
| Center staff (`staff_roles` with `center_id`) | Read registrations and bookings **of their center**; decide through RPCs; manage quota, sessions and direct enrollments; mark fees | Read another center; change a decided status outside the allowed transitions; grant roles |
| Representative (RB-18) | The same, but only for **named groups** | Anything outside them |
| Operator (owner) | Audited `operator_*` functions in an authenticated session with MFA, **scoped to a named center**, each recording reason and source | Direct table edits; the service-role key in the app or repository |

Roles are granted only through `staff_roles` (CLAUDE.md rule 7). Students' contact details are visible to a center only through the registration they submitted, with the consent of R3.

### 6.2 Data protection
Minimum data, consent text with version and time, parent or guardian contact for under-18 students, account deletion (personal fields removed, anonymized history kept for counts), and a **privacy-policy review before any real data is collected** (RB-9). This plan is not legal advice.

## 7. Center-staff workflow (summary; full spec in R6)

Role-gated in-app **Staff** area: **Registrations** (approve, reject, return for correction, apply correction, mark fee), **Bookings** (confirm, reject, cancel), **Groups and periods** (quota or capacity, inventory checks, direct enrollments in Model S, session exceptions, open or close). Decisions are manual (RB-1). The operator fallback is authenticated, scoped and audited (§0, R6 §8). This amends PRD §5.3 and §9 only as far as R6 describes.

## 8. Online payments are separate
Not in Phase B. Only the fee **status** is recorded (§4.3). A later "Payments" phase would need a provider and merchant account, refunds and receipts, a payment state machine **next to** the existing statuses (not inside them), reconciliation, and legal and tax advice. The separation of `status` and `fee_status` is designed so that this can be added **without changing any approved status**.

## 9. Steps, dependencies and order (resolves owner point 5)

### 9.1 What "B7 and later need Phase 7 and Phase 8" means

| Prerequisite | What it provides | Which Phase B work needs it |
|---|---|---|
| **Phase 7: backend foundation** | A Supabase project (dev and later production), the migration pipeline and CLI (needs the owner's approval), the `supabase_flutter` dependency (needs verification and approval), the **base schema** (centers, branches, teachers, offerings, schedule slots, verification records, audit log, `staff_roles`) with public-read RLS, the Supabase listings repository, git-ignored configuration, and a database test harness | **B7** adds the registration, booking, period and quota tables and RPCs **on top of** these tables (foreign keys to centers, offerings and `staff_roles`, the same migration and test pipeline, the same verification records). Without them B7 has nothing to attach to |
| **Phase 8: accounts** | Sign-up and sign-in (email and password, email verification, reset), sessions, the profile and student record, `auth.uid()` for RLS, the sign-in gate in the app, account deletion | **B7** (registrations and bookings belong to a user and every RLS rule uses `auth.uid()`), **B8** (staff are signed-in users with a role), **B9** (device tokens and notifications belong to a user), and the **sign-in step** of the registration and booking flows |
| **D7 and an Apple Developer account** | iOS push (APNs), cloud macOS builds | **B9** push on iOS |
| **Dependency approvals** | A local-notifications package, a timezone package, a push service plugin, each verified under CLAUDE.md rule 5 | **B9** (and the verification research can happen earlier, as documents only) |
| **RB-16 written agreements** | A signed agreement per pilot center | **B10** and enabling any real booking |

### 9.2 What can proceed before them
**B1 to B6** need **none** of the above: domain models, pure rules (statuses, seat math for both models, periods and session lists, deadlines), repository **interfaces**, **Demo implementations**, all screens R1 to R5 and the **staff screens R6 on demo data**, the **demo simulation** (§10), the Schedule tab, the pure reminder-planning rules and their in-app preview, and a **shared repository contract test suite** that the Supabase implementations must later pass. Also possible without Phase 7 or 8, as **documents only**: the SQL design (DDL, RLS policies, RPCs) and the database test plan, and the dependency-verification research. **Nothing in B1 to B6 sends anything real, schedules a real notification or needs an account.**

### 9.2a Step B1 status (24 Nov 2026)

**B1 is built on branch `phase-b1-domain-and-demo` and awaits the owner's review.** It is the demo foundation only; nothing is wired into any screen and nothing real exists.

| Part | Where | Notes |
|---|---|---|
| Calendar and Cairo civil-time helpers | `lib/core/calendar_math.dart`, `cairoInstant` in `lib/core/cairo_time.dart` | pure Dart |
| Domain models | `lib/data/models/registration.dart`, `booking.dart`, `ids.dart` | registrations with versions, correction flag, fee as a separate status, configurable submission limit; booking periods with explicit session lists and a Thanawia seat quota; seat availability states; schedule snapshot |
| Pure rules | `lib/data/registration/registration_rules.dart`, `lib/data/booking/booking_rules.dart` | expired holds released at read time in every check; quota freshness blocks only new bookings; per-period deadlines, overlap, renewal, sessions, Schedule |
| Repository interfaces | `registration_repository.dart`, `booking_repository.dart`, `schedule_repository.dart` | refusals are normal outcomes inside `Ok` |
| Demo implementation | `lib/data/demo/demo_booking_world.dart`, `demo_booking_repositories.dart`, `demo_booking_providers.dart` | one in-memory, labelled, fictional world with an advanceable clock and simulated staff controls; refused in release builds; wired only in the demo branch of `bootstrap.dart` |
| Contract tests | `test/helpers/registration_booking_contract.dart`, run by `test/data/demo/demo_booking_contract_test.dart` | the Supabase implementations (B7) must pass the same suite |
| Isolation policy tests | `test/policy/booking_isolation_test.dart` | the demo imports no network, storage, launcher or notification code; the domain is pure; the demo world is reachable only where demo builds are |

**Deliberately not in B1:** any screen, route or tab change (B2 to B6), the Demo controls panel (UI), notifications (B6, B9), the shared-inventory model (RB-20: not built), real services (B7+). The demo's fictional center, quotas, fee and periods are placeholders for review, not claims about any real center; no pilot center, contact, quota, agreement, fee policy or launch date is invented (D1 stays open).

### 9.2b Step B2 status (24 Nov 2026)

**B1 was approved by the owner on 24 Nov 2026. B2 is built on branch `phase-b2-navigation-and-schedule-tab` and awaits the owner's review.**

- **Tabs** are Home / Explore / Schedule / Profile (`/schedule`, calendar icon). The Saved screen, `/saved` route, `navSaved` string and bookmark icon are gone from `lib/`; `/saved` is now "Page not found". No favorites feature or relocation exists. A policy test (`test/policy/saved_removed_test.dart`) keeps them out.
- **Schedule is an interim screen** (the grouped list is B6 and needs R5's approval first). It loads through `ScheduleRepository` and shows loading, error / offline with Try again, and an honest empty state ("Nothing scheduled yet. Booking a place in a class isn't available in the app yet.") with an Explore teachers button. In demo builds a banner says no booking, reminder or notification is active and nothing is sent. If demo bookings exist (only after B5), it shows plain counts (upcoming / awaiting / past); expired holds are never counted as awaiting.
- **Unchanged:** Contact, Directions, profile navigation, study preferences, the first-run gate, the release guard. No package, permission, native configuration, notification or backend was added.
- **Side effect to note:** "Schedule" is a longer label than "Saved", so at 200% system text on a 393 dp phone the bar now uses its accessible icon-only mode (G0-8, labels kept for screen readers). The adaptive rule is unchanged; one expectation in `app_bottom_navigation_test.dart` moved accordingly.

### 9.2c Accounts on a real backend (B7, first slice; 24 Nov 2026)

On the owner's instruction (24 Nov 2026) the first real backend piece was built ahead of the other B steps: **student accounts on Supabase**. The Flutter app is connected to a hosted Supabase project and a real account was created.

- **What exists:** `AuthRepository` (interface) with `DemoAuthRepository` (in memory, used by tests and by builds without server settings) and `SupabaseAuthRepository`; Sign in and Create account screens (names, date of birth, email, password, area, system, grade, branch); the account's profile replaces the device-stored study details (`AccountProfileRepository`); a sign-in gate in the router; Sign out in Profile. Pure rules: `lib/data/auth/account_rules.dart`.
- **Database** (`supabase/migrations`): reference tables for the study choices; `student_profiles` (one row per student, created by a trigger in the same step as the account); Row Level Security (a student reads only their own row and changes only area, system, grade and branch); database rules for age (10 to 30) and for which branch each system and grade allows. Migrations: `…000001_accounts`, `…000002_reference_table_grants` (corrective) and `…000003_account_hardening`, **all three applied** on the hosted project (owner-reported, 25 Nov 2026). Their SQL tests and the read-only `supabase/checks/hosted_state_check.sql` are still to be run and reported (`supabase/README.md`, T1 to T6). The migrations were run in the SQL editor, so the hosted migration history is empty; the reconciliation rules are in `supabase/README.md`.
- **Corrective fix:** the first migration created access policies but not the SELECT privilege on the reference tables, so a study-details update failed inside the validation trigger. Recorded in `…000002`.
- **Package:** `supabase_flutter` 2.18.3, verified in `docs/decisions/dependencies.md`. Only the publishable key is in the app, from the git-ignored `env/supabase.json`.
- **Security review:** `docs/decisions/accounts-security-review.md` (findings, what was fixed, what remains).
- **Still demo:** teachers, centers, registrations, bookings and the Schedule remain the local simulation. The simulated records now reset when another account signs in or out.
- **Not done (planned as the authentication completion phase, awaiting owner approval):** `docs/decisions/auth-completion-plan.md` covers encrypted session storage, password-reset and email-confirmation deep links, account deletion, the release `INTERNET` permission, Supabase integration tests, email-enumeration protection, attack protection, and the privacy requirements for minors. The real catalog and bookings (B7 continues) are separate.

### 9.3 Steps (sizes are estimates, not commitments)

| Step | Content | Specs | Needs | Size |
|---|---|---|---|---|
| **B0** | Planning and Gate 1 specs; amendments proposed | R1–R6 | Owner direction | in progress |
| **B1** | Domain models, pure rules (statuses, both seat models, periods and sessions, deadlines, hold expiry at read time), repository **interfaces**, **Demo implementations**, contract test suite | plan §4–5A | B0 approved | M |
| **B2** | Navigation: Saved → Schedule; **remove Saved and the bookmark entirely** (no favorites, RB-13); route and l10n changes | R5 §2 | B0 | S |
| **B3** | Center profile v2 (tabs, registration card, class cards) on demo data | R1 | B1, Gate 0 components | M |
| **B4** | Teacher profile v2 (format, group selection, period and deadline summary) on demo data | R2 | B1, B3 | M |
| **B5** | Registration and booking flows on demo data, with the **demo simulation** controls | R3, R4 | B3, B4 | L |
| **B6** | Schedule tab, reminder planning rules and in-app preview, activity list, demo staff screens | R5, R6 (demo) | B1, B2, B5 | M |
| **Gate** | **Demo review by the owner** (Gate 2 screenshots, emulator walk-through of the whole journey in demo mode) | all | B6 | S |
| **B7** | Backend: migrations, RLS, RPCs, concurrency and RLS tests, Supabase repositories passing the contract suite | plan §5–6 | **Phase 7, Phase 8** | L |
| **B8** | Real staff workflow connected | R6 | B7 | M |
| **B9** | Real notifications: local reminder adapter, in-app activity, push | R5 §5 | B7, D7, Apple account, dependency approvals | M |
| **B10** | Hardening and **pilot readiness**: end-to-end tests, accessibility, device matrix, **written agreement with each pilot center**, privacy review, per-center enabling | all | B8, B9, §14 | M |

**Approved order:** Phase 5 closes → **B1–B6 (demo)** → owner demo review → Phase 7 (with B7) → Phase 8 → B8, B9 → Phase 9 → B10 → Phases 11–12. **Books (Phase 6) and Ordering (Phase 10) follow Phase B.**

## 10. Demo simulation (resolves owner point 4)

The **complete** journey is demonstrable **locally**: a clearly labelled **simulated student** (no account, no sign-in) → registration (form, review, submit) → pending → simulated decision → booking (group, period, review, submit) → pending → simulated decision → Schedule with sessions → reminder preview → cancellation, rejection, hold expiry, correction request and resubmission.

- **Local simulation only.** The demo repositories (`DemoRegistrationRepository`, `DemoBookingRepository`, `DemoScheduleRepository`, `DemoNotificationService`) keep state **in memory** (debug builds may keep it in a clearly named demo store on the device). They import **no network, Supabase or messaging code**; a policy test fails the build if they do.
- **Visible everywhere.** Every demo screen carries a **Demo** banner: "**Demo simulation: nothing is sent and no money is collected.**" Demo registrations, bookings and sessions carry the **Demo** chip; the result screens say "**Demo only: nothing was sent to a center.**"
- **Simulated decisions** come from a **Demo controls** panel (available only in debug and demo builds, labelled): confirm, reject with a reason, request a correction, cancel by the center, expire a hold, change a session, advance the demo clock. They exist so that every status and state can be reviewed; they are **not** a staff tool and are unreachable in release builds (guarded by `kReleaseMode`, the existing release guard and tests).
- **No real notifications.** The demo `NotificationService` **never calls the operating system**. Reminders and booking-change notifications appear as **in-app "Demo notification" items** (Activity and a preview banner), never as phone notifications.
- **No money.** No payment screen, field, button or flow exists; fees appear as labelled demo text.
- **Isolation:** `isDemo` on every record; release builds refuse demo repositories (DS-9); demo records can never be synced; demo Schedule items never schedule reminders.

## 11. Risks

| Risk | Mitigation |
|---|---|
| Promising something no center honors | No real booking without a written agreement (RB-16) and per-center and per-group flags; demo only until then |
| Wrong seat counts | Model Q counts only Thanawia's own allocation; Model S shows a total only when reconciled; freshness rules; "not confirmed" state |
| Centers do not respond | Hold expiry shown and released at read time, SLA reminder to the operator, Contact always available |
| Minors' personal data | Minimum fields, consent, deletion, privacy review before real data |
| Scope growth | Minimal staff workflow, no payments, gated steps |
| Notification delivery limits | In-app activity is the reliable record; local reminders first; push after D7 |
| Period and session complexity | Explicit stored session lists; exceptions are staff actions with notifications; single lecture off by default |

## 12. Gate and approvals

Every major screen R1 to R6 needs its Gate 1 approval before code. B1 may start only when the owner approves **this plan, the remaining RB decisions (§13), and the governing-document amendments**. B7 onward additionally need §9.1.

## 13. Decisions

### 13.1 Decided by the owner (23 and 24 Nov 2026): see §0
Direction, roadmap, RB-1 to RB-5, RB-5b, RB-6 to RB-23 (with the changes to RB-10, RB-13, RB-15 and RB-21 and the booking-expiry rule), as recorded in §0. **No RB decision is open.**

### 13.2 What stays open
**D1-A and D1-B (§14)**, and the contact for app support (RB-17: no support email is invented), the written agreements (RB-16), the privacy review (RB-9), the dependency approvals (§9.1) and D7. These block live activation, not local demo implementation.

## 14. D1 fulfillment: the exact questions still needing the owner's answer

**Status, 24 Nov 2026: all D1-A and D1-B answers remain open.** No pilot center, contact, quota, agreement, fee policy or launch date is invented anywhere in the project: they block **live activation**, not local demo implementation. Demo data is fictional, flagged `isDemo`, labelled, and never reaches release builds.

**D1 stays open. Real registration and booking stay disabled until these are answered and a center signs an agreement.** (D1 originally covered book fulfillment; it is extended here to cover registration and booking, and the book questions are kept as D1-B.)

### D1-A: registration and booking at a center
1. **Which center or centers will be the first pilot, and who is the named contact at each?** (Horizon Learning Center in the demo data is fictional.)
2. **Will each center accept to confirm manually** and **within what time** (proposed: **24 hours**, with decisions at least daily)? Who at the center will use the staff screens (names and number of people)?
3. **How will the center allocate seats to Thanawia?** Per group and period, **how many seats** (Model Q), and **will the center honor every confirmed booking even if its other channels fill the class**? (This is the guarantee the student relies on.)
4. **Which groups, teachers and periods** (months, courses) will be offered for booking, and **who publishes and keeps the schedule and prices current**?
5. **How is the registration fee collected** (at the center, cash, another method) and **is it refundable**? Does any class fee (monthly or course) exist and how is it collected? Confirmed: Thanawia handles **no money**.
6. **What happens when a center cancels a session or a whole group** (make-up, credit, refund) and who tells the student? (The app notifies; the remedy is the center's.)
7. **What is the cancellation rule the center accepts** (the pilot proposes 24 hours before a period's first session, none in the app after it starts)? Any longer deadline?
8. **Who is responsible for the student data** the center receives (the center's own obligations), **and who will review the privacy notice and consent text** (legal review)? How long may the center keep the data?
9. **What is the support route** when a student and a center disagree (RB-17)?
10. **Are there online groups without a center?** If yes, **who is the designated representative** for each teacher (RB-18)?
11. **Who signs the written agreement for Thanawia**, and **will the app name the pilot centers** (public listing of "bookings enabled")?
12. **What is the pilot size and start date** (number of centers, groups and students) and **how will it be measured** (the success metrics in PRD §14)?

### D1-B: books (unchanged, for Phase 10, after Phase B)
Pickup, cash on delivery or both; delivery areas; fees; cancellations and returns; who fulfils orders.
