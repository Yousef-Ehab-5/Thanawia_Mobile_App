# Brand V1.0: verification report (8 Dec 2026)

Only checks that were actually run are listed.

## Format, analysis and tests

Flutter 3.44.6 / Dart 3.12.2.

- `dart format --set-exit-if-changed` over `lib`, `test`, `packages`, `apps`, `tool`: 509 files, 0 changed.
- `flutter analyze`: no issues in the root app, `thanawia_brand`, `thanawia_dashboard_kit` and the three dashboards.

| Suite | Passed | Skipped |
|---|---|---|
| Student app (root, includes `test/brand`) | 2109 | 63 |
| `thanawia_dashboard_kit` | 16 | 0 |
| Center Dashboard | 58 | 0 |
| Teacher Dashboard | 29 | 0 |
| Admin Dashboard | 57 | 2 |

`thanawia_brand` has no test folder of its own; its tests are in `test/brand`. Skipped tests need conditions this run did not provide (such as a local database). No database or SQL test was run, since nothing under `supabase/` changed.

**Brand tests:**

- The 44 SVG files equal the manual's sources byte for byte, and generated files match the manifest.
- Logo assets load with the supplied aspect ratios; small drawing at small sizes; labels; no mirroring.
- No old palette value, Inter reference or old book icon as a brand mark remains.
- Web shells carry the brand title, colors and favicon.
- Tokens equal the manual's; contrast is recalculated for both themes.
- Dashboard sidebar: expanded, collapsed, keyboard selection with focus ring; sign-in in light and dark.

Earlier assertions that stated the old colors and font were updated to the V1.0 values. No golden images exist to regenerate.

## Builds

`tool/build/build_release.ps1 -Environment development`, then a debug build.

| Artifact | Result |
|---|---|
| Android release APK | 61.4 MB, `com.thanawia.app.dev`, "Thanawia Dev"; installed and started on the emulator |
| Android app bundle | 59.0 MB |
| Android debug APK | built, `com.thanawia.app.dev` |
| Center, Teacher and Admin web release builds | built |
| Demo-content scan (release APK and three web builds) | clean |
| iOS | **not built** (no Mac); assets prepared only |

The Android artifacts are **signed with the debug key** (there is no `android/key.properties`), so they are for testing only and no store would accept them. Windows Smart App Control did not block any build in this task; no Windows setting was changed. The builds print a warning that `CupertinoIcons` is not bundled; the project does not depend on that package and this task did not change that.

## Visual checks

- **Student app:** Android emulator (Pixel 7a image), signed in with a disposable test account against the development project. Light theme, plus a temporary dark build that was reverted afterwards.
- **Center and Teacher dashboards:** headless Edge with disposable test accounts, light and temporary dark builds.
- **Admin Dashboard:** headless Edge, temporary preview builds with **fictional fixture data**. The temporary files were removed.

Most student screenshots were taken from a release build made with plain `flutter build` (same code, development configuration, application ID without `.dev`, launcher name "Thanawia").

## Screenshot index

Kept **outside the repository** in `D:\Thanawia_tools\screenshots\brand-v1\`, in `before\` and `after\`. Student images show the real catalog records of the development project, so they should not be shared without checking.

| Screen | Before | After |
|---|---|---|
| Launcher icon | `student-launcher` | `student-launcher` |
| Splash | none | `student-splash` |
| Sign-in, create account | `student-signin`, `student-create-account` | same names |
| Home, location picker | `student-home`, `student-location` | same names |
| Subject grid, study preferences | none | `student-subjects`, `student-study-preferences` |
| Explore, Schedule, Profile | `student-explore`, `student-schedule`, `student-profile` | same names |
| Teacher and center profile | `student-teacher-profile`, `student-center-profile` | same names |
| Student dark theme | none | `student-dark-*` (home, location, teacher, explore, profile, preferences, schedule) |
| Center Dashboard | `center-signin`, `center-overview` | `center-signin`, `center-{overview,classes,check-in,reports,center-profile,collapsed}` and `-dark` |
| Teacher Dashboard | `teacher-signin`, `teacher-overview` | `teacher-signin`, `teacher-{overview,classes,attendance,analytics,profile}` and `-dark` |
| Admin Dashboard | `admin-signin`, `admin-{overview,teachers,catalog,geography}-fixtures` | `admin-signin`, `admin-{overview,teachers,catalog,geography,analytics,dialog}-fixtures` and `-dark-fixtures` |

## Not verified, and remaining limitations

- **No physical phone, iOS device or iOS build.**
- **Your administrator session was not used.** Admin screens are fixture renders.
- Browser-tab favicon not photographed (headless browser); the files and references are tested.
- Splash on Android versions before 12 not seen on a device.
- 200% text is covered by widget tests for the student screens only; it was **not** tested separately for the dashboards or on the emulator.
- Screen readers and the camera scanner were not tried by hand.
- Dark theme is not offered to users.
- Input borders on the Paper canvas are 2.98:1 ([design tokens](design-tokens.md#contrast-recalculated)).

## Separate from this task

Migration 42 (`20261208000042_subject_icons.sql`) is still **not applied** to the hosted project. Q1d and Q2 to Q5 remain pending.

## Suggested manual review

1. Install the debug or release APK on your phone. Check the icon (also with themed icons on), splash, sign-in, Home and one teacher and center profile.
2. Run each dashboard and check sign-in, the sidebar at a wide and a narrow window, and one form and dialog. In the Admin Dashboard check Geography and Catalog with your own session.
3. Look at the browser tab icon.
4. Decide whether the 2.98:1 input border is acceptable, and whether dark theme should be offered later.
