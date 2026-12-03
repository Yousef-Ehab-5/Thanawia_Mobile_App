# Backup and recovery plan (production)

Applies once the production project exists. Nothing is configured today.

## What is protected and how

| Asset | Where | Protection | Recovery |
|---|---|---|---|
| Database (all business data, auth users, roles) | Supabase project | Daily backups (plan); **Point-in-Time Recovery** (add-on, 7 days) before real bookings | Restore from the dashboard to a point in time. A restore replaces the project's database: do it only with the owner present |
| Storage (listing photos) | Supabase Storage | Not in database backups | Keep the originals of every logo and photo with the center's onboarding file; re-upload through the dashboard |
| Migrations and functions | Git (`supabase/migrations`) | Version control; hosted schema compared with the files | Rebuild a clean project: apply 1 to 36 from the files |
| QR signing key (`ticket_keys`) | Inside the database | Included in database backups | Never exported; if the project is rebuilt from migrations, a new key is generated and old tickets simply stop working (students open the ticket again) |
| Secrets (SMTP key, Turnstile secret, upload keystore, `key.properties`, database password) | Your password manager | **Outside the repository**; keystore copied to a second secure place | Losing the Android upload key: request a reset from Google Play (App signing) |
| Dashboards and apps | Git; build artifacts are reproducible | `tool/build/build_release.ps1` | Rebuild from the tagged commit |
| Domain and DNS | Registrar, Cloudflare | Two-step verification on both accounts; auto-renew | |

## Restore drill (before the first real booking; about an hour)

1. In a **scratch** Supabase project (never production), restore a backup of the production project (or a PITR point) following the Supabase documentation.
2. Run `supabase/checks/schema_fingerprint.sql` on both and compare; run `02_audit.sql` and sign in to the Admin Dashboard pointing at the scratch project.
3. Record the time it took and any step that was unclear. Delete the scratch project afterwards (with your approval).

## Incident response (first hour)

| Incident | First action | Then |
|---|---|---|
| Wrong data seen by the wrong person | **Suspend** the affected center or teacher account in the Admin Dashboard (instant; audited); close bookings for the class | Find the cause in the audit log; fix by migration; tell affected users as the privacy notice says |
| A leaked key | If a **secret** key: rotate it in Supabase immediately. The publishable key is public by design; rotate it only if abused | Rotate SMTP and Turnstile secrets if they were exposed |
| A bad migration | Do not run more migrations; assess in a scratch copy; restore with PITR only if data was damaged | Fix forward with a new migration |
| E-mail not delivered | Check Resend's dashboard and DNS records; the dashboards show invitation codes once, so staff can be onboarded by hand | |
| Real bookings must stop | The platform switch `real_bookings_enabled` is turned off (a reviewed single statement, the same one that turned it on; `first-center-pilot-plan.md`) and/or the center is suspended | Existing confirmed bookings stay visible |
| Release problem | Dashboards: re-deploy the previous build (Cloudflare Pages keeps previous deployments); apps: halt the staged rollout in the store console and publish a fixed build; the server stays compatible with the previous app version for one release | |

## Release rollback rule

A migration that a released app depends on is never dropped in the same release; columns and functions are added first, apps move over, removal comes a release later.

## 3. Is "daily backups only, no PITR" acceptable at the start? (Phase 9 assessment)

**For a closed pilot, yes, with these conditions; the decision and the triggers are yours.**

| Question | Answer |
|---|---|
| Worst-case data loss (RPO) | Up to about **24 hours** of changes since the last daily backup (Supabase restores "the closest available backup before the desired point"; daily backups are kept 7 days). With PITR the documented worst case is two minutes |
| Recovery time | The project is inaccessible during a restore; the duration grows with database size (a small pilot database: short, but **measure it in the drill**) |
| What would actually be lost | New registrations, booking requests and decisions, attendance and cash receipts recorded since the backup |
| Can the pilot re-create it? | Registrations and requests: students resubmit. Attendance: centers know who came; Check-in can be redone. **Cash receipts: only if the center keeps its own paper or spreadsheet cash book for the pilot**, which the partnership agreement and the pilot briefing must require (the app is not the only record of money) |
| Mitigation inside the app | Receipts and attendance are append-only with an audit trail; a restore never loses older history |
| Extra safety that costs nothing | A **weekly off-site logical copy** (below), encrypted, kept by you |

### Weekly off-site copy (you, 5 minutes)

```powershell
cd D:\Thanawia_app
npx supabase@latest db dump --remote --data-only --use-copy -f D:\secure\thanawia-data-YYYY-MM-DD.sql
```

The file contains **personal data of students and minors**: keep it only on an encrypted disk or in an encrypted archive, never in the repository or a shared folder, and delete copies older than the retention you choose (`privacy-retention-decisions.md`). The schema comes from the migrations in Git, so a data-only copy is enough. (`--remote` uses the linked production project; check `npx supabase@latest db dump --help` if a flag differs in your version.)

### Triggers to buy PITR (about $100 a month; it replaces daily backups)

Any one of: a second center beyond the first pilot center; the first week in which the pilot's cash receipts could not be re-created from the center's own book; real-booking volume at which a day of lost requests is unacceptable; a restore drill that takes longer than you can tolerate; or any incident in which a day's loss would have mattered. Decide at the end of the pilot review at the latest.

