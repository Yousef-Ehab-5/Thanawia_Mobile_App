# Development and production: configuration architecture

Two environments that never share a project, credentials, accounts, signing keys or storage.

| | Development | Production |
|---|---|---|
| Supabase project | `aqrbdpgqtdbzohkoyzbb` (Frankfurt), kept as it is | A **new** project (not created; needs your approval, `provisioning-plan.md`) |
| Data | Fictional `is_demo` rows, disposable accounts, your onboarding tests | Reference data only, then real records entered through the dashboards |
| Auth | E-mail confirmation off, disposable `@example.test` accounts | Confirmation on, real SMTP, test domains refused by the database |
| Configuration file | `env/development.json` (git-ignored) | `env/production.json` (git-ignored) |
| Android signing | Debug key | Upload key from `android/key.properties` (git-ignored) |
| Booking source | Demo simulation or `server` | `server` only |
| Real bookings | Not applicable (demo centers) | Closed until you approve the pilot |

## Rules enforced by the code (not by discipline)

`lib/core/app_environment.dart` is pure Dart and is used by the student app and the three dashboards at start-up, and by `tool/build/verify_env_file.dart` before a build. 19 unit tests cover it (`test/core/app_environment_test.dart`).

1. A **release build must declare** `APP_ENV` (`development` or `production`). It never guesses.
2. A **production build** must be a release build, must name its own project (`SUPABASE_PROJECT_REF`), the address must be that project, the project must **not** be a known development project, and **none** of `CATALOG_SOURCE=demo`, `BOOKING_SOURCE=demo`, `CATALOG_REST_URL`, `DEV_REST_TOKEN`, `DEV_SIGNED_IN_DEMO` may be set. Missing Supabase settings are an error, never a demo fallback.
3. A **development build** can only reach a known development project or a local test API. A production project address is refused, so a development build can never read production.
4. A build that fails the check shows a plain "This app cannot start" page and **connects to nothing**.
5. **Release builds contain no demo code.** `bootstrap.dart` branches on `kReleaseMode`, a compile-time constant: the demo catalog, the demo accounts and simulation, the books and the staff console are removed from the program, not hidden. The scan `tool/release_scan/scan_demo_content.py` proves it on every artifact.
6. `BOOKING_SOURCE=demo` cannot be selected in a release build (rule 6 of the verification) and the release path ignores it.

The list of development project references (`developmentProjectRefs`) is a constant in the code. When another development or staging project is created, add its reference there.

## Rules enforced by the database (migration 36)

A mistake in a configuration file cannot be the only barrier. `platform_flags.environment` is `development` by default and is set **once** to `production` on the production project (`supabase/production/01_mark_production.sql`). From then on, in the database itself:

* **Fictional rows are refused**: every table with an `is_demo` column (found by name, so later tables are covered) rejects inserting or updating a row with `is_demo = true`.
* **Test accounts are refused**: no account on `example.com/net/org`, `*.test`, `*.example`, `*.invalid`, `*.localhost` can be created or re-addressed.
* **One way only**: production cannot be set back to development; the flag row cannot be deleted.
* **Promotion is refused while any fictional row exists**, so a project that ever received a demo seed cannot become production.
* `production_data_audit()` (owner, SQL editor only) lists anything that should not exist. It returns no rows on a clean project.

The booking safety gate is unchanged: a real class takes bookings only when its center is verified, not suspended, has a written agreement in effect, and the platform switch `real_bookings_enabled` is on. The switch is created off and **no function exists that turns it on**; opening it is a reviewed, separately approved step (`first-center-pilot-plan.md`).

## What each build uses

| Artifact | Command | File |
|---|---|---|
| Student app, development test build | `powershell -File tool/build/build_release.ps1 -Environment development -Target android-apk` | `env/development.json` |
| Student app, production bundle for Google Play | `... -Environment production -Target android-bundle` | `env/production.json` + `android/key.properties` |
| The three dashboards | `... -Target dashboards` | the same file |

`build_release.ps1` verifies the file, builds, then scans the output for demo content, and uploads nothing. Templates: `env/development.example.json`, `env/production.example.json`.

## Secrets

Only the **publishable** key is ever in an app or a browser bundle. The service-role key, database password, SMTP key, Turnstile secret, upload keystore and `key.properties` are never committed (`.gitignore`: `env/*.json`, `key.properties`, `*.jks`). The build scan fails on the prefix `sb_secret_` (a Supabase secret key) in any built file, and the release checklist adds a check of the legacy service-role JWT (`deployment-plan.md`). The QR signing key is generated inside each database (`ticket_keys`) and is unreadable by clients; production creates its **own** when migration 31 runs, so development tickets are invalid there.
