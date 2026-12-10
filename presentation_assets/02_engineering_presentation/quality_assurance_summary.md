# Quality assurance summary

All results below were produced on 9 to 10 Dec 2026 in a **scratch copy of the working tree** (excluding app_identity/, docs/, env/, .git, build outputs). Nothing was run against the hosted database.

## Commands run
- `flutter analyze lib test` (root package): 10 issues, all `info` (avoid_dynamic_calls) in `test/features/booking/booking_package_review_test.dart`, an uncommitted file. The unrestricted `flutter analyze` reported 7131 errors because the three dashboard apps were analyzed without their own dependencies resolved; that is an artifact of the copy.
- `flutter test` (root package): **2123 passed, 63 skipped, 2 failed**. The 63 skipped are `test/supabase_integration` tests that need a local PostgREST. The 2 failures are `test/brand/brand_assets_test.dart` and `test/tool/catalog_csv_test.dart`, which read `app_identity/` and `docs/data-collection/` that the copy excluded. They were not re-run in the repository, so their status there is unknown.

## Test inventory (not all run)
- Root package: 130 test files (data 42, features 28, design_system 18, display 14, supabase_integration 6, core 5, journeys 4, policy 4, tool 3, brand 2, routing 2, others 4).
- Apps and packages: 28 test files.
- SQL tests: 36 files in `supabase/tests` (RLS, booking rules, grants, security, attendance, QR). Not run.
- Python concurrency and race tests in `supabase/local-postgres`. Not run.
- Hosted real-session checks in `tool/hosted_*`. Deliberately not run (they touch the hosted project).

## Known limitations
Manual acceptance items listed in the project notes (physical camera scan, dashboards, admin analytics) are pending. The demo build was exercised by hand on an Android emulator (Pixel_10 image) for the screenshots only.
