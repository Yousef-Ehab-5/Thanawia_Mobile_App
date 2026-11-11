# Thanawia

Education discovery and services marketplace for Egyptian secondary-school
students. Students discover teachers, explore centers and their branches,
compare factual listing information, view current schedules and prices, and
(in later milestones) contact providers and buy educational books.

Flutter, Android and iOS. English UI in version 1.

## Status

Milestone 1: app foundation, demo home screen, teacher search, teacher profile,
center branch detail with schedule, local favorites. All data is deterministic
local demo data behind repository interfaces; no backend yet.

See `docs/architecture.md` for the structure and rules, and
`docs/product_vision.pdf` for the long-term vision.

## Run

```
flutter pub get
flutter run
```

## Check

```
dart format --set-exit-if-changed lib test
flutter analyze --fatal-infos
flutter test
```

## Demo data

Everything under `lib/core/demo_data` is fictional. Teacher and center names
are invented, and phone numbers use the fake `+20 10 0000 00xx` range. No
ratings, reviews, seat counts or verification claims exist in version 1.
