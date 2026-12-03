# Production deployment plan

Nothing here has been run. Each step needs the approvals named. **No public publication happens without your explicit approval.**

## 0. Pre-conditions (all must be true)

* You approved `provisioning-plan.md`; the project, domain, SMTP and Cloudflare accounts exist.
* Blockers 1 to 7 in `remaining-blockers.md` are closed or consciously accepted by you.
* Q1d to Q5 (your manual acceptance) are reported, or you accept proceeding without them.

## 1. Database

1. Apply migrations 1 to 36 **from the files, in order** (Supabase CLI or file upload). Record each version.
2. `supabase/checks/schema_fingerprint.sql` on production, compared with the development project's fingerprint for 1 to 35 and with the files for 36. Any difference is investigated before going on.
3. `supabase/production/01_mark_production.sql`, then `02_audit.sql` (first query returns no rows) and `04_reference_data_check.sql` (counts as listed).
4. `supabase/schedules/maintenance_cron.sql`.
5. Auth settings from `authentication-guide.md` §2.
6. `03_first_platform_owner.sql`, two-step verification, second owner.

## 2. Builds (on this computer, nothing uploaded)

```
powershell -File tool/build/build_release.ps1 -Environment production -Target dashboards
powershell -File tool/build/build_release.ps1 -Environment production -Target android-bundle
```

The script verifies `env/production.json` (production project, no development switch), builds, and scans for demo content and secret keys. Before publishing also check manually that no `service_role` JWT appears in `apps/*/build/web` (search the three folders for `service_role`: the SDK may contain the word as text; a **key** is a long `eyJ...` string).

## 3. Hosting the dashboards

Three static sites on Cloudflare Pages (suggested `center.`, `teacher.`, `admin.` subdomains), HTTPS automatic. Upload `apps/<name>/build/web` (direct upload, no build on their side, so the exact scanned files are what runs). Add each origin to the Supabase redirect allow-list. The Admin Dashboard should additionally be restricted at Cloudflare (Access, free tier, or an IP rule) if you want a second barrier: optional, your decision.

## 4. Mobile apps

1. Decide the application ID (blocker 8); change it in `android/app/build.gradle.kts`, the iOS bundle identifier and the verified-link files together.
2. Create the upload key (`keytool`) and `android/key.properties` yourself. Keep both outside Git, back up the keystore.
3. Play Console: create the app, fill the store listing, content rating and **Data safety** (from the privacy notice), upload the `.aab` to the **internal testing** track first.
4. iOS: a cloud macOS build, TestFlight, privacy nutrition label, camera is **not** requested by the student app (it only shows a QR); no notification permission is requested (in-app notifications only).
5. Staged rollout only after the pilot checks pass.

## 5. First production tests (real, non-fictional conditions; no fixtures inserted)

Run with real mailboxes you control and a real (consenting) center and teacher, or with your own entities marked as such and removed later through the dashboards with your approval:

1. Sign-up, confirmation, sign-in, reset, delete, with your own address.
2. Administrator flow with two-step verification; refused without it.
3. Create a center draft, invite its owner, activate, branch and class creation; the class is invisible to students while a draft.
4. Verify, publish; the student app (production build) shows exactly that center. Before that: the student app shows empty states with zero fictional content.
5. Registration and booking attempts show **"bookings are not open"** reasons (center without agreement; agreement without platform switch).
6. Cross-center isolation with two centers.
7. Account suspension and session revocation on a test account.
8. QR generation and confirmation **only once bookings are open for the pilot center** (`first-center-pilot-plan.md`).
9. The three dashboards on an empty project show empty states and zero analytics (screenshots for the report).
10. Network failure and expired session on each app show the error or sign-in screen, never fictional content.
11. A development account cannot sign in to production.

## 6. Rollback

See `backup-recovery-plan.md`: dashboards re-deploy the previous Cloudflare deployment; apps halt rollout; the database is fixed forward.
