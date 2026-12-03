# Remaining release blockers (3 Dec 2026)

Ordered by what must happen first. **Owner** = needs you; **Claude** = I can do it after the owner step it depends on.

| # | Blocker | Owner / Claude | Detail |
|---|---|---|---|
| 1 | Approve the provisioning configuration and costs | Owner | `provisioning-plan.md` (about $25 per month minimum; about $145 per month with PITR and the paid e-mail tier; store fees) |
| 2 | Production Supabase project, domain, SMTP, Cloudflare | Owner (accounts, payment); Claude prepares every step | Nothing exists yet |
| 3 | Apply migrations 1 to 36 on production from the files and verify | Claude + owner | If the connector declines, you apply and Claude verifies |
| 4 | Auth settings: e-mail confirmation on, redirects, Turnstile, password rules; test sign-up with a real mailbox | Owner (settings), Claude (tests) | `authentication-guide.md` |
| 5 | First platform owner and a second owner, two-step verification | Owner | Procedure written; **never executed** |
| 6 | Privacy notice, terms, booking terms, partnership agreement, minors and guardian consent | Owner and counsel | `privacy-retention-decisions.md` |
| 7 | Retention and cash-receipt-on-deletion decision | Owner and counsel | Then Claude writes the migration |
| 8 | Application ID (`com.example.thanawia` is rejected by Google Play), app name, icon, splash, store listing | Owner | Then Claude changes the identifiers |
| 9 | Android upload key (`key.properties`); iOS: Apple account, cloud macOS build, TestFlight | Owner | `deployment-plan.md` §4 |
| 10 | Your manual acceptance: Q1d, Q2 (physical camera), Q3, Q4, Q5 | Owner | Still **pending**, not claimed as passed |
| 11 | Real-device testing on Android and iOS (not only emulators) | Owner device, Claude tests | None done on iOS |
| 12 | Error monitoring and alerting (Sentry or similar), invitation e-mails sent automatically, verified App Links / Universal Links | Claude after approval; domain needed | Not built; each needs a dependency review or the domain |
| 13 | Backup (PITR) enabled and one restore drill | Owner + Claude | `backup-recovery-plan.md` |
| 14 | Maintenance jobs scheduled on production | Claude after migrations | `supabase/schedules/maintenance_cron.sql` |
| 15 | Real catalog data and written agreements for the pilot center | Owner | `onboarding-guide.md`; nothing is invented |
| 16 | Pilot approval before **real bookings** are enabled | Owner | `first-center-pilot-plan.md` |

## Done in this phase (evidence in `transition-audit.md`)

Environment verification in all four apps and before builds; a Supabase-only production data path; demo and prototype code removed from release builds (scanned); production-only UI changes in the Admin Dashboard; empty-world tests; migration 36 enforcing the separation in the database (local, tested); production SQL runbook files; build scripts; release signing configuration; this documentation set.

## Not done on purpose

No production project created, nothing purchased, deployed, pushed or published; migration 36 **not applied** to the development project (the hosted schema stays at migrations 1 to 35 as you instructed; it is applied to production at provisioning, and to development when you say so); real bookings still disabled; accounts and fixtures preserved; retention and deletion unchanged; the cleanup proposal inactive.

Note: the inactive cleanup proposal in `supabase/proposed/` carries the file number 36 from before Phase 8; if it is ever approved it is renumbered 37 (migration 36 is now the environment separation).
