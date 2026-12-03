# Phase 8: production transition audit

Prepared 2 Dec 2026 (branch `prototype-and-accounts`, local). **Nothing in this phase bought, created, deployed, published or switched on anything outside this computer.** The hosted development project was only read (advisors and counts); its schema is still migrations 1 to 35.

Status words: **Done** (built and tested; evidence named), **Partly**, **Pending** (needs you or an approval), **Blocker**.

## 1. What the system is today

| Piece | State |
|---|---|
| Student app (Android, iOS) | Built. Real backend path complete; the demo simulation remains only in debug and profile builds |
| Center, Teacher and Admin dashboards (Flutter Web) | Built and verified on the development project. Supabase only (never a demo fallback) |
| Backend | Supabase development project, migrations 1 to 35 applied. **Migration 36 (this phase) exists only as a file and is tested on a local PostgreSQL** |
| Production project | **Does not exist.** Creating it needs your approval of the configuration (`provisioning-plan.md`) |
| Real bookings | Closed: `platform_flags.real_bookings_enabled = false` and no function can change it |

### Completed versus unresolved (nothing was marked passed without evidence)

| Item | Status | Evidence / what is missing |
|---|---|---|
| QR tickets, check-in, attendance, cash receipts (migrations 31 to 35) | **Provisionally accepted by you; not fully accepted** | Hosted SQL tests, 49 of 51 real-session checks (the other 2 were script faults, disproved separately), live sync. **Still open: Q1d** (updated tickets SQL test, you run it in the SQL editor), **Q2** physical camera test, **Q3** student app in a real UI, **Q4** Center scanner and Teacher attendance, **Q5** Admin analytics with your session. They stay pending until you report them |
| Retention of attendance, scan log, cash receipts | **Undecided** | `docs/decisions/attendance-data-retention.md`; see section 5 below |
| `attendance_recorded` signal cleanup | Prepared, **inactive** (`supabase/proposed/`) | Needs a separate review; not touched |
| Email confirmation, SMTP, redirects, MFA recovery | **Blockers, pending** | Need a domain and a provider (`authentication-guide.md`) |
| Privacy notice, terms, minors | **Blockers, legal** | `privacy-retention-decisions.md` |
| Physical device testing on Android and iOS | **Pending** | Only emulator and widget tests so far |

## 2. Demo and prototype behaviour: found, and what was done

Method: searched the four apps for fictional data, mock repositories, demo labels, simulated flows, hard-coded sample content, development switches and test credentials; built a release APK and three production web builds and scanned the compiled output with `tool/release_scan/scan_demo_content.py`.

| # | Found | Where | Action | Result |
|---|---|---|---|---|
| 1 | Fictional catalog (3 centers, teachers, classes) | `lib/data/demo/*` | Reachable only in a non-release build: the release path of `bootstrap.dart` never references it | **Release APK scan: none of 23 demo markers present** (a debug APK contains them: the scan is proven to detect them) |
| 2 | In-memory demo accounts, simulated registration, booking, Schedule, notifications, tickets and center-staff console | `lib/data/demo/*`, `bootstrap.dart` | Same: removed from release builds at compile time (`kReleaseMode`) | Scan clean |
| 3 | Study books (fictional, no backend table), "Study books" Home card and Profile row, `/books` routes | `features/books`, router, Profile | Compile-time removed from release builds (`prototypeFeaturesCompiledIn`); also switched off by `booksEnabledProvider` for tests | Scan clean; widget tests (`test/routing/production_surface_test.dart`) |
| 4 | "Prototype tools", "Center staff console", "Demo account", "Demo Student" captions | Profile | Compile-time removed from release builds | Scan clean |
| 5 | "Fictional demo center/teacher (for development only)" switches that create fictional records | Admin Dashboard | Hidden in production builds (`BuildEnvironment.isProduction`, a compile-time constant); the demo filter pill and the sentence about demo counts are hidden too. **The database refuses such rows anyway** (migration 36) | Production web build scan: see section 4 |
| 6 | Development shortcuts: `DEV_SIGNED_IN_DEMO`, `CATALOG_SOURCE=demo`, `BOOKING_SOURCE=demo`, `CATALOG_REST_URL`, `DEV_REST_TOKEN` | build settings | A production build **refuses to start** if any is set; release builds refuse them too | 19 unit tests of the rules |
| 7 | Release builds threw "no production data source yet" | `bootstrap.dart` | Replaced by a real Supabase-only production path | Release APK built |
| 8 | "Demo content" caption string | generated localization | **Accepted dormant string**: it is shown only when a record is flagged fictional in the database, and a production database cannot contain one (migration 36). It is the one marker the scan does not forbid |
| 9 | Seed and test scripts that create fictional rows and `@example.test` accounts | `supabase/seed/*`, tests | Never run on production; the database now refuses the rows and the addresses (migration 36) | Local SQL test |
| 10 | Release APK signed with the debug key | `android/app/build.gradle.kts` | Signs with `android/key.properties` when present; `build_release.ps1` refuses a production Android build without it | Needs your upload key |
| 11 | Application ID `com.example.thanawia` | Android, iOS | **Not changed: needs your decision.** Google Play rejects `com.example` | Blocker 8 |

Not found: hard-coded phone numbers, fake reviews or ratings, fake statistics, test credentials in source (the disposable passwords live only in the git-ignored `env/hosted_test_accounts.json`), mock fallbacks that run when a request fails (a failed request shows an error with Retry, covered by the existing screen tests).

## 3. Empty, error and offline states

Every data screen already has loading, empty, error (Retry) and offline states from Phases 4 to 7. New in this phase: `test/production/empty_world_test.dart` runs the student app against a world with **reference data only** (areas, grades, subjects; no teacher, center, class, booking or registration) and checks Home, Explore, Schedule, Notifications and Registrations: no fictional name appears, no error, no endless spinner, and each says plainly that nothing exists yet ("No teachers listed in ... yet", "Nothing scheduled yet" with an Explore button, "No notifications yet", "No registrations yet"). The dashboards have empty states for their lists (classes, lectures, registrations, students, teachers, notifications) and show server figures, so a project with no data shows zeros, never sample numbers (analytics are computed by the server from the real rows). Dashboards were **not** run against an empty production database (none exists); the empty-state walk-through of the three dashboards on an empty project is part of the first production test (`deployment-plan.md`, step 9).

## 4. Release-build evidence (what was actually run)

| Check | Result |
|---|---|
| Release APK (`APP_ENV=development`, server booking) built and scanned | **Built (60 MB); clean: none of 23 demo markers** (re-run after the last code change) |
| Debug APK scanned as a control | Markers found (22), so the scanner works |
| Production web builds of the three dashboards (`APP_ENV=production`, placeholder project address, no real key) | **All three built; clean: none of 23 markers each** (Center, Teacher, Admin) |
| Production configuration with the development project | **Refused** at start-up and by `tool/build/verify_env_file.dart` |

## 5. Known data-protection issue: cash receipts and account deletion

Deleting a student account deletes the student's profile, registrations, bookings, history, signals **and the cash receipts the center recorded for them** (cascade). A center loses its own financial record when a student leaves. Options (decision for you and counsel; **nothing changed**):

| Option | What it does | Cost |
|---|---|---|
| A. Keep today's behaviour | Receipts disappear with the account | Centers' records have holes; simplest |
| B. Anonymize receipts (recommended to evaluate) | On deletion, keep the receipt row (amount, date, center, class) and remove the link to the student | A migration; the center can still reconcile its cash |
| C. Refuse deletion while receipts exist within a retention period | The student is told to contact support | Friction; conflicts with a right to delete |
| D. Soft-delete the account (disable, then purge after the period) | Receipts kept until the period ends | A new lifecycle |

The attendance-signal cleanup (`supabase/proposed/`) is a separate decision and stays inactive.

## 6. Dev records to review before production

On the development project (read-only count, 2 Dec 2026): 1 center, 1 branch, 1 teacher and 1 class are **not** flagged fictional (created while you tested onboarding), plus 4 accounts on ordinary addresses and 31 on test domains. Nothing was copied, relabelled or deleted. Plan: `dev-records-reentry-plan.md`.
