# ADR-001: Application architecture

| | |
|---|---|
| Status | **Accepted** (decision A1, approved by the owner 13 Nov 2026) |
| Scope | The Flutter app (Android + iOS). Backend schema details are in the engineering plan. |
| Basis | Flutter's *Guide to app architecture*; the Flutter architecture skill used in this project; PRD §11. |

## Context

Thanawia is built by a solo founder with AI assistance. The app must:
- start on local demo data and switch to Supabase later without rewriting screens;
- stay testable without a network;
- keep UI consistent through a shared design system;
- avoid ceremony that slows a one-person team.

Several screens show the same data. Home, Explore, Saved and both profiles all show teachers and centers, so data access cannot live inside one feature.

## Decision

1. **One Flutter package, feature-first, MVVM.** No multi-package workspace.
2. **Riverpod 3 is the only mechanism for state and dependency injection.** Hand-written Notifiers, no code generation, no second DI container, no globals or singletons.
3. **Layers and folders**
   | Folder | Responsibility | May import |
   |---|---|---|
   | `lib/core/` | Pure Dart: `Result`/`Failure`, money, schedule time, clock, formatters | nothing internal |
   | `lib/data/` | Repository interfaces + `Demo…`/`Supabase…` implementations, immutable models, demo data set | `core` |
   | `lib/design_system/` | Tokens, theme, reusable widgets | Flutter, `core` |
   | `lib/features/<x>/presentation/` | View (`<x>_screen.dart`) + ViewModel (`<x>_notifier.dart`) + feature-only widgets | `core`, `data`, `design_system`, `l10n` |
   | `lib/routing/`, `main.dart`, `bootstrap.dart`, `app.dart` | App shell, navigation, composition root | everything |
4. **Views** render UI and handle user interactions only. They never access Supabase, the database or services.
5. **ViewModels** own screen state and presentation logic: immutable state, intent methods, display-ready values. They talk only to repositories.
6. **Repositories** own data access and management, behind **interfaces** so demo and Supabase implementations are interchangeable. They map data to immutable models at the boundary, return `Result<T>`, persist before publishing, and never let raw JSON/rows escape.
7. **The design system is independent** of features, business logic and data. Its widgets take display-ready values and callbacks.
8. **Composition root:** `bootstrap.dart` builds infrastructure and injects it through placeholder providers. Release builds refuse demo data.
9. **Derive, don't store:** computed values (lowest price, branch counts, filter counts, last-verified date) are derived from source data.

## Why repository interfaces here

Interfaces are added only where they make something testable or swappable:
- the Supabase implementations need the network, so they cannot run in unit tests;
- the owner explicitly requires switching between demo data and Supabase without UI changes.

The demo implementations serve as both the development data source and the test fakes. Pure code (formatters, money, schedule logic) stays concrete.

## Consequences

- **Positive:** any file has one obvious home; screens are testable with demo repositories; the backend can be connected in Phase 7 by adding implementations, not editing screens; design-system widgets are reusable and testable in isolation.
- **Costs:** ViewModels must prepare display strings (slightly more code than formatting in widgets); two implementations per repository must be kept in step (covered by shared repository tests).
- **Rules enforced by review and tests:** import direction, no feature-to-feature imports, no `DateTime.now()` in logic. An automated layer check in CI is proposed for Phase 3.

## Effects on other plans

- **Database (Phase 7):** `last_verified_at` is **not stored** on listings; it is derived from `verification_records` (view/query). "From" prices and branch counts are computed from offerings and branches.
- **Favorites:** saved to the server first, then the list updates; the bookmark shows a short pending state.
- **Dependencies:** an injected clock is needed (candidate: the Dart team's `clock` package). It goes through dependency verification and owner approval in Phase 3.

## Amendment A1.1 (Phase 4, Step 4.1; owner to confirm)

Found while building the shared screen foundation. Nothing in the original decision changes; two homes are added for code that had none:

| Folder | Responsibility | May import |
|---|---|---|
| `lib/display/` | **Display-ready values:** the formatters (prices, times, dates, grades, areas, modes) over the English strings, the card values (`TeacherCardData`, `CenterCardData`) and their build rules (S05 §4.6), and the rules for which location or branch a profile opens on (S07 §4.5, S08 §4.4). Pure functions plus two Riverpod providers (`appLocalizationsProvider`, `displayFormattersProvider`). | `core`, `data`, `l10n` |
| `lib/core/route_paths.dart` | Paths of pages above the tabs (`/teachers/…`, `/centers/…`) as plain strings, so features navigate by route ID without importing `routing/` (which sits above them). | nothing internal |

Why `display/`: Home and Explore (and both profiles) must show the same teacher the same way, but a feature may not import another feature. The rules therefore live below the features, and each ViewModel calls them. The formatters need the localized strings, so they cannot be in `core/` (pure Dart); `lib/l10n/` holds only the ARB file and generated code.

Also added in the same step: `ProfileRepository` (the student's area and grade; in-memory demo implementation, device storage in Phase 5) with the shared `studentPreferencesProvider`; and `SectionState` / `OfflineStatus` in `core/`.

## Amendment A1.3 (Phase B, approved by the owner 23 and 24 Nov 2026)

Registration, booking, Schedule and notifications (plan: `phase-b-plan.md`) follow Architecture A1 unchanged. What is added:

| Area | Decision |
|---|---|
| Repositories | **Interfaces** `RegistrationRepository`, `BookingRepository`, `ScheduleRepository` in `lib/data/registration/` and `lib/data/booking/`, each with a `Demo…` implementation (Phase B step B1) and a `Supabase…` implementation (step B7). `FavoritesRepository` is **withdrawn** (favorites are removed from the product). Domain refusals (not enabled, window closed, duplicate, no seats, not confirmed, joining closed, overlap) are **normal outcomes inside `Ok`** (sealed `…Outcome` types), not `Failure`s; `Failure` stays for infrastructure problems. |
| Pure rules | Status transitions, hold expiry **at read time**, seat availability for the **Thanawia seat-quota model**, verification freshness, join and cancellation deadlines, session-list generation, overlap checks and submission limits are **pure functions** in `lib/data/registration/` and `lib/data/booking/` (no Flutter, no I/O), mirrored by the server, which is authoritative. They take the injected `Clock`; Cairo civil time comes from `core/cairo_time.dart`. |
| Demo isolation | Demo implementations share one in-memory **`DemoBookingWorld`** with an advanceable `DemoClock` and a labelled controls surface (simulated staff decisions). They import **no network, Supabase, launcher or notification code** (a policy test enforces it), call `ensureDemoDataAllowed`, and are unreachable in release builds (DS-9). The demo student is a labelled simulated student, never an account. |
| Contract tests | One shared test suite, `registrationBookingContract`, runs against every implementation; the Supabase implementations must pass it unchanged. |
| Notifications | A `NotificationService` interface (reminder planning, activity items, push registration) arrives with step B6 and its adapters in B9, each with a fake; the demo never calls the operating system. |
| Staff | A `staff` feature behind a role provider that is only a UI hint; the server enforces roles (RLS and RPCs). |

## Alternatives rejected

- **Repositories inside each feature:** forces feature-to-feature imports or duplicated data code.
- **A use-case/domain layer for every action:** adds a layer that only forwards calls. It will be added per feature only if logic spans several repositories.
- **Multi-package workspace:** no second app or team consumes the code yet.
- **Other DI tools (`get_it`, `provider`):** a second mechanism next to Riverpod.
