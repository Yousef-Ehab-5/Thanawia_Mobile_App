# Production provisioning runbook (Phase 9)

For you, the owner. **Nothing in this runbook has been executed.** Every step that spends money, creates a hosted resource or publishes something needs your explicit "go" in this conversation first, and I verify after each step before the next one. Dashboard menu names change from time to time: if a screen does not match what is written here, **stop and tell me** instead of guessing.

Companion documents: `cost-breakdown.md` (what you are approving), `identifiers.md`, `migration-review.md`, `resolution-plans.md`, `authentication-guide.md`, `deployment-plan.md`, `backup-recovery-plan.md`.

## Order of execution

The numbering follows your list; the **order to run it in** is different because some steps depend on others:

`A` decisions → `1` project → `2` billing → `3` migrations → `4` reference data → `10` storage and security → `8` e-mail → `9` links → `5` production mode → `6` owner → `7` MFA → `16` clean-database check → `11` env files → `12` dashboards + `15` domain → `13` Android → `14` iOS.

Each step ends with **Verify** (what I check or what you show me) and **Stop if** (a result that means: do not continue).

## A. Decisions and accounts before step 1 (you)

| # | You provide | Notes |
|---|---|---|
| A1 | **The domain** (see `identifiers.md`: `thanawia.com` is registered to someone else; you must confirm it is yours or choose another) | Needed from step 8 on. Buy it only after you approve `cost-breakdown.md` |
| A2 | A **password manager** entry set (database password, Resend key, Cloudflare, Apple, Google, keystore) | Nothing below goes in the repository or in chat |
| A3 | Two-step verification turned on for **your** Supabase, Cloudflare, domain registrar, Resend, Apple and Google accounts | Before creating anything |
| A4 | The business facts you will need: support e-mail address, company/owner name for the store listings | Not invented by me |
| A5 | Confirm the **reference data** in `migration-review.md` §3 (areas, subjects, tracks, academic years): it was a draft | Changes are made later in the Admin Dashboard, not by SQL |

## 1. Create the production Supabase project (you)

1. In the Supabase dashboard create a **new organization** named for the business (suggested `Thanawia Production`). Keeping production alone in its own organization keeps the bill predictable and keeps development accounts, members and billing separate (`cost-breakdown.md` §2). Do not move or touch the existing development project.
2. Set the organization's plan to **Pro** (step 2).
3. In that organization choose **New project**:
   * name `thanawia-production`;
   * database password: generate a long random one in your password manager; do not reuse any other;
   * region **Central EU (Frankfurt)** (nearest to Egypt among Supabase's regions; none is in the Middle East; **the region cannot be changed later**);
   * compute: the default (Micro, covered by the Pro credit);
   * leave every other option at its default and write down any option you change.
4. When it is ready, copy only these two non-secret values to me (here or in a file named `private/production_ids.txt`, which is git-ignored): the **project reference** (20 lowercase letters in the URL) and the **project URL** `https://<ref>.supabase.co`. Also the **publishable key** (Settings → API Keys). Never the secret/service-role key.

**Verify (me):** the reference is not `aqrbdpgqtdbzohkoyzbb` (development), the URL matches the reference, `dart run tool/build/verify_env_file.dart` accepts the file I prepare in step 11. **Stop if** the project is in another region, or created inside the development organization.

## 2. Billing and region (you)

1. Organization → Billing → change plan to **Pro**. Add the payment card and a billing e-mail.
2. Leave the **Spend Cap on** (the default on Pro): usage beyond the plan is blocked instead of billed. (Paid add-ons such as PITR are not covered by the cap.)
3. Do **not** enable the PITR add-on. On the project, Database → Backups: confirm **daily backups, 7 days** are listed. Enabling PITR later replaces daily backups (Supabase documentation), so turn it on only after the pilot review (`backup-recovery-plan.md`).
4. Set usage and billing alerts if offered.

**Verify (you show me a screenshot of Billing and Backups, with the card hidden).** **Stop if** the project shows a free plan or no backups listed.

## 3. Apply migrations 1 to 36 (me with you; from the files, never pasted)

Why not the SQL editor or the connector: pasted SQL has already corrupted Arabic text once (finding 56), and the connector has declined migrations before. The CLI reads the exact files.

Prerequisites on your computer: Node (already installed: `npx` works). The CLI version I checked is 3.5.0 (`npx supabase@latest --version`); note it **targets the local database by default**, so every remote command below carries `--remote`.

```powershell
cd D:\Thanawia_app
npx supabase@latest login                      # opens the browser; you sign in
npx supabase@latest link --project-ref <PRODUCTION-REF>   # asks for the database password
npx supabase@latest db push --remote --dry-run # PRINTS the pending migrations; applies nothing
```

**Check the dry run:** it must list **36 migrations**, from `20261124000001_accounts` to `20261203000036_environment_separation`, in that order. Do not use `--include-seed` (there is no seed in `supabase/config.toml`, and none must run) and **never run `supabase config push`** from this repository: `supabase/config.toml` holds *development* auth settings (confirmation off, a development redirect).

```powershell
npx supabase@latest db push --remote           # applies all 36, in one run, from the files
npx supabase@latest migration list --remote    # 36 rows, local and remote columns equal
```

If the direct database address is unreachable from your network (it is IPv6 only), the `link` step falls back to the pooler automatically; if it does not, tell me the exact error.

**Verify (me):** run `supabase/checks/schema_fingerprint.sql` on the new project and compare it with the same fingerprint from a clean local replay (`python supabase/local-postgres/run_sql.py reset`, then the same script). The `public` schema objects (tables, columns, functions, policies, triggers, grants) must be identical; I explain any difference before going on. Also check the two buckets exist. **Stop if** any migration fails (do not re-run pieces by hand: send me the message), or the fingerprints differ.

## 4. Reference data only (verification; nothing to insert)

The migrations create reference data and nothing else (reviewed in `migration-review.md`; proof: a clean local database built from migrations 1 to 36 holds exactly the reference rows and no centers, teachers, classes, bookings, accounts, receipts or notifications). Run `supabase/production/04_reference_data_check.sql` in the SQL editor and send me the result.

**Expected:** areas 3, education_systems 2, grades 3, academic_tracks 8, track_options 13, subjects 6, track_subjects 22, academic_years 2, `real_bookings_enabled = false`. **Stop if** any business table has a row.

## 10. Storage and security policies (you configure, I verify)

1. Storage: two public buckets exist, `center-photos` and `teacher-photos`, 2 MB limit, JPEG/PNG/WebP only (created by migration 5). Do not create others.
2. Authentication → Sign In / Providers: **Email** on; **anonymous sign-ins off**; every other provider off.
3. Authentication → **CAPTCHA protection: leave OFF for the pilot start** (finding 83 in `security-review.md`: only the student app can send a Turnstile token; the three dashboards cannot, so enabling it would lock out centers, teachers and administrators). Decide later, with usage data, whether to build Turnstile into the dashboards.
4. Settings → Data API: exposed schemas `public` and `graphql_public` (the default). No other.
5. Run the project's **Security Advisor** and **Performance Advisor** and send me the list. Expected: the same classes of finding as on development (`security-review.md` §2) and **no** "RLS disabled" error.
6. Optional second barrier for administrators: Cloudflare Access in front of `admin.<domain>` (decision in step 15).

**Verify (me):** the advisors, and `select tablename from pg_tables where schemaname='public' and not rowsecurity` returns no rows.

## 8. Production e-mail (you, with Resend)

1. Create a Resend account with two-step verification. Plan: **Free** (3,000 e-mails a month, **100 a day**, 3 domains). Note the daily cap: about 100 sign-up, reset or invitation e-mails a day. Move to Pro ($20 a month) the day you approach it.
2. Add a **sending subdomain** such as `mail.<your-domain>` (keeps the main domain's reputation separate). Resend shows DNS records (SPF, DKIM and a return-path record). Add them in Cloudflare DNS as **DNS only** (grey cloud). Wait until Resend says **Verified**.
3. Create an API key with **sending access only** for that domain. Store it in the password manager.
4. Supabase → Authentication → Emails → **SMTP settings** → enable custom SMTP: host `smtp.resend.com`, port `587`, username `resend`, password = the API key, sender `no-reply@mail.<your-domain>`, sender name `Thanawia`. (If port 587 is refused, Resend documents 465 as an alternative.)
5. Authentication → Rate limits: the custom-SMTP default is **30 e-mails an hour**; raise it to a figure at or below your Resend daily cap divided by the hours you expect (for example 60) and no higher.
6. Authentication → Emails → Templates: paste `supabase/email-templates/confirm_signup.html` into **Confirm signup** and `recovery.html` into **Reset password**; leave Magic link, Invite, Change e-mail and Reauthentication at their defaults (the apps do not use them). Review the subject lines in English.
7. Turn **Confirm email ON** (Authentication → Sign In / Providers → Email).
8. Send a real confirmation to a mailbox you control and check the headers show SPF and DKIM **pass**.

**Verify (you + me):** sign-up on a real mailbox with the *student app* is the end-to-end test, done in step 16 after the apps exist; here, use the Supabase dashboard's "Send test e-mail" or a password-reset of your own account. **Stop if** mail lands in spam or authentication fails: fix DNS first.

## 9. Confirmation and recovery links (you)

1. Authentication → URL Configuration:
   * **Site URL:** `https://center.<your-domain>` (any one real HTTPS origin; never localhost).
   * **Redirect URLs (allow-list), exactly:** `thanawia://auth-callback` (the student app's development-style link, kept until verified App Links and Universal Links exist), `https://center.<your-domain>/**`, `https://teacher.<your-domain>/**`, `https://admin.<your-domain>/**`. **Remove every localhost entry.**
2. Why these: the student app returns through `thanawia://auth-callback`; each dashboard returns to **its own address** (it reads the page address when asking for a reset).
3. Known limit: a phone with both the development app and the production app installed asks which one to open for `thanawia://auth-callback`. Install only one at a time, or wait for verified links (a later step that needs the domain; not in this runbook).

**Verify:** password-reset a real test mailbox from each dashboard once they are deployed (step 12) and from the student app (step 16).

## 5. Activate production mode (irreversible; after steps 3, 4, 10, 8, 9)

This is the step that makes the database itself refuse demo content. It **cannot be undone** (migration 36 forbids going back) and **fails by design if any demo row exists**.

1. In the SQL editor run `supabase/production/02_audit.sql`, first query. **Expected: exactly one row**, `environment_not_production`. Anything else: stop.
2. Run `supabase/production/01_mark_production.sql`.
3. Run `02_audit.sql` again. **Expected: no rows.**

I have run steps 1 to 3 on a throw-away local database built from migrations 1 to 36 (promotion accepted, audit empty, bookings closed): this is the expected behaviour.

**Stop if** step 1 shows anything else, or this is the development project (check the project name in the dashboard header before pressing Run).

## 6. Provision your platform-owner account (you)

No password, e-mail address or token is in any file I prepared; you create the account and the grant.

1. In the Supabase dashboard: Authentication → Users → **Add user**: your own real mailbox, a strong password only you know, tick **Auto confirm user** (for this one account only, because you are logged in as the project owner). Not a student account, not a shared mailbox, not the address of any development account.
2. SQL editor: open `supabase/production/03_first_platform_owner.sql`, replace `REPLACE-WITH-THE-OWNERS-OWN-ADDRESS` with your address inside the quotes, run it. **Expected:** one row in each of the two results.
3. If it returns no row: the address is wrong, unconfirmed, on a test domain, or an administrator already exists. Do not work around it; tell me.

**Verify (me):** `select count(*) from public.role_grants where role='thanawia_admin'` is 1, level `owner`, and the audit log has one `bootstrap` entry.

## 7. Administrator two-step verification (you)

1. Authentication → Sign In / Providers → **Multi-Factor**: confirm **TOTP** enrollment and verification are enabled (they are by default).
2. Open the Admin Dashboard (after step 12; for a first test, the local build against production is not allowed, so wait) and sign in. It shows the enrollment screen: scan the QR with an authenticator app, enter the code.
3. **Enroll a second factor on a second device immediately** and keep its recovery details outside the phone.
4. In the dashboard invite a **second platform owner** (a person you trust); they repeat steps 6.1 to 7.3 for their own account. Two owners means no single lost phone can lock the platform (`authentication-guide.md` §3).
5. Check: a session without the code sees "two-step verification required" and nothing else.

## 16. Verify the database contains no fictional content (me, with you running one query)

Run on production and send me the output: `02_audit.sql` (both queries). **Expected:** the first query returns no rows; the second shows only the counts that real activity explains (accounts for you and the second owner, two grants, one audit entry; no centers, teachers, classes, bookings, registrations, attendance, receipts). Then, with real mailboxes you control: a student sign-up in the production app build (step 13 `.aab` is for the store; use the release APK from `build_release.ps1 -Environment production -Target android-apk` on your phone for this test) and the checks in `deployment-plan.md` §5. **Stop if** any fictional row, any test-domain account, or any figure you cannot explain.

## 11. Production environment files (you create; I verify)

1. Copy `env/production.example.json` to `env/production.json` (git-ignored) and fill in: `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, `SUPABASE_PROJECT_REF` (all from step 1). **Remove the `TURNSTILE_SITE_KEY` line** while CAPTCHA is off. Keep `BOOKING_SOURCE` as `server`, `APP_ENV` as `production`.
2. Run `dart run tool/build/verify_env_file.dart env/production.json`. **Expected:** "OK ... valid production configuration". It refuses the development project, a missing reference, a development switch, or a release file without `APP_ENV`.
3. The development file stays `env/development.json`; the two are never mixed (`environment-architecture.md`).

## 12. Build and host the three dashboards (me builds; you create the hosting)

1. `powershell -File tool/build/build_release.ps1 -Environment production -Target dashboards`: verifies the file, builds the three web apps, scans each for demo content and secret keys (about 3 x 2.5 minutes).
2. **Compatibility with Cloudflare Pages Free, verified against Cloudflare's documentation (3 Dec 2026) and the real build output:** each dashboard is 45 to 47 files, 44 MB, no file above 20 MB (limits: 20,000 files per site, 25 MiB per file); Flutter web is a single-page app and Pages **falls back to `index.html` automatically** when there is no top-level `404.html` (do not add one); `apps/<name>/deploy/_headers` (security headers; the Center Dashboard allows its own camera for check-in, the others forbid it) is copied into `build/web` by `build_release.ps1` (Flutter's web build itself skips files whose name starts with an underscore: found and fixed 3 Dec 2026); custom domains per project and the number of projects are far above what is needed (3). Not stated in the documentation: whether Direct Upload deployments count against the 500-builds-a-month limit; with three sites and occasional releases it does not matter.
3. You create three Pages projects by **Direct Upload** (Workers & Pages → Create → Pages → Upload assets) named `thanawia-center`, `thanawia-teacher`, `thanawia-admin`, and upload the three `apps/<name>_dashboard/build/web` folders. (Or `npx wrangler pages deploy <folder> --project-name <name>` after `npx wrangler login`.) Uploading is publishing: **I will not do it; you do it, after approving**, or tell me in writing to do it.
4. Attach the custom domains (step 15). Add each final address to the Supabase redirect list (step 9).
5. Not yet written: a Content-Security-Policy (needs testing against the real build; `_headers` explains). Not a blocker for a closed pilot.

**Verify:** each site loads over HTTPS, shows sign-in, reloading a deep link such as `/schedule` still loads the app, the Center Dashboard's Check-in can open the camera on the real address.

## 15. Domain and HTTPS (you)

1. Decide the domain (A1). Register it at a registrar you control (or Cloudflare Registrar, which is at-cost; I have not verified its price for your extension).
2. Add the domain to Cloudflare (free plan); at the registrar set the nameservers Cloudflare gives you. Enable **DNSSEC** if the registrar supports it.
3. Pages → each project → Custom domains: `center.<domain>`, `teacher.<domain>`, `admin.<domain>`. Cloudflare creates the DNS records and the certificate (HTTPS is automatic).
4. SSL/TLS mode **Full (strict)**; turn on **Always Use HTTPS**. (HSTS later, after everything works.)
5. Resend DNS records stay **DNS only**.

## 13. Android App Bundle (you create the key; I build)

1. Create the upload key **once**, outside the repository, and back it up in two places:
   ```powershell
   keytool -genkeypair -v -keystore D:\secure\thanawia-upload.jks -alias thanawia-upload -keyalg RSA -keysize 2048 -validity 10000
   ```
   (the keystore password and key password go in your password manager).
2. Create `android\key.properties` (git-ignored) with `storePassword`, `keyPassword`, `keyAlias=thanawia-upload`, `storeFile=D:/secure/thanawia-upload.jks`.
3. `powershell -File tool/build/build_release.ps1 -Environment production -Target android-bundle` builds `build/app/outputs/bundle/release/app-release.aab` for `com.thanawia.app`.
4. Google Play Console (pay the one-time fee, **after** approving `cost-breakdown.md`): create the app with package name `com.thanawia.app` (**permanent once uploaded**), enrol in Play App Signing (default), upload the `.aab` to **Internal testing**, complete Data safety from the privacy notice and the content rating. Nothing goes to production or open testing without your approval.
5. Verify the identity on the built bundle/APK: `aapt2 dump badging` shows `package: name='com.thanawia.app'` (I checked the debug build: `com.thanawia.app.dev`, label "Thanawia Dev").

## 14. iOS release builds (you, with a cloud Mac)

I cannot build or verify iOS here (no Mac); the project is configured, and **the first cloud build is the first verification**.

1. Enrol in the Apple Developer Program ($99 a year; an organization needs a D-U-N-S number, an individual does not).
2. In Certificates, Identifiers & Profiles register the App ID `com.thanawia.app` (explicit, not wildcard). Later, if you add verified links, add Associated Domains.
3. App Store Connect: create the app record with bundle ID `com.thanawia.app`; create an **App Store Connect API key** for the build service.
4. Cloud macOS build: Codemagic's documentation lists 500 free macOS (M2) minutes a month for a personal account and $0.095 a minute after that. A build takes roughly 15 to 30 minutes (my estimate, not measured). Configure: Flutter 3.44.6, `flutter pub get`, `flutter build ipa --release --dart-define=APP_ENV=production --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=... --dart-define=SUPABASE_PROJECT_REF=... --dart-define=BOOKING_SOURCE=server` with the values held as the service's encrypted variables (not in the repository), automatic signing with the API key, upload to TestFlight. I can write the exact `codemagic.yaml` once you choose the service.
5. Identity already set in the project: bundle ID `com.thanawia.app` for Release and Profile, `com.thanawia.app.dev` and the name "Thanawia Dev" for Debug (`ios/Flutter/*.xcconfig`).
6. App Store privacy answers and the export-compliance question (the app only uses HTTPS) are **your declarations**: I will not tick them for you.
7. Real iPhone testing through TestFlight is required before submission.

## After the last step

I update `docs/manual-verification-checklist.md` (section S) with what was actually run and seen, and `remaining-blockers.md`. **Real bookings stay disabled** until the pilot plan's conditions are all met and you approve in writing (`first-center-pilot-plan.md`).
