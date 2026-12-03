# Production provisioning plan and recurring costs

> **Superseded in part (3 Dec 2026, Phase 9):** the exact steps are now in `phase-9-runbook.md` and the final cost figures in `cost-breakdown.md` (production in its own Pro organization, no PITR initially, Resend free, Cloudflare Pages free). This page keeps the original comparison of options.

**For your approval. Nothing in this document has been bought, created or configured.** Prices were looked up on 2 Dec 2026 from the vendors' pages and third-party summaries; several figures are from secondary sources and **must be re-checked on the vendor's pricing page on the day you buy**. Amounts are US dollars, before tax, and exclude your own time.

## 1. What is needed, and the simplest option for each

| # | Need | Recommended (simple) | Alternative | Why |
|---|---|---|---|---|
| 1 | Production database, auth, storage, realtime | **Supabase Pro**, a **new project** in your organization, region **Frankfurt** (same as development; nearest Supabase region to Egypt) | Self-hosting: rejected (you would run backups, security patches, TLS and monitoring yourself) | The whole backend is built for Supabase |
| 2 | Backups | Pro daily backups included; **add Point-in-Time Recovery (7 days) before the first real booking** | Daily backups only | Cash receipts and attendance are records people rely on: PITR restores to the minute |
| 3 | Sending e-mail (confirmation, password reset, invitations) | **Resend** via Supabase custom SMTP (decision A1 to A9) | Any SMTP provider | Supabase's built-in sender is for tests and is rate limited |
| 4 | A domain | One domain you own, used for the sending address, the dashboards and the app links | Subdomains of a free host: not acceptable for e-mail deliverability and app links | E-mail authentication (SPF, DKIM) and verified app links need a domain you control |
| 5 | Hosting the three dashboards (static Flutter Web) | **Cloudflare Pages** (static files, HTTPS included, free tier), one site per dashboard on subdomains | Netlify, Vercel, Firebase Hosting, Supabase-adjacent hosting | They are static files: no server to run |
| 6 | Bot protection on sign-up | **Cloudflare Turnstile** (already chosen, A-decisions) | None | Already integrated in the apps |
| 7 | Error monitoring | **Sentry** Developer (free) for the apps, started at first pilot | None | Not yet integrated: a small, separate task (see section 5) |
| 8 | App stores | **Google Play Console** (one-time) and **Apple Developer Program** (yearly) | Android only at first | iOS builds need a cloud macOS service or a Mac (not yet chosen) |
| 9 | iOS builds | A cloud macOS build service (for example Codemagic, free tier or pay-per-minute) | A Mac | You have no Mac; to be priced when you choose |
| 10 | Support address and policy pages | A mailbox on your domain; a web page for the privacy notice and terms | | Required by both stores |

## 2. Recurring cost estimate

| Item | Monthly | Yearly | Source and confidence |
|---|---|---|---|
| Supabase Pro plan (one organization) | about **$25** | $300 | Supabase pricing page; includes $10 compute credit, which covers one Micro instance. **Your development project (if kept on the same organization) adds its own compute (about $10 per extra Micro project)**; if development stays on the free plan in a separate organization, it costs nothing |
| Supabase compute for production | $0 to about $10 | | The credit covers one Micro project; a **Small** instance is advisable once real traffic arrives (about $15 per month: check the compute table) |
| Point-in-Time Recovery, 7 days | **$100** | $1,200 | Supabase PITR documentation. **This is the largest single cost.** Without it you keep daily backups only |
| Resend | $0 (3,000 e-mails, 100 per day) or **$20** (50,000) | $0 or $240 | Resend pricing. The free daily cap of 100 can be reached when many students sign up in a day |
| Domain | about $1 | about $10 to $15 | Typical price; depends on the extension (Egyptian domains cost differently) |
| Cloudflare Pages and Turnstile | $0 | $0 | Free tier; verify the build and bandwidth limits |
| Sentry (Developer) | $0 | $0 | Free tier, 5,000 errors per month; Team is about $26 per month if needed |
| Google Play Console | one-time **$25** | | Google |
| Apple Developer Program | | **$99** | Apple |
| Cloud macOS builds | $0 to about $30 while building | | Depends on the service |

**Minimum to start a closed pilot** (one project, daily backups, free e-mail tier, free hosting): about **$25 per month + a domain (about $12 per year)**, plus one-time $25 (Google) and $99 per year (Apple) when you publish.
**Recommended before real bookings** (adds PITR and the paid e-mail tier): about **$145 per month ($25 + $100 + $20)**, plus the same store fees.

Cost drivers that grow with use: Supabase compute size, database size and egress, e-mail volume. At pilot scale (tens of centers, thousands of students) none of the usage-based items is expected to matter; the fixed items above are the budget.

## 3. Provisioning steps (you act; Claude prepares and verifies)

Order matters; do not skip the checks. Each step names who acts.

1. **You decide** the plan, region, domain name and the project name (suggested: `thanawia-production`). **Approve this document** (or tell me what to change).
2. **You** buy the domain; add it to Cloudflare (DNS). Create the Resend account and verify the domain (DNS records SPF, DKIM, return path). Create a sending-only API key. *Keep it out of the repository.*
3. **You** create the Supabase production project (new organization member or the same organization; project owner = you only, with two-step verification on your Supabase account). Choose a strong database password; store it in your password manager. **Never use the development project's keys.**
4. **Claude** prepares the exact migration run: `supabase/migrations/…01` to `…36` applied **from the files in order** with the Supabase CLI (never pasted text; finding 56), then compares the schema with the files kind by kind (`supabase/checks/schema_fingerprint.sql`). With your approval Claude can apply them through the connector once it is connected to the production project; if the connector declines a migration, you apply it in the SQL editor and Claude verifies and records it.
5. **You** run `supabase/production/01_mark_production.sql` (migration 36 must be applied first). Then `02_audit.sql` (must return no rows from its first query) and `04_reference_data_check.sql`.
6. **You** configure Auth: e-mail confirmation **on**; custom SMTP (Resend); minimum password length; the redirect URLs (`authentication-guide.md`); CAPTCHA with the Turnstile secret; session lifetime; leaked-password protection if your plan allows.
7. **You** check the two photo buckets (`center-photos`, `teacher-photos`) that migration 5 creates: public read for listing photos, writes only through the role policies.
8. **You** run `supabase/schedules/maintenance_cron.sql` (hold expiry every 5 minutes, signal cleanup daily).
9. **You** create your own account and run `supabase/production/03_first_platform_owner.sql` with your address; enroll two-step verification; create a second owner. (`authentication-guide.md`)
10. **Claude** builds the apps and dashboards with `env/production.json` (created by you from the example; contains only the publishable key), scans them, and you deploy the dashboards to Cloudflare Pages yourself or approve Claude doing it.
11. First production tests with **authorized, real, non-fictional** test conditions only (`deployment-plan.md`).

## 4. Decisions needed from you to proceed

| # | Decision | My recommendation |
|---|---|---|
| 1 | Supabase plan and whether to add PITR now | Pro now; PITR before the first real booking |
| 2 | Project region | Frankfurt |
| 3 | Domain name and who owns the registrar account | Your own account, never a shared login |
| 4 | Application ID (replace `com.example.thanawia`) | Reverse of your domain, for example `com.<yourdomain>.thanawia` |
| 5 | Whether development stays in the same Supabase organization | A separate organization or the free plan, so the production bill is predictable |
| 6 | iOS build route | Cloud macOS service, chosen when you are ready to publish |
| 7 | Support e-mail and policy pages (owner and counsel) | Needed for the stores |

## 5. Not built yet (small tasks once you approve)

* Error monitoring SDK (Sentry) in the apps and dashboards: not integrated; a separate dependency review is needed (`docs/decisions/dependencies.md`). **Not done in this phase** (it adds a third-party that receives crash data and needs a privacy disclosure).
* Invitation e-mails sent automatically (today the code is shown once to the inviter and passed on by hand): needs an Edge Function or the Auth mailer.
* Verified Android App Links and iOS Universal Links (need the domain).
