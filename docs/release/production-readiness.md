# Production release readiness

**Updated 3 Dec 2026 for Phase 8 (production transition): the detailed, current set is in `docs/production/` (start at its README, then `remaining-blockers.md`). This page keeps the item list; where it says migrations 1 to 35, production also needs 36.**

Prepared 29 Nov 2026 at the end of Phase 7. For the owner: what is done, what
is still needed before real students, centers and teachers use Thanawia, and
which items block a release. **Nothing here has been decided, bought,
deployed or switched on by Claude.** Each pending item says who acts and how.

Status words: **Done** (built and verified, evidence named), **Partly**,
**Pending** (not started or waiting for a decision), **Blocker** (a release
cannot happen without it).

## Summary of blockers

1. A production Supabase project, separate from development (1).
2. A domain, an email provider and email confirmation turned on (3 to 6).
3. Privacy notice, terms, and a legal decision on minors and guardian consent (11, 12).
4. The maintenance jobs scheduled on the production project (done and verified on development, section 2 below).
5. Real-device testing on Android and a first iOS build (16, 17).
6. Written center agreements before any real booking (hard rule 10, D1): recorded by a platform owner in the Admin Dashboard (migration 29); real bookings also need the platform switch, which stays off until you decide commercial launch.
7. A reviewed import of the real catalog from validated CSV files (`docs/decisions/prelaunch-accounts-and-catalog.md`, section 7).

## 1. Environments

| # | Item | Status | What is needed |
|---|---|---|---|
| 1 | Separate production Supabase project | **Blocker, pending** | Create it in your Supabase organization (plan and region are your decision; development is in Frankfurt). Apply migrations 1 to 36 in order, **from the files** (CLI or file upload, never pasted text: finding 56), and compare the schema with the files afterwards with the SQL editor or the CLI, never the development seeds (`supabase/seed/*` are fictional). Record versions. |
| 2 | Configuration per environment | **Done in code and database (Phase 8)** | `lib/core/app_environment.dart` (all four apps and `tool/build/verify_env_file.dart`): release builds must declare `APP_ENV`; production must name its own project, can never be the development project and refuses every development switch; migration 36 makes the production database refuse demo rows and test-domain accounts. Release APK and production web builds scanned: no demo content (`docs/production/transition-audit.md`). A production file is made by you from `env/production.example.json`. |

## 2. Database state to review before production

| Item | Status | Notes |
|---|---|---|
| Migration 28 (accounts separated from student profiles) | Done on development (30 Nov 2026, checklist P) | 15 old student profiles of role holders kept as "review" for your decision. |
| Migrations 29 and 30 (catalog onboarding, agreements, booking gate; Arabic search function in escapes) | Done on development (1 Dec 2026, checklist P) | Then on production with the others. The platform switch `real_bookings_enabled` is created off and has no function to change it. |
| Migrations 31 to 35 (QR tickets, attendance, cash receipts, teacher and administrator attendance views, notification feed without check-in signals) | Done on development (2 Dec 2026, checklist Q) | Migration 35 (server-validated confirmation, lecture-bound scanning, audited corrections, teachers read-only) is applied and verified on the development project (checklist Q). Needs production review of: attendance, scan-log and **cash receipt** retention (`docs/decisions/attendance-data-retention.md`: receipts are deleted with the student's account today), the legal basis for recording minors' attendance (decision record §5), and `ticket_keys` (the signing secret is generated once per database: rotate it by a reviewed migration if it is ever exposed; old tickets then fail and students simply get a new one). The tickets SQL test still has to be run on the hosted project (Q1). |
| Migrations 1 to 27 | Done on development | Each compared kind by kind with the files; migration 24 applied by you and verified (identical to 1 to 25 in file order); 27 applied with your approval (identical to 1 to 27). |
| **Scheduled jobs** | **Active on development (30 Nov 2026); blocker for production** | Supabase Cron on development: hold expiry every 5 minutes, signal cleanup daily at 01:30 UTC; scheduled runs verified (checklist O). Operating procedure: `docs/operations/maintenance-jobs.md`. For production: run `supabase/schedules/maintenance_cron.sql` there after migration 27. Runs are recorded and visible through `admin_maintenance_status()`; nothing alerts yet (item 15). |

## 3. Accounts and authentication

| # | Item | Status | What is needed |
|---|---|---|---|
| 3 | Platform owner provisioning | Partly | Development owner made with `supabase/dev/bootstrap_platform_owner.sql`. Production: one reviewed, one-time operation after checking the person's identity; two-step verification enrolled at once; **at least two platform owners**. |
| 4 | MFA recovery (lost authenticator) | Procedure written | No bypass exists. Each administrator enrolls a backup factor; if all are lost: a platform owner revokes the grant, identity is checked out of band, the Supabase project owner removes the factors in the Supabase dashboard, the person enrolls again (security review, finding 41). Decide whether center owners must use two-step verification too (recommended). |
| 5 | Email domain and SMTP | **Blocker, pending** | A Thanawia-owned domain (you buy it), then a transactional provider (Resend was chosen, A1 to A9): DNS records, a sending-only key, SMTP settings in Supabase, sender address. |
| 6 | Email confirmation | **Blocker, pending** | Off on development only. Turn on *Confirm email* with the production deep links (A1) once SMTP works; test sign-up end to end. |
| 7 | Invitation emails | Pending | Codes are shown once in the dashboards and passed by hand in development. Production: send them to the invited address (Edge Function or Auth mailer). Acceptance rules unchanged. "Activate your account" in production: create the account, confirm the email, sign in, enter the code (needs 5 and 6). |
| 8 | Password recovery | Partly | Built in the student app and dashboards; needs SMTP (5) and redirect URLs (10). |
| 9 | Leaked-password protection, session lifetime | Pending, your decision | Leaked-password protection needs a paid Supabase plan. Access-token lifetime (default one hour): shorter limits the window of a stolen token; a suspended account's old token already reads and changes nothing (migration 24, verified with real sessions). |
| 10 | Redirect URLs | Pending | Add the production app links (verified Android App Links, iOS Universal Links) and the deployed dashboards' HTTPS addresses to the Auth allow-list. |

## 4. Privacy, minors and data

| # | Item | Status | What is needed |
|---|---|---|---|
| 11 | Privacy notice and terms | **Blocker, pending** | Written by you or your counsel. Must name the student's WhatsApp number and every account's name and mobile (new, 30 Nov 2026), and what each party sees: centers see their applicants' forms; teachers see confirmed students' names; administrators see names, studies and statuses (audited); the history of each booking and registration is kept. Support email and policy URL are yours to provide. |
| 12 | Minors and guardian consent | **Blocker, legal decision** | Students are under 18. Minimum age, guardian consent and its record are legal decisions (A5, A6). The registration form already asks for a guardian's name and mobile. |
| 13 | Deletion and retention | Partly | Account deletion deletes the student's profile, registrations, bookings, history and signals (tested). Decide retention for audit entries, ended registrations and bookings, and signals (14 days in code). |
| 14 | Backups | Pending | Choose the plan's backup level (point-in-time recovery is plan-dependent) and test one restore into a scratch project. |

## 5. Operations

| # | Item | Status | What is needed |
|---|---|---|---|
| 15 | Monitoring and incident response | Pending | Nothing is monitored today (no crash reporting, no alerting; `admin_maintenance_status()` reports overdue jobs but nobody is alerted). Decide a crash reporter for the apps (Phase 11 in the plan), log retention, who is called, and a short runbook (suspend an account, revoke a grant, close bookings of a center, restore). |
| 16 | Android device testing | **Blocker, pending** | A physical phone: install, sign up with confirmation, registration-booking-Schedule journey, offline start, deep links (checklist I). |
| 17 | iOS | **Blocker, pending** | A cloud macOS build (D7), an Apple Developer account, TestFlight on a real iPhone. Never built yet. |
| 18 | Dashboard hosting | Pending | Three Flutter Web dashboards: a host with HTTPS only, security headers, their addresses in the Auth allow-list. No public deployment has been made. |
| 19 | Google Play | Pending | Final application ID and name (D2; `com.example.thanawia` cannot be published), signing key kept by you, store listing, Data safety form, account deletion URL, closed testing (12 testers for 14 days for a new personal account). |
| 20 | App Store | Pending | Bundle ID, privacy labels, review notes, deletion in the app (done) and on the web. |
| 21 | Closed pilot | Pending | A small group of real centers with **written agreements** before any real booking (hard rule 10, D1 open); real listings entered and verified; demo data never in production (enforced in code). |
| 22 | Rollback | Partly | Each migration has an undo note (development only; destructive undo files under `supabase/rollbacks/` for older ones). For production: take a backup before each migration, apply in a maintenance window, keep the previous app versions available, and prefer forward fixes for data. |
| 23 | Performance at volume | Partly | Measured on a synthetic workload (Phase 7F). Administrator overview, bookings and report take 1 to 2.3 s at 30 000 bookings: acceptable now; revisit before that volume. Measure start-up on a real phone. |

## Next phase

Major feature development is frozen (owner, 30 Nov 2026). The production
setup is proposed in `docs/decisions/phase-8-production-infrastructure-proposal.md`;
nothing is created or bought until you approve it.

## What is done (evidence)

* Four applications on one backend with server-enforced roles and isolation;
  27-step journey and 27 negative checks with real sessions on development;
  57 earlier security checks still pass (checklist N).
* Registration and booking integrity: period lock, idempotency, expiry at read
  time, staff decisions, seat re-check; concurrency tests pass.
* Lifecycle history, live updates, explicit class classification, registration
  policy in the Center Dashboard (Phase 7A to 7D).
* Security review findings 1 to 44 (`docs/decisions/accounts-security-review.md`).
* Secrets: none in the repository or its history (scan of 29 Nov 2026).
