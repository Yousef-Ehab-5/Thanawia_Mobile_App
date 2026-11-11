# Thanawia architecture (version 1)

## Layers

```
presentation  (widgets, screens)        lib/features/<feature>/presentation
application   (Riverpod providers)      lib/features/<feature>/application
data          (repository interfaces +  lib/features/<feature>/data
               implementations)
core          (models, demo data,       lib/core
               analytics, shared widgets)
app           (router, theme, shell)    lib/app
```

Rules:

1. **UI never touches data directly.** Screens and widgets read Riverpod
   providers only. They never import `demo_data` or a concrete repository.
2. **Repositories are interfaces.** Each feature declares an abstract
   repository in `data/` and ships a `Demo*` implementation backed by the
   deterministic lists in `lib/core/demo_data`. The provider in
   `application/*_providers.dart` is the only place that picks the
   implementation; swapping to Supabase later is a one-line change there.
3. **Models are immutable.** Plain Dart classes with `const` constructors,
   value equality where it matters, and `copyWith` where editing is expected.
4. **Money is integer piastres.** See `lib/core/models/money.dart`.
5. **Schedules expire.** `ScheduleEntry.isCurrentOn(date)` is the single rule;
   repositories apply it using the date from `clockProvider`, which tests
   override.
6. **No invented trust signals.** No ratings, review counts, student counts or
   seat availability exist in the models. A "Verified listing" badge renders
   only when an admin has set `verificationStatus` to `verified`; demo data is
   always `unverified`. Every listing shows a "Listing last updated" date.
7. **All strings go through l10n** (`lib/l10n/app_en.arb`), even though
   version 1 is English only. Arabic is an additive change later.

## Data model

Follows the product vision: a teacher teaches at many center **branches**, and
each branch hosts many teachers. The join entity is `TeacherBranchAssignment`
(teacher, branch, subject, grade, group, prices). Weekly `ScheduleEntry` rows
hang off an assignment and carry start/end dates and a status.

## KPI events

`KpiLogger` receives the vision's funnel events (search, teacher profile view,
branch view; contact tap arrives with contact actions). Version 1 logs to the
debug console; a real analytics sink replaces the provider later.

## Navigation

`go_router` with a `StatefulShellRoute` for the three tabs (Home, Search,
Favorites). Teacher profile and branch detail are root-level routes so they
open full-screen above the tab bar.
