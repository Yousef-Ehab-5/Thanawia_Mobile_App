# Architecture decisions

Each decision is tagged:

- **Documented**: recorded in the repository at the time (ADR or plan).
- **Retrospective**: a technical justification written now; it was not recorded as a comparison during development. Do not present these as if every alternative had been evaluated.

Paths are relative to the repository root. Facts checked against the working tree on 9 Dec 2026.

---

## 1. Flutter versus native mobile development

**Status:** Retrospective justification of a product decision (the project was a Flutter app from the start; no framework comparison is recorded).

- **Problem:** Students use Android and iOS; one developer must ship both, plus management dashboards.
- **Selected approach:** Flutter and Dart: one codebase for the student app, and Flutter Web for the Center, Teacher and Admin dashboards.
- **Alternatives:** Native Android (Kotlin) and iOS (Swift); React Native.
- **Why suitable:** One language and one design system across four applications. The dashboards reuse the root package and `packages/thanawia_dashboard_kit` by path dependency, so there is a single booking engine and a single set of models.
- **Advantages:** Less duplication; shared brand package (`packages/thanawia_brand`); fast iteration with hot reload; strong widget testing.
- **Trade-offs:** Native-only platform features need plugins; larger app size than a minimal native app.
- **Limitations:** Only Android was run on an emulator for this presentation. iOS builds need a Mac or a cloud macOS service.
- **Evidence:** `pubspec.yaml`; `apps/*/pubspec.yaml`; `docs/decisions/ADR-002-management-apps.md`.

## 2. Supabase versus other backend approaches

**Status:** Owner decision; justification is retrospective (an own API server or Firebase were not formally compared in a recorded document).

- **Problem:** The app needs authentication, a relational database with strong integrity, server-side business rules and realtime signals, without running servers.
- **Selected approach:** Supabase (hosted PostgreSQL, Auth, PostgREST API, Realtime, Storage, Cron). The app uses `supabase_flutter 2.18.3` with a publishable key only.
- **Alternatives:** Firebase (Firestore); a custom API (for example Node or Dart server) over PostgreSQL.
- **Why suitable:** PostgreSQL gives constraints, row locks and SQL functions; Row Level Security enforces access in the database; Auth is built in.
- **Advantages:** No server code to host; the same SQL migrations reproduce the schema locally and hosted; one backend for four applications.
- **Trade-offs:** Business logic lives in SQL/PLpgSQL, which needs careful testing; vendor-specific features (Auth, Realtime) tie the project to Supabase.
- **Limitations:** Only a development project exists. No production project has been created.
- **Evidence:** `supabase/migrations/` (55 files); hosted migration history lists 1 to 54 (read-only check, 9 Dec 2026); `lib/bootstrap.dart:156`.

## 3. PostgreSQL versus non-relational databases

**Status:** Retrospective, but strongly implied by the data model in `docs/decisions/education-catalog.md`.

- **Problem:** Seats, registrations, bookings, classes and centers are tightly related and must stay consistent under concurrent requests.
- **Selected approach:** Relational schema with primary and foreign keys, unique (partial) indexes and CHECK constraints.
- **Alternatives:** Document databases (Firestore, MongoDB).
- **Why suitable:** Unique partial indexes (`registrations_one_active`, `bookings_one_active`) and row locks give guarantees that are awkward to build with eventually consistent stores.
- **Advantages:** Integrity in the data layer; clear joins; SQL tests.
- **Trade-offs:** Schema changes need migrations; some reads need joins and tuning.
- **Limitations:** The project measured 30,000-booking workloads and recorded slow administrator pages that would need a set-based availability function at larger scale.
- **Evidence:** `supabase/migrations/20261126000006_registration_booking.sql:126-175`; `docs/decisions/phase-7-platform-hardening.md`.

## 4. Repository abstraction

**Status:** Documented (ADR-001, accepted 13 Nov 2026).

- **Problem:** Screens must not know where data comes from; the app must run and be tested without a network, and switch between demo and Supabase.
- **Selected approach:** Repository interfaces (`BookingRepository`, `AuthRepository`, `ScheduleRepository`, and others) with `Demo…` and `Supabase…` implementations. Repositories return `Result<T>` and immutable models.
- **Alternatives:** Calling Supabase directly from widgets or ViewModels.
- **Why suitable:** The network cannot run in a unit test; the owner required switching without changing screens.
- **Advantages:** Testable ViewModels; shared contract tests for both implementations; demo mode.
- **Trade-offs:** Two implementations to keep in step.
- **Limitations:** The demo world and the server can diverge (for example, the demo does not share lecture seats between packages).
- **Evidence:** `lib/data/booking/booking_repository.dart:18`; `lib/data/supabase/supabase_booking_repositories.dart:280`; `docs/decisions/ADR-001-app-architecture.md`.

## 5. Client-side versus server-side validation

**Status:** Documented as hard rules (`CLAUDE.md` rules 7 and 10), implemented in migrations.

- **Problem:** Any client can be bypassed; seats and permissions must be correct under concurrency.
- **Selected approach:** The client validates for usability; the server enforces everything that matters in PostgreSQL functions, constraints and RLS.
- **Alternatives:** Validating only in the app.
- **Why suitable:** A user can call the REST API directly.
- **Advantages:** One source of truth; the dashboards and the app share it.
- **Trade-offs:** Some rules exist twice (for example conflict warnings in the app) and must not drift.
- **Limitations:** Client-side conflict checks are advisory only.
- **Evidence:** `lib/data/booking/booking_rules.dart`; `supabase/migrations/20261126000007_registration_workflow.sql:573-680`.

## 6. Authentication versus authorization

**Status:** Documented (account and security review documents).

- **Problem:** Knowing who a user is does not say what they may do; roles must never come from sign-up data.
- **Selected approach:** Supabase Auth authenticates. Roles live in `role_grants` and are checked in functions and policies (for example `is_center_member`). Administrators need two-step verification and get no bypass of center or teacher checks.
- **Alternatives:** Roles in JWT metadata or client code.
- **Why suitable:** Server-enforced, revocable, auditable.
- **Advantages:** Same rules for the student app and dashboards; suspension takes effect on the server.
- **Trade-offs:** Role changes need database operations or invitations.
- **Limitations:** Production email delivery for invitations is not set up.
- **Evidence:** `supabase/migrations/20261125000005_education_catalog.sql:360-372`; `docs/decisions/accounts-security-review.md`.

## 7. Row Level Security policies

**Status:** Documented hard rule 7.

- **Problem:** Students must read only their own data; the public key must be safe to ship.
- **Selected approach:** RLS enabled on every public table (59 on the hosted project, checked read-only); table privileges revoked first, then SELECT granted; no insert/update grant on status tables; functions revoked from `public` and `anon` and granted to `authenticated`.
- **Alternatives:** Filtering in the app; a trusted API layer.
- **Why suitable:** Protection is at the data, independent of any client.
- **Advantages:** Defense in depth; tested with isolation tests.
- **Trade-offs:** Policies need performance care (`(select auth.uid())`, migration 25).
- **Limitations:** Policy correctness depends on tests; no external penetration test was done.
- **Evidence:** `supabase/migrations/20261126000006_registration_booking.sql:695-740`.

## 8. Transaction-safe booking

**Status:** Documented rule 10; evidence in code and recorded tests.

- **Problem:** Two students must not take the last seat; retries must not duplicate; expired holds must not block seats.
- **Selected approach:** `request_booking` locks the `booking_periods` row (`FOR UPDATE`), re-checks, inserts a pending hold with an idempotency key; unique partial indexes are the final guard; expiry is evaluated at read time; confirmation (`decide_booking`) re-checks registration and seats under the lock.
- **Alternatives:** Check-then-insert in the client; optimistic UI.
- **Why suitable:** Serializes work per period; cheap and local.
- **Advantages:** Correct under concurrency; retry-safe.
- **Trade-offs:** Requests for one period are serialized; hot periods queue briefly.
- **Limitations:** Migration 55 (class-level lecture seats, locks class row first) is tested locally and **not** applied to hosted. The concurrency scripts were not re-run for this presentation; recorded results: 12 students racing for 3 seats gave 3 bookings and 9 refusals.
- **Evidence:** `supabase/migrations/20261126000007_registration_workflow.sql:573-680, 886-955`; `supabase/local-postgres/concurrency_test.py:29-30`; `docs/decisions/phase-7-platform-hardening.md`.

## 9. State-management approach

**Status:** Documented (ADR-001 decision 2).

- **Problem:** Screens need state and dependencies without globals or code generation.
- **Selected approach:** Riverpod 3 (`flutter_riverpod 3.5.0`) with hand-written `Notifier`/`AsyncNotifier`, one per screen; infrastructure kept alive; screen state auto-disposed; composition root in `bootstrap.dart`.
- **Alternatives:** BLoC, Provider, get_it.
- **Why suitable:** One mechanism for state and DI; trivial overrides in tests.
- **Advantages:** Compile-time safety; easy testing with `ProviderContainer`.
- **Trade-offs:** More boilerplate than `setState` for tiny screens; team must know Riverpod.
- **Limitations:** No automated import-direction check was found in CI; rules are enforced by review and tests.
- **Evidence:** `lib/features/*/presentation/*_notifier.dart`; `lib/data/infrastructure_providers.dart`; `docs/decisions/ADR-001-app-architecture.md`.

## 10. Error handling

**Status:** Documented (ADR-001 repositories return `Result<T>`).

- **Problem:** Expected failures (offline, not found) should not be exceptions crossing layers; screens must handle every case.
- **Selected approach:** `Result<T>` (`Ok`/`Err`) with a sealed `Failure` (`NotFoundFailure`, `OfflineFailure`, `UnexpectedFailure`); `StudentRecords.guard` wraps reads; server refusals are normal outcomes mapped to messages; unknown server codes are errors.
- **Alternatives:** Throwing exceptions and catching in widgets.
- **Why suitable:** The compiler forces exhaustive switches; no `try/catch` in Views.
- **Advantages:** Consistent loading, empty, error (Retry) and offline states.
- **Trade-offs:** More types; every repository method must return `Result`.
- **Limitations:** Only three failure kinds; richer diagnostics are in logs, not in the UI.
- **Evidence:** `lib/core/result.dart:4-80`; `lib/data/supabase/supabase_student_records.dart:45`; `lib/data/booking/booking_server_codes.dart`.
