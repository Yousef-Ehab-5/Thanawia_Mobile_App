# Manual verification checklist (single list of what only the owner can do)

Updated: 25 Nov 2026. Nothing below is claimed as passed. Tick a line only after you have run it and seen the result; send me the output of any line that fails. These items never block unrelated local development.

## A. Hosted Supabase checks (accounts, migrations 1 to 3)

| # | Check | Where | Expected | Result |
|---|---|---|---|---|
| T1 | Run `supabase/tests/accounts_test.sql` again (after migration 3) | SQL editor | notice "tests passed" | pending |
| T2 | Run `supabase/tests/accounts_hardening_test.sql` (never run) | SQL editor | notice "hardening tests passed" | pending |
| T3 | Run `supabase/checks/hosted_state_check.sql` (read-only) | SQL editor | every row `ok` (rows 100 and 101 are information) | pending |
| T4 | Open an account created **before** migration 3: User Metadata | Dashboard → Authentication → Users | no names, date of birth or study ids; `student_profiles` row still present | pending |
| T5 | In the app: sign out, sign in, change the area in Profile, restart the app | Emulator | still signed in; new area kept and visible in `student_profiles` | pending |
| T6 | In the app: sign in with a wrong password | Emulator | "Wrong email or password." | pending |

Checked by Claude on 25 Nov 2026 (read-only requests with the publishable key, not a replacement for T1 to T6): the reference tables return 3, 2, 3, 8 and 13 rows to an anonymous caller, and `student_profiles` is refused to an anonymous caller ("permission denied").

## A2. App checks that need a real account or a real email (hosted project, Android emulator or phone)

Run after D1 (redirect URL) and, for the last two rows, after M4. Build with `flutter run --dart-define-from-file=env/supabase.json`.

| # | Check | Expected | Result |
|---|---|---|---|
| A1 | Sign in, close the app completely, open it again | Still signed in (the session is read from the secure store) | pending |
| A2 | While signed in, look at the app's files (`adb shell run-as com.example.thanawia ls shared_prefs`) | No file containing a Supabase session (`sb-...-auth-token`) | pending |
| A3 | Sign in, then Forgot your password, use the link from the email **on the same phone** | The new-password screen opens; the app does not show Home until a new password is saved | pending |
| A4 | Open the same reset link a second time | "That link could not be used..." message | pending |
| A5 | With Confirm email still OFF: sign up with an address that already exists | Clear "already exists" message (development behaviour) | pending |
| A6 | After M4 only: Profile → Delete account, wrong password, then the right one | "That password is not right."; then the account is deleted and Sign in opens; signing in with it fails; the row is gone from `student_profiles` | pending |

Already seen by Claude on 25 Nov 2026 (Android emulator, hosted-mode build, no account used): the app starts with the secure-storage build, and a bogus `thanawia://auth-callback?code=...` link opened by the system reaches the app and shows "That link could not be used..." (screenshot `D:\Thanawia_reviewuth-completion-link-cannot-be-used.png`, outside the repository).

## B. Migrations for the authentication completion phase (applied only by you, in the SQL editor, one file at a time)

| # | File | When | Notes |
|---|---|---|---|
| M4 | `supabase/migrations/20261125000004_delete_my_account.sql` | After the app code that uses it is merged to your satisfaction | Adds `delete_my_account()`. Rollback: `supabase/rollbacks/20261125000004_rollback.sql`. Test: `supabase/tests/delete_account_test.sql` (rolled back by itself) |

## C. Dashboard settings (Supabase project; record the old value before changing)

| # | Setting | Value | Needed for |
|---|---|---|---|
| D1 | Authentication → URL Configuration → Redirect URLs | add `thanawia://auth-callback` | Confirmation and reset links in development |
| D2 | Authentication → Email templates | paste the files in `supabase/email-templates/` | Thanawia wording for confirmation and reset emails |
| D3 | Authentication → Sign In / Providers → Email → Minimum password length | 8 | Matches the app |
| D4 | Authentication → Attack Protection | CAPTCHA with Cloudflare Turnstile (needs your Turnstile site key and secret), leaked-password protection if the plan allows | Production |
| D5 | Authentication → Rate Limits | review sign-up, sign-in, token-refresh and email limits | Production |
| D6 | Authentication → Email → Confirm email | **keep OFF for development; turn ON only together with custom SMTP** (see E) | Production |

## D. Local test environment (decision A2)

| # | Action | Notes |
|---|---|---|
| L1 | Install WSL2 (`wsl --install` in an administrator PowerShell, then restart) | Not installed today |
| L2 | Install Docker Desktop (WSL2 backend) | Free for personal and small-company use; read the license terms |
| L3 | Install the Supabase CLI (release binary or a Windows package manager; not `npm install -g`) | Then `supabase start` in the project folder runs the local stack used by the integration tests (`docs/decisions/auth-completion-plan.md` §2) |

Until L1 to L3 are done, the Supabase integration tests are written and ready but are **skipped**, and the Demo implementation runs the same contract in `flutter test`.

## E. Production-only items (tracked here, not blocking development)

- Thanawia-owned **domain** (not bought by Claude); then Resend: add the domain, publish its DNS records, create a sending-only API key, enter the Resend SMTP details in Supabase → SMTP Settings, set the sender (for example `no-reply@<domain>`).
- Cloudflare Turnstile account: site key (public, goes into the app's git-ignored `env/supabase.json` as `TURNSTILE_SITE_KEY`) and secret key (only in the Supabase dashboard, never in the repository or the app).
- Verified **Android App Links** and **iOS Universal Links** on the domain (association files, release signing fingerprint, Associated Domains); iOS can only be confirmed in a cloud build.
- Legal review: parental consent and legal basis for minors (A6), minimum age (A5), data location (A7, the development project is in Frankfurt), privacy policy, retention.
- Support email, privacy-policy URL and account-deletion web page (A9): **you provide the real contact details**; none are invented.
- `INTERNET` permission, backup protection and encrypted storage are done in code; confirm on a physical Android phone before release.
