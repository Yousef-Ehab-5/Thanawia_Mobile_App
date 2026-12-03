# Phase 8 proposal: production infrastructure

**Status: proposal for the owner. Nothing in it has been created, bought,
configured or deployed.** Prepared 30 Nov 2026, after Phase 7 was accepted
and major feature development was frozen.

> **Update 3 Dec 2026 (Phase 8 started at the owner's instruction).** The
> engineering preparation is done locally and the proposal is expanded into
> `docs/production/` (provisioning steps and recurring costs, environment
> architecture, authentication, onboarding, security review, privacy decisions,
> backup and deployment plans, pilot plan, blockers). **Still nothing has been
> created, bought, deployed or published:** the production project needs the
> owner's approval of `docs/production/provisioning-plan.md`. The decisions
> D-P1 to D-P4 below are answered there with recommendations and costs.

## Goal

A production environment that can host a **closed pilot** (a few real centers
with written agreements, their students and teachers) safely: separate from
development, private by default, recoverable, monitored, and changed only
through reviewed migrations and builds. Public launch is a later decision.

## Feature freeze (from 30 Nov 2026)

* No new features in the four applications or the database.
* Allowed: defect fixes, security fixes, performance fixes found by
  measurement, production configuration, documentation, tests, and the
  release work below.
* Each change still follows the definition of done (tests, review, local
  commit); the owner approves anything outside these limits.

## What the owner decides first (cannot be decided by an engineer)

| # | Decision | Options and what they mean | Why it matters |
|---|---|---|---|
| D-P1 | Supabase plan for production | Free (projects pause after a week of inactivity, daily backups only on paid plans, no leaked-password protection) vs Pro (paid per month per organization, daily backups kept 7 days, optional point-in-time recovery as an add-on, leaked-password protection, no pausing). Check current prices on supabase.com before deciding. | A production project must not pause and must have backups; the free plan is not suitable for real students. |
| D-P2 | Region | Frankfurt (eu-central-1, like development) or another region. Legal advice on where Egyptian minors' data may be stored (A7). | Latency for Egypt and data-location law. |
| D-P3 | Domain | A Thanawia-owned domain (bought by you). | Email sender, app links, dashboard addresses, privacy-policy URL. |
| D-P4 | Email provider | Resend (chosen in A1–A9) on the domain; free tier may suffice for a pilot. | Email confirmation, password reset, invitation emails. |
| D-P5 | Dashboard hosting | A static host with HTTPS (for example Cloudflare Pages, Netlify, Vercel or Firebase Hosting; all have free tiers for small static sites). | The three dashboards are static Flutter Web builds; no server is needed. |
| D-P6 | Crash reporting and alerting | Sentry or Firebase Crashlytics for the apps; Supabase's built-in log and report pages plus an alert channel (email) for the database. | Item 15 of the release checklist: nothing is monitored today. |
| D-P7 | Store accounts | Google Play developer account (one-time fee); Apple Developer Program (yearly fee); final app name, ID and icon (D2). | Required before any store testing track. |
| D-P8 | Legal | Privacy notice, terms, minimum age, guardian consent and its record, retention periods (A5, A6, A9). | Required before any real student. |

## Proposed environments

| Environment | Purpose | Data | Who has access |
|---|---|---|---|
| Local (exists) | Development and automated tests | Synthetic, local PostgreSQL | Developer |
| Development (exists, `aqrbdpgqtdbzohkoyzbb`, Frankfurt) | Integration, hosted checks, demos | Fictional `is_demo` records and disposable accounts | Owner, Claude (via the connector, development only) |
| **Production (proposed, new project)** | Closed pilot, then launch | Real records only; no seeds, no demo data | Owner; at least two platform owners with two-step verification; no connector access by default |

Optional later: a staging project (copy of production's schema, synthetic
data) when more than one person ships changes.

## Production setup, in order (each step needs your go-ahead)

1. **Project.** Create the production project in your organization (D-P1,
   D-P2). Turn on MFA for every Supabase dashboard member. Record the project
   reference in a private note, not in the repository.
2. **Schema.** Apply migrations 1 to 27 in order (CLI `supabase db push` from
   a clean checkout, or the SQL editor), never the seeds. Compare the schema
   with a local build of the same migrations (the fingerprint query used in
   development). Record versions.
3. **Auth settings.** Email confirmation on; SMTP through the provider (D-P4);
   leaked-password protection (plan); minimum password length; JWT lifetime
   (decision); redirect allow-list: verified Android App Links and iOS
   Universal Links, the dashboards' HTTPS addresses; CAPTCHA (Cloudflare
   Turnstile, A1–A9).
4. **Storage.** The two photo buckets with the same policies (migration 5 and
   later) and limits.
5. **Maintenance jobs.** Supabase Cron with `supabase/schedules/maintenance_cron.sql`,
   then the checks of `docs/operations/maintenance-jobs.md`.
6. **First platform owner.** A reviewed, one-time grant for an identity you
   verify, two-step verification enrolled at once; a second platform owner the
   same way; recovery procedure (security review, finding 41).
7. **Backups and restore test.** Daily backups (plan); one restore into a
   scratch project before the pilot, documented.
8. **Monitoring.** Crash reporting in the apps (D-P6, with a privacy note);
   database alerts by email; a weekly check of `admin_maintenance_status()`,
   the advisors and the logs; an incident runbook (suspend an account, revoke
   a grant, close a center's bookings, restore).
9. **Dashboards.** Build each dashboard with the production publishable key
   (git-ignored config), deploy to the static host (D-P5) behind HTTPS with
   security headers (content security policy, no framing), and add the
   addresses to the Auth allow-list. Not indexed by search engines.
10. **Mobile apps.** Final identity (D2), signing keys kept by you (never in
    the repository), release builds that refuse demo data, Play closed testing
    and TestFlight on real devices (release checklist 16, 17, 19, 20).
11. **Pilot data.** Real centers, branches, teachers and classes entered and
    verified with the centers; written agreements recorded before any center's
    bookings are enabled (hard rule 10, D1).
12. **Go/no-go review.** The release checklist with every blocker closed.

## Release and change process

* Every database change: a numbered migration, reviewed, applied to
  development first, fingerprint-compared, then to production in a
  maintenance window after a backup; versions recorded.
* Apps: versioned builds from tagged commits; staged rollout on Play;
  TestFlight first on iOS; previous versions kept for rollback.
* No one applies ad hoc SQL to production except in an incident, and then it
  is written down and turned into a migration.
* Pushing to GitHub, merging and deploying remain the owner's decisions.

## Costs (to confirm by the owner on the providers' current price pages)

Recurring: Supabase plan (D-P1) and any add-ons, the domain, the Apple
Developer Program. One-time: Google Play registration. Possibly zero for a
small pilot: email provider, dashboard hosting, crash reporting, Cloudflare
Turnstile (free tiers). Claude will not sign up for, or buy, any of these.

## Risks and how this plan handles them

| Risk | Handling |
|---|---|
| Real data mixed with demo data | Separate project; no seeds; release builds refuse demo data |
| Lost administrator access | Two platform owners; backup authenticators; written recovery |
| Data loss | Paid-plan backups; restore tested before the pilot |
| Unnoticed failures | Crash reporting, alerts, maintenance status, weekly review |
| Legal exposure with minors | Privacy and consent decisions before any real student |
| Overbooking or wrong bookings | Server rules and tests already in place; bookings enabled per center only with a written agreement |

## What Claude can do after approval, and what it cannot

* Can: prepare configuration files, scripts and checklists; verify schemas;
  run read-only and rolled-back checks; write the runbooks; build the apps and
  dashboards locally.
* Cannot without explicit approval: create projects, buy anything, change
  production settings, deploy, push, or touch production data. The connector
  is not given production access unless you decide otherwise.
