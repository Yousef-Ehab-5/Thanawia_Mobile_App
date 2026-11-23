# Phase B plan record: Annual registration, booking and Schedule

| | |
|---|---|
| Status | **PLANNING ONLY. Draft 1 (23 Nov 2026) for the owner's review.** Nothing here is approved. No code, dependency, backend change or amendment to `CLAUDE.md` or the PRD has been made. |
| Branch | `phase-b-registration-booking-planning`, created from `phase-5-discovery-completion` (`54a9823`). Phase 5 is unchanged, unmerged and **still awaits its own final Gate 2 approval; this document is not that approval.** Local only, not pushed. |
| Owner direction (23 Nov 2026) | Choose option C: support **annual center registration** completed in the app; **booking a place in a specific teacher's group**; **in-person and online**; **verified seat availability**; **Saved replaced by Schedule** (Home / Explore / Schedule / Profile); **confirmed booked sessions appear in Schedule**; **lecture reminders and booking-change notifications**. Ratings, reviews, experience claims and video lessons stay out. The rule against fabricated data stays. |
| What the owner did **not** say | That fulfillment agreements or payment arrangements exist. **D1 is not confirmed** and nothing in this plan confirms it. Online payments are **out of this phase** (§8). |
| Companion documents | Gate 1 specs `R1`–`R6` in `docs/design/screens/` · proposed amendments in `docs/decisions/phase-b-document-amendments.md` · the reference image supplied with the request (visual direction only) |

## 1. What exists today (inspected)

| Area | Today | Gap for Phase B |
|---|---|---|
| Discovery | Home, Explore, Teacher profile, Center profile (Available classes, branch selector), Contact, Directions, onboarding, Study preferences. All on labelled **demo** data behind repository interfaces; release builds refuse demo data (DS-9). | Redesign of the two profiles (R1, R2) |
| Data model | `Offering` (teacher, location, subject, grades, **group label**, price, slots, verification) is the closest thing to a "group". `Price` has `PriceUnit.perSession / perMonth`. `Branch`, `BranchProfile`, `CenterProfile` read models. | No academic year, **no capacity or seat count**, no registration, no booking, no start date, no course scope, no online platform field |
| Navigation | Tabs **Home / Explore / Saved / Profile**. Saved is a placeholder (favorites planned for Phase 8). | Replace Saved with Schedule |
| Backend and accounts | None. Phases 7 (Supabase) and 8 (accounts) are not started. | Registration and booking **need an account and a server**: seats cannot be verified or protected from overbooking on the device |
| Notifications | None. No local or push notification package. | New dependencies (verification needed), permissions, Apple account for iOS push (D7) |
| Admin | PRD §9: owner uses the Supabase dashboard; **no center or teacher accounts or dashboards in V1** (PRD §4, §5.3). | A minimal center-staff workflow (R6) |
| Rules that block this today | CLAUDE.md rule 3 and PRD §5.3 (booking, notifications and dashboards are out of V1); PRD FR-4 (no seat counts without a verification record); PRD §1 positioning ("not a booking system in V1"); D1 | Amendments (see the amendments document); FR-4 is **kept** and extended, not weakened |

## 2. Product scope of Phase B

**In scope**
1. **Annual center registration**: a student's record for one center and one academic year, completed in the app, reviewed by center staff (R3).
2. **Booking a place in a group** of a teacher, in person (at a center branch) or online, with **verified seat availability** (R2, R4).
3. **Registration inside booking:** a student who is not yet registered at the center can complete the registration during the booking flow; a student already registered (pending or confirmed) for that center and year **never fills the form again** (R3 §6, R4 §5).
4. **Schedule tab** replaces Saved: confirmed booked sessions by date; pending requests shown separately and never as confirmed (R5).
5. **Notifications:** lecture reminders and booking-change notifications (R5), promised in the UI **only where implemented**.
6. **Center-staff workflow:** approve or reject registrations, manage and verify capacity, confirm or reject bookings (R6).
7. **Redesigned Center and Teacher profiles** following the reference (R1, R2), *including* the registration card, tabs, group selection and booking summary.

**Out of scope (unchanged)**: ratings, reviews, experience claims, video lessons ("Watch a sample lesson"), online payments and refunds, wallets, QR attendance, teacher self-service accounts and dashboards beyond the minimal staff workflow, chat, books and ordering (other phases), Arabic UI, web.

## 3. Principles carried over (non-negotiable)

1. **No fabricated data.** No invented seats, registrations, bookings, confirmations, fees or reminders. A number of seats is shown **only** when it is backed by a capacity verification record that is fresh (§6.2). Demo flows are isolated, labelled **Demo**, and never reach release builds.
2. **No fake success.** An action is shown as done only after the server has accepted it. A request is "Pending", never "Confirmed", until a center decides.
3. **Server-enforced rules.** Statuses, capacity and "who may decide" are enforced by the database and RPCs, not by the UI (CLAUDE.md rule 7, PRD FR-14).
4. **Approval gates.** Each major screen has a Gate 1 spec before code and Gate 2 screenshots before merge.
5. **Architecture A1** (feature-first MVVM, Riverpod, repositories behind interfaces, demo and Supabase implementations, injected clock, money in piasters, Africa/Cairo) is unchanged.

## 4. Statuses

### 4.1 Registration (one per student, center and academic year)

| Status | Meaning | Student sees | Seat effect |
|---|---|---|---|
| *(none)* | Never submitted | "Not registered" and the registration action | none |
| **pending** | Submitted; waiting for the center | "Registration pending" | none |
| **confirmed** | The center approved it | "Registered for {year}" | none |
| **rejected** | The center declined it, with a reason | "Registration not approved" + reason + contact | releases any booking waiting on it |
| **canceled** | Withdrawn by the student or by the center | "Registration canceled" | cancels bookings that depend on it |
| *(derived)* **expired** | The academic year has ended | "Registered for {past year}" and a new-year action | none |

Transitions: `submit → pending`; `pending → confirmed | rejected | canceled`; `confirmed → canceled`. `rejected` and `canceled` are final for that record; the student may submit a **new** registration if the center is still open (one active record per student, center and year, enforced by a partial unique index).

### 4.2 Booking (one per student and group, per scope and period)

| Status | Meaning | Student sees | Seat effect |
|---|---|---|---|
| **pending** | Requested; **holds a seat** until the center decides or the hold ends (default 48 h, RB-3) | "Awaiting confirmation" | holds 1 seat |
| **confirmed** | The center confirmed; sessions appear in Schedule | "Confirmed" | consumes 1 seat |
| **rejected** | The center declined, with a reason; or the registration it depends on was rejected | "Not confirmed" + reason | releases the seat |
| **canceled** | By the student (allowed window, RB-4), by the center (with a reason), or **automatically when a pending hold times out** (reason "no decision in time") | "Canceled" + who and why | releases the seat |
| *(derived)* **completed** | The booked period has ended | in a "Past" list | none |

Transitions: `request → pending`; `pending → confirmed | rejected | canceled`; `confirmed → canceled`. **A booking can be confirmed only when the student's registration for that center and year is `confirmed`** (checked by the server at confirmation). A booking may be *requested* while the registration is `pending` (it then waits and is shown as "Awaiting registration approval"); if the registration is rejected or canceled, the booking is rejected or canceled with that reason.

### 4.3 Fees and confirmation (no payment processing)

Fees are **collected by the center outside the app** in this phase. The app records a **fee status** set only by center staff:

| Fee status | Meaning | Rule |
|---|---|---|
| `not_applicable` | The center charges no registration fee | none |
| `due` | A fee is required and not yet marked received | Shown as "Fee due at the center: EGP X" |
| `received` | Staff marked it received (date, by whom) | Shown as "Fee received at the center on {date}" |

Each **center chooses one policy** (decision RB-5, proposed default **A**):
- **A, confirm now, fee due at the center:** the registration can be confirmed while the fee is `due`; the student is told to pay at the center. Simplest, no money flow in the app.
- **B, confirm after the fee is received:** the registration stays `pending` ("Awaiting fee") until staff mark it `received`, then staff confirm. Safer for the center, slower for the student.

The app **never** says "paid" unless staff marked `received`, and never takes money. Booking prices (per session, month or course) are **information**: confirmation reserves the seat; payment is arranged with the center. Online payments are a later, separate phase (§8).

## 5. Seat availability and overbooking prevention

### 5.1 What "verified seat availability" means
- Each group has a **capacity** entered by authorized staff, with a **verification record** (who, when, how).
- A seat count is displayed **only** while that record is fresh (default **14 days**, RB-11). After that the card says **"Seat availability not confirmed. Ask the center."** and booking is **disabled** for that group (the safe default).
- `seats left = verified capacity − (confirmed bookings + pending bookings whose hold has not ended)`. It is **derived**, never stored as a second copy (ADR-001), and computed by the server inside a function that also enforces the rules.
- A full group shows **"Full"** and cannot be booked. No waitlist in the first release (RB-6).

### 5.2 How overbooking is prevented (server side, defence in depth)
1. **One RPC to request a booking** (`request_booking`), running in a single transaction that **locks the group row** (`SELECT … FOR UPDATE`), re-reads capacity and the current seat consumers **under the lock**, checks the rules (group open, capacity record fresh, no duplicate booking, registration state), and only then inserts. Two simultaneous requests for the last seat are serialized: exactly one wins.
2. **Confirmation re-checks under the same lock** (`decide_booking`), so staff cannot confirm more than the capacity even with stale screens.
3. **Capacity changes are guarded:** capacity cannot be lowered below the seats already consumed.
4. **Constraints as the last line:** a partial unique index prevents the same student holding two active bookings for the same group, scope and period; a constraint trigger rejects an insert that would exceed capacity even if a future code path bypassed the RPC.
5. **Holds expire** (default 48 h): availability treats expired holds as free **at read time**, so correctness does not depend on a scheduled job; a job (`pg_cron`, or an Edge Function if cron is unavailable) then records the cancellation and notifies the student.
6. **Idempotency:** each request carries a client-generated key (unique per user), so a retry after a network failure never double-books.
7. **Tests:** a concurrency test fires N parallel requests for K seats and requires exactly K successes; RLS tests prove students cannot write statuses or read others' rows; property tests cover every status transition; the app test fakes cover the "someone took the last seat" response (R4 §8).

The client never decides availability: it shows what the server last returned and handles a "just filled" answer gracefully.

## 6. Backend changes (outline; detailed design belongs to Phase 7 and step B7)

New tables (names provisional): `academic_years`; `center_registration_settings` (per center and year: open window, fee amount and policy, required fields, text shown to students); `registrations` (student, center, year, status, fee status, form snapshot, decided by/at, reason); `class_groups` (extends or wraps an offering: capacity, scope, billing unit, start/end dates, `accepts_bookings`, online platform and joining method); `capacity_verifications`; `group_sessions` (derived occurrences, or generated on demand, in Africa/Cairo); `bookings` (student, group, scope, period or session date, status, hold expiry, idempotency key, reason, decided by/at); `booking_events` and `registration_events` (insert-only audit trail); `notification_outbox`, `device_tokens`, `reminder_preferences`; `staff_roles` extended with a **center scope**.

New RPCs (all `SECURITY DEFINER` with a fixed `search_path`, input validation, no raw SQL from clients): `submit_registration`, `cancel_registration`, `decide_registration`, `mark_registration_fee`, `request_booking`, `cancel_booking`, `decide_booking`, `set_group_capacity`, `group_availability`.

### 6.1 Access control (RLS summary)

| Who | May | May not |
|---|---|---|
| Guest | Read published listings and `group_availability` (seat count only when verified and fresh) | See any registration, booking or student data |
| Student (signed in) | Read and cancel **only their own** registrations, bookings, preferences and notifications; call the submit/request RPCs | Write any status column directly; read another student; decide anything |
| Center staff (`staff_roles` with `center_id`) | Read registrations and bookings of **their center only**; decide them through RPCs; set and verify capacity; mark fees | Read another center's data; change a decided status except through allowed transitions; grant roles |
| Teacher representative (RB-18, optional) | Same as staff but only for named teacher groups | Anything outside those groups |
| Operator (owner) | Dashboard access with MFA for corrections; every change audited | Use the service-role key in the app or repo |

Staff roles are granted **only** through the table, never through sign-up or client code (CLAUDE.md rule 7). Students' contact details are visible to a center **only** through the registration form they chose to submit, with the consent shown in R3.

### 6.2 Data protection
Students are minors in most cases. The registration form collects the minimum (R3 §3), shows what is shared and with whom, requires a parent or guardian contact for under-18 students, supports **account deletion** (personal data removed; booking and seat history kept only in anonymized form), and needs a **privacy policy review** before any real data is collected (RB-9). This plan is not legal advice.

## 7. Minimum center and admin workflow (summary; full spec in R6)

Centers do not have accounts today. The minimum needed for the product to work is a **role-gated center-staff mode** with three queues: **Registrations** (approve, reject with reason, mark fee), **Bookings** (confirm, reject with reason, cancel), and **Groups and capacity** (set and verify capacity, open or close a group, see the roster). Proposed default (RB-2): these are **in-app screens behind `staff_roles`** (no web platform), hidden from everyone else; as a **pilot fallback** the operator can act on a center's behalf through audited SQL functions in the Supabase dashboard (never direct table edits). This amends PRD §5.3's "no center dashboards" and §9; it is the smallest workflow that lets a request ever become confirmed.

## 8. Online payments are separate

Not in Phase B. The first release records **fee status only**. A later phase ("Payments") would need: a payment provider and Egyptian merchant account, refunds and receipts, PCI scope decisions, a payment state machine added next to the booking statuses, reconciliation, and legal and tax advice. Booking and registration statuses are designed so that "payment received" can be added as a condition **without changing the existing statuses** (a new fee/payment status next to them, §4.3).

## 9. Steps, sizes and order

Sizes: S ≈ days, M ≈ 1–2 weeks, L ≈ 3+ weeks, for one developer plus review gates (estimates, not commitments).

| Step | Content | Specs | Depends on | Size |
|---|---|---|---|---|
| **B0** | This planning and Gate 1 specs, amendments proposed | R1–R6, amendments | Owner direction | done when approved |
| **B1** | Domain models, pure rules (statuses, seat math, session generation, fee policy), repository **interfaces**, **Demo** implementations (labelled, isolated), unit tests | R3 §4, R4 §6, plan §4–5 | B0 approved | M |
| **B2** | Navigation: Saved → Schedule tab (empty and signed-out states), route and l10n changes, favorites relocated (RB-13) | R5 §2 | B0 | S |
| **B3** | Center profile v2: tabs, registration card, class cards, sticky action (UI on Demo data) | R1 | B1, Gate 0 amendment for new components | M |
| **B4** | Teacher profile v2: In person / Online, group selection, booking summary, sticky "Book your seat" | R2 | B1, B3 components | M |
| **B5** | Registration flow and booking flow screens (on Demo data, with sign-in gate stub) | R3, R4 | B3, B4 | L |
| **B6** | Schedule tab content, local lecture reminders (dependency verification: local notifications, timezone) | R5 | B1, B2 | M |
| **B7** | Backend: migrations, RLS, RPCs, concurrency and RLS tests, Supabase repositories for B1 interfaces | plan §5–6 | Phase 7 foundation, Phase 8 auth | L |
| **B8** | Center-staff workflow | R6 | B7 | L |
| **B9** | Booking-change notifications: in-app activity list, then push (FCM, APNs) | R5 §5 | B7, D7, Apple account | M |
| **B10** | Hardening and **pilot readiness**: end-to-end tests, accessibility, device matrix, written agreement with each pilot center, privacy review | all | B8, B9 | M |

**Proposed order against the existing roadmap (owner decision RB-19):** Phase 5 closes → **B1–B6 on Demo data** (as Milestone 1 was) → Phase 7 backend (with B7) → Phase 8 accounts (without favorites first) → **B8, B9** → Phase 9 data workflow → B10 → Phase 11–12. **Books (Phase 6) and Ordering (Phase 10)** move after Phase B unless you decide otherwise. Nothing in B1–B6 submits anything real: demo flows are labelled and release builds still refuse demo data.

## 10. Demo flows (prototype data) without fake transactions

- Demo repositories run an **in-memory state machine** so every screen and state can be reviewed (pending, confirmed, rejected, canceled, full, not confirmed).
- Every demo screen carries the **"Demo" label**, and a submission ends in a **"Demo only: nothing was sent to a center"** result, never a confirmation presented as real. Reminders and notifications are **not scheduled** for demo bookings.
- Demo capacity is fictional and flagged `isDemo`; the same release guard and policy tests apply; no real phone numbers or fees.

## 11. Risks

| Risk | Mitigation |
|---|---|
| Promising something no center honors | No booking is enabled for a center without a written agreement (RB-16) and a per-center feature flag |
| Stale or wrong seat counts | Verified capacity with freshness; "not confirmed" state disables booking; derived counts under lock |
| Centers do not respond | Hold expiry (RB-3), SLA reminder to the operator, clear "pending" copy, Contact button always available |
| Minors' personal data | Minimum fields, consent text, deletion, privacy review before launch |
| Scope growth (staff tool, notifications, payments) | Minimal staff workflow only; payments excluded; each step gated |
| Notification delivery limits (OS battery rules, iOS needs an Apple account) | Local reminders first; in-app activity list as the reliable record; push after D7 |
| Complexity of per-session seats for single-lecture bookings | Per-group flag, default off; a separate seat quota for drop-ins (RB-7) |

## 12. Decisions needed from the owner

The full list, with proposed defaults, is in **§13**. Until they are answered, B1 can start only after you approve the plan and the amendments; B7 and later cannot start without RB-1 to RB-5, RB-9 and RB-16.

## 13. Fulfillment and product decisions (RB-1 to RB-19)

`RB-n` decisions belong to registration, booking and Schedule. **D1 (book fulfillment) is unchanged and still open.** None of these is decided; the proposed default is what I would build if you accept it.

| ID | Decision | Proposed default | Needed by |
|---|---|---|---|
| **RB-1** | Who confirms registrations and bookings | **Center staff, manually.** Never automatic. | B1 |
| **RB-2** | Staff tooling | **In-app staff mode behind `staff_roles`** (R6); operator fallback through audited SQL functions for the first pilot | B8 |
| **RB-3** | How long a pending booking holds a seat | **48 hours**, then auto-cancel with notification; registrations do not expire but the operator is reminded after 72 h | B1 |
| **RB-4** | Cancellation by the student | Pending: any time. Confirmed: up to **24 h before the first session of the period**; later, contact the center. No refunds handled in the app. | B1 |
| **RB-5** | How a registration fee affects confirmation | **Policy A:** confirm now, fee due at the center, per-center switch to **B** (confirm after fee received). No payment in the app. | B1, B8 |
| **RB-6** | Waitlist when a group is full | **None** in the first release ("Full") | B4 |
| **RB-7** | Booking scopes at launch | **Monthly package and full course** at launch; **single lecture** modeled but enabled **per group**, default **off** | B1 |
| **RB-8** | Academic year and registration window | A center-defined year (for example 2026–2027) with open and close dates; one registration per center and year | B1 |
| **RB-9** | Registration form fields and consent | Student name, grade/system/track and area (from Study preferences), parent or guardian name and phone (required under 18), optional student phone, optional school, optional note; **no national ID, no photo**; explicit consent to share with that center. Privacy review before real data | B5 |
| **RB-10** | Who may register and book | **Signed-in users only** (email and password, PRD FR-9); a parent may act for a student; guests browse freely | B5 |
| **RB-11** | When a seat count may be shown | Only with a capacity verification **newer than 14 days**; otherwise "Seat availability not confirmed" and booking disabled | B1 |
| **RB-12** | Notification channels | **Local lecture reminders** (default 1 hour before, options 30 min / 3 h / off) in B6; **booking-change notifications** as an in-app activity list plus push in B9 | B6, B9 |
| **RB-13** | Where favorites live now that Saved is replaced | **Profile → "Saved teachers and centers"** (Phase 8); the bookmark on profiles stays hidden until then | B2 |
| **RB-14** | What Schedule shows | **Confirmed** sessions only on the calendar list; **pending** requests in a separate "Awaiting confirmation" section; rejected and canceled in "Past and canceled" | B2 |
| **RB-15** | Registering on behalf of a student | One account holder may mark "I am the student" or "I am the parent"; one student profile per account in this phase | B5 |
| **RB-16** | Pilot centers and written agreements | **No center is enabled** until it has agreed in writing to honor confirmed bookings, answer within a stated time and keep capacity current. A per-center `registration_enabled` and per-group `accepts_bookings` flag enforce this. **This is the fulfillment agreement D1 stands for; it does not exist yet.** | B10 |
| **RB-17** | Problem and dispute contact | The center's verified Contact action plus a support email shown in Profile | B5 |
| **RB-18** | Online groups taught by independent teachers (no center) | Bookable **only** when a designated representative (staff role scoped to those groups) can confirm; otherwise shown as information with Contact | B8 |
| **RB-19** | Roadmap order and Books | As in §9: B1–B6 on Demo data first; Books and Ordering after Phase B | before B1 |
