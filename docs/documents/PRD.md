# Thanawia: Product Requirements Document (V1)

| | |
|---|---|
| Version | 0.2 (amended 24 Nov 2026 for Phase B; see §15) |
| Date | 13 Nov 2026 (amended 24 Nov 2026) |
| Owner | Yousef Ehab ++ |
| Status | **Draft.** Becomes the frozen V1 scope once approved. |
| Supersedes | Nothing. This is the first PRD of the V1 rebuild (branch `v1-rebuild`). |

This document defines **what** V1 must do and **how we know it is done**. The engineering plan explains **how** it is built. If this PRD conflicts with older documents, this PRD wins once approved. Changes to scope require the owner's approval and a new version entry in §15.

---

## 1. Product summary

Thanawia is a mobile app (Android and iOS) that helps Egyptian secondary-school students and their parents **find teachers and educational centers**: who teaches what, at which branch, on which days, and at what price. They can contact the teacher or center and get directions, **register at a center for the academic year, book a place in a teacher's group** (confirmed by the center), and follow a **Schedule** of confirmed classes. The app also lets users **discover physical study books and materials**.

**Positioning:** a trusted, local education-discovery app. Not an LMS, not a video-course platform, **not a payments platform**. A local discovery app that also lets a student **register at a center and book a place in a group**, confirmed manually by the center. Real registration and booking are enabled per center only after a written agreement exists (D1, RB-16).

**Core value:** verified, branch-level information about teachers, centers, schedules and prices, in one place.

## 2. Problems solved

1. Information about teachers and centers is scattered across Facebook pages, WhatsApp groups and word of mouth.
2. Students cannot easily see **where and when** a teacher teaches, branch by branch, or what each option costs.
3. Comparing nearby options takes many calls and messages.
4. Finding the right study book is a separate errand.

## 3. Pilot context

| Item | V1 decision |
|---|---|
| Launch area | Shoubra (Cairo) and Shoubra El Kheima (Qalyubia). Exact area list: decision D8. |
| Language | **English UI only.** All strings live in localization files so Arabic can be added later. |
| Platforms | Android and iOS from one Flutter codebase. No web or desktop app. |
| Grades | Egyptian secondary school. Exact grade/track list: decision D8. |
| Currency / time | EGP; times shown in Africa/Cairo time. |

## 4. Users and roles

| Role | V1 |
|---|---|
| Student | Main user. Browses, searches, filters, views profiles, contacts, gets directions, **registers at centers, books classes, follows a Schedule, gets reminders**, browses books. **Registrations and bookings are student-owned.** |
| Parent | **No separate account type in this phase.** Parent-managed student accounts are deferred until verified relationships, permissions and whose details appear on each booking are defined. A guardian's contact details are collected as data on the student's registration; they create no account and give no access to any record. |
| Guest (not signed in) | Can browse everything public. Must sign in to register or book (and to order, if ordering is approved). |
| Staff / admin | Curates and verifies listings through the restricted internal workflow (§9). **Admin rights are never granted through public sign-up.** |
| Center staff | A person at an enabled center. Decides that center's registrations and bookings and manages its seat quota through the in-app staff area (R6). Scoped to **one center**; the role is granted only through `staff_roles`. |
| Group representative | Optional. Staff scoped to **named groups**, for online groups taught without a center (RB-18). |
| Other teacher, center and marketplace-seller accounts and dashboards | **Not in V1.** |

## 5. V1 scope

### 5.1 In scope

| ID | Feature |
|---|---|
| F1 | Accounts: register, sign in, sign out, password reset, email verification, edit profile, **delete account** |
| F2 | Onboarding: select grade (and track if applicable), select area (manual pickers; no GPS required) |
| F3 | Home: brand bar with area, search, subject shortcuts, teacher cards, center cards, books section |
| F4 | Explore: Teachers / Centers toggle, text search, filters, sort, paginated results |
| F5 | Filters: subject, grade, area, teaching mode (in-person / online), price range, day of week |
| F6 | Teacher profile: photo, name, subjects, grades, about, teaching locations (branches), **schedule and price for the selected branch**, last-verified date, contact, and (Phase B) **format selector, group and period choice, booking summary** (R2) |
| F7 | Center profile: cover photo, name, area, description, **branch selector**, teachers at the selected branch, weekly schedule for that branch, contact, directions, and (Phase B) **annual registration card, Classes / Teachers / About tabs** (R1) |
| F8 | Branch details: address, directions, contact, opening information, all offerings at the branch |
| F9 | Contact: phone call and WhatsApp, using only verified contact details |
| F10 | Directions: opens the phone's maps app at the branch location (no in-app map in V1) |
| F11 | *(Withdrawn 24 Nov 2026.)* Favorites and the Saved screen are removed from the product. No bookmark exists on any screen. |
| F12 | Books discovery: catalog, categories/subjects, search, book details (price, availability, seller, description) |
| F13 | Book page action: **provisional.** "Contact seller" via verified seller contact (decision D3) |
| F14 | Internal data management: staff create, edit, verify, publish and unpublish listings and products (§9) |
| F15 | **Annual center registration** completed in the app: student-owned, reviewed by center staff, versioned and correctable (R3) |
| F16 | **Group booking** in person and online for a month or a course period, with verified seat availability, confirmed manually by center staff (R2, R4) |
| F17 | **Schedule** tab: confirmed sessions by date; pending requests in a separate section (R5) |
| F18 | **Reminders and notifications:** lecture reminders (default 1 hour before; 30 minutes, 3 hours or off) and booking-change notifications with an in-app activity list (R5) |
| F19 | **Center-staff workflow** (minimum): registrations, bookings, seat quota and sessions (R6) |
| F20 | Center and Teacher profile redesign (R1, R2) |

### 5.2 Conditional (built only after the owner confirms the fulfillment policy, decision D1)

| ID | Feature |
|---|---|
| C1 | Shopping cart |
| C2 | Checkout / order request (fulfillment method, recipient details) |
| C3 | Order confirmation with a server-issued order number |
| C4 | My orders: history and status |
| C5 | Staff order processing (status changes) |

Until D1 is confirmed, **no part of V1 depends on a delivery or payment process.** D1 stays **open** (D1-A registration and booking, D1-B books). **Real registration and booking are enabled for a center only after D1-A is answered and that center has signed a written agreement (RB-16).** Local demo development does not depend on D1.

### 5.3 Out of scope for V1

Online payments and subscriptions, refunds and wallets, QR attendance, public ratings and reviews, experience claims, **favorites and the Saved screen**, parent-managed and parent-linked accounts, teacher/center/seller dashboards **other than the minimal staff workflow (R6)**, AI recommendations or assistants, smart schedule builder, schedule or travel-time conflict detection, teacher comparison, follow/announcements, sponsored listings, loyalty/referrals, video lessons ("Watch a sample lesson"), study materials/LMS, in-app map browsing, Arabic UI, web app.

## 6. User journeys

**A: Discover a teacher.** Open app → (first run: grade, area) → Home → search or tap a subject → Explore → filter → open teacher → choose a teaching location (branch) → see that branch's schedule and price → contact or get directions.

**B: Explore a center.** Home or Explore (Centers) → center profile → choose a branch → see that branch's teachers and weekly schedule → open a teacher, or contact the center / get directions.

**C: Discover a book.** Home books section → catalog → filter by subject → book details → contact seller (provisional). *If ordering is approved later:* add to cart → checkout → confirmation → My orders.

**D: Manage account.** Profile → edit name / grade / area → sign out, or delete account (with confirmation).

**E: Register at a center.** Center profile → Start registration → form (prefilled from Study preferences) → review → submit → **pending** → the center confirms or rejects; a pending application can be viewed, edited (versioned) and corrected; a rejected one is resubmitted within a configurable limit, with a staff-assisted retry at the limit.

**F: Book a class.** Teacher profile → In person / Online → group → booking period → Book your seat → registration if needed (never asked twice) → review (sessions, price, hold end, cancellation deadline) → **pending** → confirmed by the center → appears in Schedule.

**G: Follow my schedule.** Schedule → confirmed sessions by date → session or booking details → reminder before the lecture; pending requests wait in "Awaiting confirmation"; expired holds show as Expired.

**H: Staff decides.** Staff area → registrations / bookings / seat quota → approve, reject or return for correction, with a reason → the student is notified.

**Launch success definition:** a student can sign up, set an area, search for Physics, filter by location, open a teacher, identify the specific branch, schedule and price, contact the verified source, register at a center, book a class and see it in Schedule once the center confirms it. Staff can correct and publish listings securely.

## 7. Functional requirements and acceptance criteria

| ID | Requirement | Acceptance criteria |
|---|---|---|
| FR-1 | Branch-accurate data | On teacher and center profiles, changing the branch changes the teacher list, schedule, address and prices together. A center-wide schedule is never shown as if it applied to every branch. |
| FR-2 | Price display | Prices show as "EGP X / session" (or "/ month"). When a teacher's prices differ by branch, cards show "From EGP X". Prices are never negative. |
| FR-3 | Schedule display | Slots are sorted by day of the week (first day of the week to be confirmed in the screen specification), then by start time, and shown in 12-hour format (e.g. "Sunday · 6:00–8:00 PM"). Expired slots are hidden automatically. End time is always after start time. |
| FR-4 | Trust signals | Every teacher, center and branch shows a "last verified" date when one exists. No ratings, student counts, "verified" badges or seat counts are shown unless backed by a verification record. A seat count is shown only for a pool Thanawia can account for completely and only while its verification is fresh (Thanawia seat-quota confirmation: 14 days). It reads "{n} seats available through Thanawia"; the center's total remaining seats are never shown. Otherwise "Seat availability not confirmed" and **new** bookings are disabled; existing confirmed bookings and their schedule are never hidden. |
| FR-5 | Search and filters | Search matches teacher names, center names and subjects. Active filters show as removable chips. "Reset" clears all. No-result searches show a helpful empty state. |
| FR-6 | Contact | Contact buttons appear only when a verified phone/WhatsApp exists. Tapping opens the dialer or WhatsApp. If the action fails, the user sees a clear message. |
| FR-7 | Directions | Opens the device's maps app at the branch coordinates/address. Hidden if the branch has no location. |
| FR-8 | *(Withdrawn)* | Favorites and the Saved screen are removed from the product (24 Nov 2026). |
| FR-9 | Accounts | Sign-up needs name, email, password (≥ 8 characters) and acknowledgment of the privacy policy. Password reset works through an email link. Delete account removes the user's personal data and favorites after confirmation. |
| FR-10 | Onboarding | Grade and area can be chosen without location permission. Guests' choices are stored on the device and copied to the profile when they sign in. |
| FR-11 | Books | Book details show title, image, subject, grade, price, availability and seller. Unavailable books are clearly marked. |
| FR-12 | Screen states | Every data screen has loading, empty, error (with Retry) and offline states. Forms validate inline. Successful actions show brief confirmation. |
| FR-13 | Demo data | Demo builds visibly label all demo teachers/centers/books as "Demo". Demo contact actions are disabled. Production builds cannot run with demo data. |
| FR-14 | Admin security | No public user can create, edit, publish or delete listings, or grant roles. All such attempts are rejected by the server, not just hidden in the UI. |
| FR-15 | Registration | One active registration per student, center and academic year; a student with a pending or confirmed registration never fills the form again. A pending application can be viewed and edited (each save is a new version); staff may return it for correction; a decision names the version decided. Rejection is final for an application and resubmission creates a new linked, prefilled one within a **configurable submission limit**, with a **staff-assisted retry** at the limit, so no legitimate student is permanently blocked. Statuses: pending, confirmed, rejected, canceled. The fee is a separate status and never changes the registration status. |
| FR-16 | Booking periods | A seat belongs to one **month** (calendar month) or **course** period with an explicit session list (single lecture only where a center enables it, default off). The price names its unit; the review shows the session count and list, the **hold end** and the **exact cancellation deadline** (24 hours before the period's first session; no in-app cancellation once the period has started). No automatic renewal; the next month opens 14 days ahead; no renewal priority. |
| FR-17 | No overbooking | Enforced on the server per period (lock, re-check on confirmation, constraints, idempotency keys). An **expired hold is excluded from availability and every booking and confirmation check at read time**, shown as Expired, and cannot be confirmed, before any cleanup runs. |
| FR-18 | Schedule | Confirmed sessions only, from the booked period's session list, in Africa/Cairo 12-hour time; pending requests in a separate section; rejected, canceled and expired in Past and canceled. |
| FR-19 | Notifications | Reminders only for confirmed, non-demo bookings (default 1 hour before; 30 minutes, 3 hours or off); booking-change notifications with an in-app activity list; permission requested in context. The UI promises only what is implemented. |
| FR-20 | Staff scope | A staff user acts only on their center (or named groups); reasons are required for rejection and cancellation; every decision is audited; any operator fallback is authenticated, center-scoped and audited. |
| FR-21 | Demo simulation | The registration, booking and Schedule journey can be demonstrated through a clearly labelled **local simulation** with a simulated student: it sends no request, collects no money, calls no notification service, and is unreachable in release builds. |
| FR-22 | Privacy | Registration collects minimum fields (no national ID), shows them for review, records consent, supports account deletion, and shares data only with the selected center. A real launch needs a privacy-policy review. |

## 8. Screen inventory

Each **major** screen needs an approved specification before coding (Gate 1) and approved screenshots before merging (Gate 2). See §12.

| ID | Screen | Major | Milestone |
|---|---|---|---|
| S04 | Home | ✔ | M1 |
| S05 | Explore (Teachers / Centers) | ✔ | M1 |
| S07 | Teacher profile | ✔ | M1 |
| S08 | Center profile | ✔ | M1 |
| S06 | Filter sheet | ✔ | Discovery completion |
| S09 | Branch details | ✔ | Discovery completion |
| S03 | Onboarding (grade, area) | ✔ | Discovery completion |
| S11 / S12 | Books catalog / Book details | ✔ | Books discovery |
| S01 / S02 | Sign in / Create account | ✔ | Accounts |
| S02b / S02c | Verify email / Forgot & reset password | | Accounts |
| S10 | *(Withdrawn 24 Nov 2026: Saved)* | | |
| S16 | Profile & settings, edit profile, delete account, privacy, support | ✔ | Accounts |
| R1 / R2 | Center profile v2 / Teacher profile v2 (supersede S08 and S07 in part) | ✔ | Phase B |
| R3 / R4 | Annual registration / Booking | ✔ | Phase B |
| R5 | Schedule, reminders and notifications | ✔ | Phase B |
| R6 | Center-staff workflow | ✔ | Phase B |
| S00 | Splash / start-up | | Project init |
| S13–S15 | Cart, Checkout, Order confirmation, My orders | ✔ | **Conditional** |

**Navigation:** bottom tabs **Home · Explore · Schedule · Profile** (the reference images' Saved tab is replaced, 24 Nov 2026). Teacher, center, branch, registration, booking, books and account screens open on top of the tabs. Books are reached from Home (no fifth tab).

## 9. Data, trust and operations

- **No fabricated production data.** Never publish invented teachers, centers, phone numbers, prices, schedules, photos, ratings or links as real.
- **Demo content** uses fictional names and **authorized synthetic photographs** (D6), is always labelled "Demo", and never enters production.
- **Verification:** each listing records who verified it, when, and from what source (in person, phone, official page, teacher consent). Listings without a verified contact method or with unverified critical schedule information are not published.
- **Freshness:** schedule slots have effective dates and expire automatically. Staff review stale listings regularly.
- **Consent and rights:** teacher photos and details are published only with permission.
- **Internal data management (pilot):** the owner manages data directly in the Supabase dashboard with database safeguards: constraints, readable admin views, publish/verify functions, an audit log, CSV templates and a data-entry checklist. Dashboard access is limited to the owner (plus at most one trusted helper), with multi-factor authentication. A custom admin interface will be reconsidered when there is a second non-technical staff member, more than ~50 listing edits per week, self-service for teachers/centers, or live order processing (decision D4).
- **Center staff (Phase B, minimum):** an in-app, role-gated **Staff** area (R6): registrations (approve, reject, return for correction, apply corrections, allow another submission, mark fees), bookings (confirm, reject, cancel) and groups and periods (seat quota, sessions). Staff act only on their center; every decision is audited with a reason. A seat quota must carry a confirmation record. An operator fallback is allowed only as authenticated, center-scoped, audited functions and only temporarily. Trigger for a web console: more than ~30 staff decisions a week or several daily staff users at one center.

## 10. Non-functional requirements

| Area | Requirement |
|---|---|
| Design | Follows the reference images: white backgrounds, deep navy #142B4A headings, primary blue #2563EB, pale blue #EFF6FF, neutral #F8FAFC, secondary text #64748B, borders #E2E8F0; Inter typeface; 8-point spacing grid; teacher portraits and center photography as shown. |
| Accessibility | Text contrast ≥ 4.5:1; touch targets ≥ 48 dp; screen-reader labels on all controls and images; usable at 200% text size; small phones (320 dp wide) without overflow. |
| Performance | Lists scroll smoothly on a mid-range Android phone; images load progressively with placeholders. |
| Offline | Clear offline state with Retry; no crashes or blank screens without a connection. |
| Security | Row Level Security on every database table; public reads limited to published records; users access only their own profile, favorites (and orders); admin roles provisioned only by a trusted manual step; no secret keys in the app or repository. |
| Privacy | Collect the minimum data needed (students may be under 18); privacy policy and support contact in the app; in-app account deletion plus a web deletion path (Google Play requirement). |
| Quality | `flutter analyze` with zero issues; unit, widget and integration tests for the journeys above; **basic crash monitoring active in pre-release test builds.** |
| Dependencies | Every third-party package is checked (purpose, maintenance, license, platform support, version compatibility, native permissions) and approved before use. |

## 11. Technical summary

Flutter (Dart), Android + iOS, one package. Feature-first MVVM (decision A1): Views render and handle interactions; Riverpod ViewModels hold screen state and presentation logic; repository interfaces own all data access, with demo and Supabase implementations so the data source can be switched without UI changes; an independent design system holds the reusable UI. go_router navigation. Local demo repositories first; Supabase (PostgreSQL, Auth, Storage) after the discovery flow is validated. Database changes are versioned SQL migrations. Full details: `docs/decisions/ADR-001-app-architecture.md` and `CLAUDE.md`.

**Core data relationships:** a center has many branches; a teacher teaches at many branches and a branch hosts many teachers, linked through **offerings** (teacher + branch + subject + grade + mode + price). Schedule slots belong to an offering. Favorites belong to one user. Products belong to a seller and a category.

## 12. UI approval process

1. **Gate 0, design system** (once): tokens, typography, spacing, component anatomy, demo labelling → owner approval.
2. **Gate 1, screen specification** (per major screen): purpose, reference mapping, annotated wireframe, components, copy, data, all states, interactions, accessibility, acceptance criteria → owner approval **before coding**.
3. **Gate 2, visual review** (per major screen): emulator screenshots (normal, small phone, large text) beside the reference, plus a list of deliberate deviations → owner approval **before merging**.

A developer component gallery may exist but never replaces Gates 1 and 2.

## 13. Roadmap

| Phase | Name | Outcome |
|---|---|---|
| 0 | Inspection | ✅ Done |
| 1 | Baseline & PRD | Local Git baseline; this PRD; CLAUDE.md |
| 2 | Design system + Milestone 1 specs | Gate 0 + Gate 1 for Home, Explore, Teacher profile, Center profile |
| 3 | Project initialization | Standard Flutter project (Android, iOS), theme, navigation shell, CI |
| 4 | **Milestone 1** | **Home → Explore → Teacher Profile → Center Profile** on labelled demo data |
| 5 | Discovery completion | Filters, sort, branch details, contact, directions, onboarding |
| B | **Registration, booking and Schedule** *(approved 23 and 24 Nov 2026)* | B1 to B6 on a labelled demo simulation first (domain, rules, interfaces, Demo implementations, profiles, flows, Schedule, demo staff screens); owner demo review; B7 backend after Phases 7 and 8; B8 staff, B9 notifications, B10 pilot readiness. **Real bookings only after D1 and written center agreements.** Books (6) and Ordering (10) follow Phase B. |
| 6 | Books discovery | Catalog and book details |
| 7 | Backend foundation | Supabase schema, RLS, real-data repositories |
| 8 | Accounts | Auth, profile, account deletion (favorites are withdrawn) |
| 9 | Internal data workflow | Safeguarded data management; first verified real listings |
| 10 | Ordering *(conditional on D1)* | Cart, checkout, orders |
| 11 | Hardening & pre-release testing | Integration tests, accessibility, device QA, **basic crash monitoring in test builds**, closed testing (Google Play: 12 testers × 14 days) |
| 12 | Identity & release | Final app identity, signing, store listings, Android + iOS (cloud macOS) release |
| 13 | Post-launch operations | Crash/health review routine, consent-aware analytics, listing-freshness routine, backups |

## 14. Success metrics (pilot)

- **Discovery funnel:** searches → profile views → contact/directions taps (main KPI).
- **Coverage:** searches with zero results, by subject, grade and area.
- **Listing quality:** share of listings verified in the last 30 days; corrections reported.
- **Retention:** returning users per week; registrations and bookings per active student.
- **Registration and booking (after launch of Phase B):** median time from request to center decision; share of requests decided before the hold ends; seats overbooked (target 0).
- **Reliability:** crash-free sessions, error rate.

## 15. Decisions

### Approved
| Date | Decision |
|---|---|
| 13 Nov 2026 | Fresh Flutter start; old milestone-1 code preserved on GitHub `main`; new work on `v1-rebuild`. |
| 13 Nov 2026 | Book discovery in MVP; cart/checkout/orders conditional on fulfillment decision. |
| 13 Nov 2026 | No web platform without approval; pilot admin via restricted internal workflow (recommended, pending D4). |
| 13 Nov 2026 | First milestone: Home → Explore → Teacher Profile → Center Profile on local demo data; backend after validation. |
| 13 Nov 2026 | Standard Flutter configuration; no old workarounds unless testing proves them necessary. |
| 13 Nov 2026 | Application ID provisional until the owner approves the final identity. |
| 13 Nov 2026 | Basic crash monitoring moved into pre-release testing (Phase 11). |
| 13 Nov 2026 | Architecture A1: feature-first MVVM with Riverpod, shared repository interfaces (demo/Supabase), independent design system (ADR-001). |

| 23 and 24 Nov 2026 | **Phase B approved:** annual center registration, group booking with verified seats, Schedule replacing Saved, reminders and notifications, minimal staff workflow, redesigned profiles. Demo first, then real services; Books and Ordering follow. **Student accounts first** (parent-managed accounts deferred). **Saved, the bookmark and favorites removed.** RB-1 manual confirmation by center staff; RB-2 in-app staff screens (operator fallback authenticated, scoped, audited); RB-3 hold 48 h configurable, expired holds released at read time; RB-4 cancellation deadline shown before booking; RB-5 confirm now with the fee due at the center, confirmation and payment separate, no "confirm after fee received" (RB-5b); RB-6 no waitlist; RB-7 monthly and course periods, single lecture off by default; RB-8 center-defined year and window; RB-9 minimal registration fields, no national ID; RB-11 freshness 14 days; RB-12 reminders 1 h (30 min, 3 h, off) and activity list, demonstrated locally first; RB-14 Schedule sections; RB-16 written agreement before real bookings; RB-17 center Contact and app support, no invented email; RB-18 representative for online groups without a center; RB-20 Thanawia seat quotas; RB-21 versioned, correctable applications with a configurable limit and staff-assisted retry; RB-22 calendar months, no renewal priority, next month opens 14 days ahead; RB-23 demo controls in debug and demo builds only. Specified in `docs/decisions/phase-b-plan.md` and `docs/design/screens/R1`–`R6`. |

### Open (owner decision needed)
| ID | Decision | Recommendation | Needed by |
|---|---|---|---|
| D1 | **Fulfillment.** D1-B: books (pickup / cash on delivery / both, area, fee, cancellations). **D1-A: registration and booking at a center** (pilot centers and contacts, confirmation time, seats allocated to Thanawia, groups and prices, fee collection and refunds, session cancellations, cancellation rule, data responsibility and privacy review, support route, online-group representatives, signatory, pilot size and date): the exact questions are in `docs/decisions/phase-b-plan.md` §14. **All answers are open; real bookings stay disabled until D1-A is answered and a center signs.** | Keep open; demo first | D1-A: before any real booking; D1-B: Phase 10 |
| D2 | Final app identity (ID, name, icon) | Provisional `com.example.thanawia` | Phase 12 |
| D3 | Book page action without cart | "Contact seller" | Phase 6 |
| D4 | Pilot admin approach | Restricted Supabase workflow | Phase 9 |
| D5 | Demo labelling style | "Demo" chip on cards and profile headers + "Demo content" caption | Phase 2 |
| D6 | Source of synthetic demo photos | Owner-provided, rights confirmed, ≥ 800 px | Phase 2 |
| D7 | Cloud macOS service and Apple Developer account timing | Early unsigned iOS check after Milestone 1 | After Phase 4 |
| D8 | Grade/track list and pilot area list | Owner supplies | Phase 5 |
| D9 | Make the GitHub repository private | Yes, before any push | Before first push |
| D10 | Guest browsing; Books via Home; proposed semantic colors | Yes | Phase 2 |

Also needed before launch: business identity, support contact (**no support email is invented**; the app shows an app-support entry only when a verified contact exists, RB-17), privacy policy, under-18 data policy, who verifies listings and how often, and rights to teacher photos.

## 16. Source documents

These are stored in `docs/documents/`. They were first committed unchanged in `docs/` in commit `1091017` and moved to `docs/documents/` by the owner on 14 Nov 2026 (commit `1cda60c`); the move did not change their contents. SHA-256 hashes were recorded on 13 Nov 2026 and re-verified after the move.

| File | Role | SHA-256 |
|---|---|---|
| `Thanawia_Full_Development_Plan.pdf` | Main project specification | `D6DBB4A669EAD1B100F12219460DF56ADFCDC25015BBF5AF7C6DB153B1CF7891` |
| `Thanawia_mobile_app_.pdf` | Original product vision (background and future ideas) | `D4C367EBA22749E7D8582F18F7219BB8F112FC1289AB20ECA7DDB140ED22CEFF` |
| `Thanawia teacher discovery mobile screens (1).png` | Visual reference: sign-in, home, explore, teacher profile | `400FBBE5D23C56E24A8D181DBDAE32A845C1B5377D258641FB6F5EFA7E3CB77B` |
| `Horizon Learning Center Profile.png` | Visual reference: center profile, branches, schedule | `691ADB7DDE5BB529DDDE226CF1C6972888928C309AD26E6B4C97E76B0D548C3A` |

**Source priority:** (1) the owner's explicit instructions and approved decisions, (2) this PRD and the full development plan, (3) the reference images for visual design, (4) the product vision for background and future ideas.
