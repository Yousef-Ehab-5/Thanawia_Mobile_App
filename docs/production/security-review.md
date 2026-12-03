# Phase 8 security review (2 Dec 2026)

Scope: what changed or was re-examined in the production transition, plus a read-only check of the development project. Earlier reviews stay valid and are not repeated: findings 1 to 76 (`docs/decisions/accounts-security-review.md`, `phase-7-platform-hardening.md`, `prelaunch-accounts-and-catalog.md`, `qr-tickets-and-attendance.md`). **No new penetration test was run; the production project does not exist and has not been tested.**

## 1. New findings (numbered on from 76)

| # | Finding | Severity | Status |
|---|---|---|---|
| 77 | **A release build had no production path** (it threw at start) and nothing stopped a production build from being pointed at the development project, or a development switch (`BOOKING_SOURCE=demo`, `DEV_SIGNED_IN_DEMO`, a local REST address) from being compiled into a release | High for launch | **Fixed:** build-environment verification in all four apps and before each build (`lib/core/app_environment.dart`, 19 tests); refusal screen; production forbids every development switch; a development build can reach only a known development project |
| 78 | The separation of demo and real data was only a convention (flags and a seed file) | High for launch | **Fixed in the database (migration 36, local; not yet on any hosted project):** one-way environment flag, fictional rows and test-domain accounts refused on production, promotion refused while demo rows exist, audit function. SQL-tested |
| 79 | Release APKs contained the demo catalog code and prototype screens (compiled in, only switched off) | Medium | **Fixed:** removed at compile time from release builds; verified by scanning the release APK (23 markers absent) and a debug APK control (markers found) |
| 80 | The Admin Dashboard offered "Fictional demo center/teacher" creation switches in every build | Medium | **Fixed:** hidden in production builds; the database refuses such rows regardless |
| 81 | Release builds were signed with the debug key | Medium | **Fixed in the build files:** release signing from the git-ignored `key.properties`; the production build script refuses without it. The upload key itself is yours to create |
| 82 | The signing/secret leak risk: a Supabase secret key in an app or web bundle | Informational | The build scan fails on a real `sb_secret_...` key (the SDK's own prefix constant is allowed) |
| 83 | **Enabling CAPTCHA (Turnstile) in the production Supabase project would lock out the three dashboards**: only the student app can send a Turnstile token (`lib/data/auth/captcha.dart`); the dashboards' sign-in, activation and password reset send none, and Supabase applies the setting project-wide to sign-in, sign-up and password-reset requests (I could not confirm the exact enforcement rule from the documentation; it must be tested before enabling) | High if enabled by mistake | **Handled by procedure:** the runbook keeps CAPTCHA **off** for the pilot start and the production example file carries no Turnstile key. Decision later: build Turnstile into the dashboards (a small feature, needs approval), or rely on e-mail confirmation and rate limits for a closed pilot |
| 84 | `supabase config push` from this repository would write the **development** auth settings (confirmation off, development redirect) to a project | High if done to production | **Handled by procedure:** forbidden in the runbook; `db push` is always run with `--remote` and never with `--include-seed`; the CLI targets the local database by default |

## 2. Read-only check of the development project (Supabase advisors, 2 Dec 2026)

| Advisor | Result | Assessment |
|---|---|---|
| Security: RLS enabled, no policy (11 tables) | Info | **By design:** tables such as `account_suspensions`, `attendance_events`, `center_agreements` have no client policy and no client grant; clients reach them only through checked functions |
| Security: `SECURITY DEFINER` functions executable by `anon` (2: `group_availability`, `period_availability`) | Warn | **By design:** the public seat figures for a pool Thanawia accounts for; they return only counts, never personal data. Reviewed in Phase 7 |
| Security: `SECURITY DEFINER` functions executable by `authenticated` (126) | Warn | **By design:** this is the application's API. Each function checks `auth.uid()`, the role grant, the center or teacher scope, or the administrator gate with two-step verification inside the function (`set search_path ''`). Covered by the SQL tests and the 57 + 27 + 51 real-session checks. Not a finding |
| Security: leaked-password protection disabled | Warn | **Open:** paid-plan feature; decision in `authentication-guide.md` |
| Performance: 39 unindexed foreign keys, 6 unused indexes, 10 tables with multiple permissive policies | Info / Warn | **Accepted for now:** all are small-table or audit-column cases; Phase 7F measured the real queries (RLS decided once per query). Re-measure with real volume after the pilot starts; do not add indexes speculatively |

## 3. Areas reviewed against the Phase 8 list

| Area | Evidence | Status |
|---|---|---|
| RLS on every table, grants, functions | Advisors above; hosted schema equals the migration files (fingerprint) | Verified on development |
| Cross-center authorization | Phase 7 and Q checks with two centers and real sessions | Verified on development; **repeat on production before the pilot** (`deployment-plan.md`) |
| Administrator permissions, two-step verification, no bypass | Phase 6 and 7 real-session checks | Verified on development; production owner bootstrap procedure written, not executed |
| Teachers read-only for attendance, no payments | Migration 35, hosted real-session checks (49/51; 2 script faults disproved) | Verified on development |
| Suspension, session revocation | Phase 7E for every role | Verified on development |
| Invitation attempt limits, single use, expiry | Phase 6, 7E | Verified on development |
| Booking concurrency and overbooking | Local PostgreSQL race tests, hosted checks | Verified |
| QR confirmation, duplicate attendance and receipts | Q checks | Verified on development; **physical camera pending (Q2)** |
| Storage | Two public photo buckets with role-restricted writes (migration 5) | Reviewed in file; verify on production after provisioning |
| Secrets | Only the publishable key in builds; scan for secret keys; `.gitignore` for env, keystores, `key.properties` | Verified |
| CORS and redirects | Supabase allow-list | **Pending** production configuration |
| Rate limiting | Invitation and ticket-failure limits in the database; Auth limits are Supabase settings | **Pending** production settings; no custom throttling in front of the REST API |
| Production cannot be reached by development accounts | Different project, keys and users; a development build refuses a production address and vice versa | Verified by unit tests; **to be demonstrated live** when production exists |

## 4. Known residual risks (accepted or open)

* A cash-receipt cascade on account deletion (`transition-audit.md` §5): a data-integrity and legal decision.
* The attendance, scan-log and receipt retention is undecided.
* The student's WhatsApp number and minors' records are personal data of minors: the legal basis and guardian consent are open (`privacy-retention-decisions.md`).
* There is no external monitoring or alerting; the maintenance jobs record results that an administrator can read, nothing pages anyone.
* The Cloudflare Turnstile and e-mail settings are not exercised against production.

**Readiness statement:** the application code and database design carry no known critical issue. The production *infrastructure*, configuration and the legal items are not in place, so the system is **not** declared ready for real users (`remaining-blockers.md`).
