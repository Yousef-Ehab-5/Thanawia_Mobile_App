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
