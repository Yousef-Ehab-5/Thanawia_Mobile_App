# Phase B: proposed document amendments (NOT applied)

| | |
|---|---|
| Status | **PROPOSAL for the owner's review (23 Nov 2026).** **`CLAUDE.md`, the PRD, the screen specifications, the design system and ADR-001 are unchanged on this branch.** The owner authorized *preparing* these amendments; each is applied only after the owner approves it. |
| Branch | `phase-b-registration-booking-planning` (from `phase-5-discovery-completion` at `54a9823`). Phase 5 is untouched and unmerged. |
| Owner-supplied files | `docs/documents/*.pdf` and `*.png` are never modified. The PRD (`docs/documents/PRD.md`) was written for this project; its SHA-256 is not among the protected hashes (PRD §16), but it is amended only on approval and the four protected hashes are re-checked after any edit. |
| Unchanged by design | The rule against fabricated data; the release guard (DS-9); Architecture A1; Phase 5 status. |

## 1. `CLAUDE.md`

| # | Where | Current | Proposed |
|---|---|---|---|
| 1.1 | **Project** | "…helps Egyptian secondary-school students and parents discover teachers, centers, branches, schedules and prices, and browse study books. V1 scope… is in `docs/documents/PRD.md`…" | Append: "From Phase B it also supports **annual center registration**, **booking a place in a teacher's group** (in person or online) with **verified seat availability**, a **Schedule** tab of confirmed sessions, **lecture reminders and booking-change notifications**, and a **minimal center-staff workflow**. Plan: `docs/decisions/phase-b-plan.md`." |
| 1.2 | **Current status** | (Phase 5 text) | Add: "**Phase B (registration, booking, Schedule) is in planning** on `phase-b-registration-booking-planning`; no code until the plan, the amendments and Gate 1 specs R1–R6 are approved. Phase 5 still awaits the owner's final Gate 2 approval and is not merged." |
| 1.3 | **Hard rule 2**, fabricated data | "No invented teachers, centers, phone numbers, prices, schedules, ratings, verified badges, seat counts or links presented as real. Demo data is fictional, flagged `isDemo`…" | Add: "**Seat counts are shown only from a fresh capacity verification record**; no registration, booking, confirmation, fee, reminder or notification is ever shown as real unless the server created it. A request is `pending`, never confirmed, until a center decides. Demo flows end in a labelled 'Demo only: nothing was sent' result and never schedule reminders." |
| 1.3b | **Hard rule 3**, scope | "Cart, checkout and orders are conditional… Booking, payments, reviews, notifications, dashboards, AI, in-app maps, Arabic UI and web are out of V1." | "Cart, checkout and orders remain **conditional on D1**. **Registration, booking, Schedule and notifications are in scope from Phase B** (plan: `phase-b-plan.md`). **Online payments, ratings and reviews, experience claims, video lessons, teacher or center dashboards beyond the minimal staff workflow (R6), AI, in-app maps, Arabic UI and web remain out.**" |
| 1.4 | **Hard rule 7**, security | "Row Level Security on every table; public reads only for published records; users access only their own profile, favorites and orders; admin roles only via the `staff_roles` table…" | Add: "Users access only their own **registrations, bookings, preferences and notifications**. **Center staff are scoped to one center** (`staff_roles.center_id`) and act only through RPCs that enforce the status transitions; clients never write status columns. **Overbooking is prevented on the server** (group row lock, re-check on confirmation, constraints, idempotency keys) and is covered by concurrency tests." |
| 1.5 | **New hard rule 10**, booking integrity | (none) | "**Registration and booking integrity.** One active registration per student, center and academic year; a booking can be confirmed only with a confirmed registration and an available verified seat; no payment processing exists until a payments phase is approved; fees are recorded as status only; no center is enabled without a written agreement (RB-16)." |
| 1.6 | **Data model** | "center → branches; teacher ↔ branch via **offerings**…; schedule slots belong to offerings." | Add: "…**class groups** (an offering with capacity, scope, billing unit and dates) accept **bookings**; **registrations** belong to a student, a center and an academic year; **seats left are derived**, never stored." |
| 1.7 | **Folders / planned features** | "`home`, `explore`, `teacher_profile`, `center_profile`, `branch_details`, `saved`, `books`, `auth`, `onboarding`, `account`" | Replace `saved` by `schedule`; add `registration`, `booking`, `staff`, `notifications`. Add repositories `RegistrationRepository`, `BookingRepository`, `ScheduleRepository`, `StaffRepository` and a `NotificationService` interface, each with `Demo…` and `Supabase…` implementations (ADR-001 amendment A1.3, §5). |
| 1.8 | **Rules / Time** | "Time comes from an injected clock…" | Add: "Hold expiry, session times and reminders use the injected clock and Africa/Cairo." |
| 1.9 | **Tests** | "demo repositories double as test fakes…" | Add: "Server rules (statuses, seats, RLS, overbooking) have database tests; the app has widget journeys for registration, booking and Schedule." |
| 1.10 | **Dependencies** | rule 5 stays | Add the expected, **unverified** packages (local notifications, timezone, push service) to the list in `dependencies.md` as *candidates only*; each follows rule 5. |

## 2. PRD (`docs/documents/PRD.md`)

| # | Section | Current | Proposed |
|---|---|---|---|
| 2.1 | §1 Positioning | "Not an LMS, not a video-course platform, **not a booking system in V1**." | "Not an LMS, not a video-course platform, **not a payments platform**. A local discovery app that also lets students **register at a center and book a place in a group**, confirmed by the center." |
| 2.2 | §4 Roles | Teacher, center manager, seller "Not in V1. No self-service accounts or dashboards." | Add **Center staff** (one center; decides registrations and bookings, manages capacity) and optional **Group representative** (named groups). "No other self-service teacher, center or seller accounts or dashboards." Student: "registers at centers, books classes, sees a Schedule, gets reminders." Parent: "may register and book for the student (RB-15)." |
| 2.3 | §5.1 In scope | F1–F14 | Add **F15** Annual center registration · **F16** Group booking, in person and online, with verified seat availability · **F17** Schedule tab · **F18** Reminders and booking-change notifications · **F19** Center-staff workflow (minimum) · **F20** Center and Teacher profile redesign (R1, R2). F11 "Saved screen" becomes "Saved teachers and centers in Profile" (RB-13). |
| 2.4 | §5.2 Conditional | D1 = book fulfillment | Keep as is (**books only**). Add: "Registration and booking fulfillment depends on **RB-16** (written agreement per center), **not on D1**. D1 remains unconfirmed." |
| 2.5 | §5.3 Out of scope | "Online class booking, online payments and subscriptions, … public ratings and reviews, **notifications**, … teacher/center/seller dashboards, … video lessons…" | Remove "online class booking" and "notifications". Keep: online payments and subscriptions, QR attendance, public ratings and reviews, experience claims, video lessons, AI, parent-linked accounts, conflict detection, in-app maps, Arabic UI, web, dashboards **other than the minimal staff workflow (R6)**. |
| 2.6 | §6 Journeys | A to D | Add **E: Register at a center** (center profile → Start registration → form → review → pending → confirmed), **F: Book a class** (teacher profile → format → group → Book your seat → [registration if needed] → pending → confirmed → Schedule), **G: Follow my schedule** (Schedule → session → reminder), **H: Staff decides** (queue → approve or reject → student notified). Launch success definition gains: "a student registers and books a class; a center confirms; the session appears in Schedule and a reminder fires." |
| 2.7 | §7 FR-4 | "No ratings, student counts, 'verified' badges or seat counts are shown unless backed by a verification record." | **Keep the sentence.** Add: "Seat counts are shown only while the group's **capacity verification** is no older than 14 days (RB-11); otherwise 'Seat availability not confirmed' and booking is disabled." |
| 2.8 | §7 new FRs | FR-1 to FR-14 | **FR-15** Registration (once per center and year; never asked twice; statuses pending, confirmed, rejected, canceled; fee shown as status only). **FR-16** Booking (scope and price unit explicit; pending until a center confirms; one active booking per student, group and period). **FR-17** No overbooking (server-enforced). **FR-18** Schedule (confirmed sessions only; pending separate; Africa/Cairo). **FR-19** Notifications (reminders only for confirmed, non-demo bookings; wording of R5 §5.2; permission in context; in-app activity). **FR-20** Staff scope (a staff user acts only on their center; reasons required; audit). **FR-21** Demo isolation (demo flows labelled, nothing sent, absent from release). **FR-22** Privacy (minimum fields, consent, deletion, parent contact for minors). |
| 2.9 | §8 Screen inventory and navigation | "Bottom tabs **Home · Explore · Saved · Profile**… S10 Saved" | Tabs **Home · Explore · Schedule · Profile**. S10 Saved becomes a Profile list. Add **R1** Center profile v2, **R2** Teacher profile v2 (supersede S08 and S07 in part), **R3** Registration, **R4** Booking, **R5** Schedule and notifications, **R6** Center-staff workflow, as major screens (Gate 1 and Gate 2). |
| 2.10 | §9 Data and operations | "Internal data management (pilot): the owner manages data directly in the Supabase dashboard…" | Add a paragraph for **center staff** (R6): scope, audit, the operator fallback, and the rule that capacity must carry a verification record. D4's triggers gain "more than ~30 staff decisions a week". |
| 2.11 | §13 Roadmap | Phases 0 to 13 | Insert **Phase B (steps B1 to B10)** per plan §9 and RB-19; Books and Ordering follow Phase B unless the owner decides otherwise. |
| 2.12 | §14 Success metrics | Pilot metrics | Add: "Median time from request to center decision; share of requests decided before hold expiry; seats overbooked (target 0); share of confirmed bookings that attend (later)." |
| 2.13 | §15 Decisions | D1 to D10 | **Leave D1 open and unchanged.** Add the table **RB-1 to RB-19** from `phase-b-plan.md` §13, all *Open*, with the proposed defaults. |
| 2.14 | §16 Source documents | Hashes of owner files | Add: "Reference image for Phase B visual direction (supplied 22–23 Nov 2026, stored at …)" **only if the owner wants the file added to `docs/documents/`** (it is currently not in the repository; adding it is an owner action). |

## 4. Screen specifications

| Spec | Proposed change |
|---|---|
| S07 Teacher profile | Add a status line "Superseded in part by R2 (layout and group selection) once R2 is approved". Contact, Directions, verification, demo and T-rules remain. |
| S08 Center profile, F8 | Add the same line pointing to R1. Branch selector, C-rules, Contact and Directions remain. |
| S10 Saved | Mark "Replaced as a tab by R5; list moves to Profile (RB-13)". |
| S03 Onboarding | Add: the Study preferences prefill the registration form (R3 §3). No change to S03 rules. |
| Contact and Directions addendum | No change; the Contact and Directions buttons move under the profile header (R1 §8, R2 §7). |

## 5. Design system (Gate 0 amendment, to be proposed separately with the Phase B Gate 1)

New components, built from existing tokens, each with states and accessibility notes: **Tab bar** (3 tabs), **Segmented control** (In person / Online), **Selectable group card** (radio, 2-dp selected border), **Registration status card**, **Status badge** (pending, confirmed, rejected, canceled, full; icon plus text), **Seat indicator**, **Grade filter button**, **Booking summary card**, **Form field group with inline errors and consent checkbox**, **Date heading and session row** (Schedule). New semantic usage of existing colors for status (never color alone). Calendar icon for the Schedule tab.

## 6. ADR-001 amendment A1.3 (to be recorded on approval)

New repository interfaces (`RegistrationRepository`, `BookingRepository`, `ScheduleRepository`, `StaffRepository`) with `Demo…` and `Supabase…` implementations; a `NotificationService` interface (local reminder scheduler; push registration) with fakes; statuses as sealed types with pure transition rules in `core`/`data`; seat math as a pure function mirrored by the server (the server is authoritative); injected clock for holds and reminders; the staff area as feature `staff` behind a role provider that is only a UI hint (the server enforces).

## 7. Dependencies expected (candidates only; none verified or approved)

| Need | Candidate class | Notes |
|---|---|---|
| Local reminders | A local-notifications plugin and a timezone package | Android 13 permission, exact-alarm trade-off, iOS permission |
| Push | Firebase Cloud Messaging via a Flutter plugin, or another provider | Apple Developer account and APNs (D7); privacy disclosure; token storage |
| Backend | `supabase_flutter` (already planned for Phase 7) | RLS and RPC tests with the Supabase CLI |
Each follows `CLAUDE.md` rule 5 (purpose, maintenance, license, Android and iOS support, compatibility, native config) and needs approval first.

## 8. Order in which I propose to apply these
1. Owner approves the plan and RB-1 to RB-19 defaults (or changes them).
2. Apply sections 1 and 2 (rules and PRD) in one documentation commit, re-check the four protected hashes.
3. Apply sections 4 to 6 with the Gate 1 specs R1 to R6 as approved.
4. Only then start B1.
