# Verified project information

Every statement below was checked in the repository or the hosted development project (read-only) on 9 to 10 Dec 2026. Paths are relative to the repository root.

## Identity
Thanawia: an EdTech mobile app for Egyptian secondary-school students and parents. Tagline "Find. Compare. Book. Learn." (brand material). Project for DEPI (Digital Egypt Pioneers Initiative), track Cross-Platform Mobile App Developer (supplied by the owner; no DEPI logo in the repository).

## Problem and solution
PRD §1 to §2 (docs/documents/PRD.md): scattered information, unclear where, when and how much, many calls to compare. Solution: one catalog, filters, annual registration, booking confirmed by the center, a Schedule.

## Users
Students own accounts. No parent account type. Teachers, center staff and administrators use dashboards (apps/center_dashboard, apps/teacher_dashboard, apps/admin_dashboard).

## Core features and journey
See `implementation_status.md`. Journey (lib/features, server functions): create account, discover teachers, select center and class, annual registration (pending until staff decide), book a package (held seat, request only), staff confirm or reject, My schedule and QR ticket.

## Technical architecture
Flutter 3.44.6 / Dart 3.12.2; feature-first MVVM; Riverpod 3.5.0; go_router 18.1.4; supabase_flutter 2.18.3 (pubspec.yaml, docs/decisions/ADR-001-app-architecture.md). Backend: Supabase (Auth, PostgREST, Realtime, Storage) and PostgreSQL.

## Database
59 public tables, 110 foreign keys, 69 RLS policies, 351 functions (hosted dev project). Hosted migrations 1 to 54; migration 55 local only. Details: `02_engineering_presentation/database_schema_summary.md`.

## Booking logic
`02_engineering_presentation/booking_engine_summary.md` (hosted function definitions).

## Security
`02_engineering_presentation/security_summary.md`. Development project only; not production-ready.

## Technology stack and tooling
pubspec.yaml dependencies: flutter_riverpod, go_router, supabase_flutter, flutter_secure_storage, shared_preferences, intl, qr_flutter, url_launcher, simple_icons. Git repository with GitHub remote (214 commits).

## Roadmap
Phases 1 to 4 done for the student app and a development backend, phase 5 in progress, phase 6 (production launch) planned. No dates or percentages exist.

## Deployment
A hosted development Supabase project exists. No production project, no Google Play or App Store listing. Debug builds ran on Android emulators.

## Outcomes
No usage, revenue or satisfaction data exists. Do not present any as measured.

## Intended value and future work
Intended benefits are in `01_product_presentation/business_value.png`. Future: production environment, store release, Arabic UI, parent-managed accounts.

## Unverified or conflicting items
- Project notes (CLAUDE.md) say hosted migrations end at 51 and the real-booking switch is off; the hosted project showed migrations 1 to 54 and the switch ON on 9 Dec 2026.
- Email confirmation status of the hosted project was not read.
- `infographic/Thanawia DEPI slide light.png` is an earlier concept draft by the owner. It contains a "conceptual app preview" and wording that this package does not verify; use it for layout inspiration only.
