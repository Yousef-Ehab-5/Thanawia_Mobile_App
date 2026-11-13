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

## Alternatives rejected

- **Repositories inside each feature:** forces feature-to-feature imports or duplicated data code.
- **A use-case/domain layer for every action:** adds a layer that only forwards calls. It will be added per feature only if logic spans several repositories.
- **Multi-package workspace:** no second app or team consumes the code yet.
- **Other DI tools (`get_it`, `provider`):** a second mechanism next to Riverpod.
