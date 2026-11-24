# Accounts: security and reliability review

| | |
|---|---|
| Date | 24 Nov 2026 |
| Scope | Sign in, Create account, Sign out, the student's profile, the Supabase migrations and the Flutter integration (`lib/data/auth`, `lib/data/profile/account_profile_repository.dart`, `lib/features/auth`, `lib/routing/app_router.dart`, `lib/bootstrap.dart`, `supabase/`) |
| Reviewer | Claude (self-review; not an independent audit) |
| Verified against a real server | **Only what the owner reported.** 24 Nov: the app connects, an account appears in Authentication → Users, `accounts_test.sql` passed after the grant fix. 25 Nov: migrations `…000002` and `…000003` were applied ("Success. No rows returned"); an account created through the real app afterwards has its profile row and cleaned metadata. **Not yet reported:** the re-run of `accounts_test.sql`, `accounts_hardening_test.sql`, `checks/hosted_state_check.sql`, and the metadata of an account created before `…000003` (see `supabase/README.md`, tests T1 to T6). |
| Updated | 25 Nov 2026 (statuses of findings 2 and 3; findings 17 and 18 added) |

## What is sound

- **Passwords** never touch the app's own storage or the profile table; they go to Supabase Auth, which hashes them. The app does not log them, and the sign-in message is the same for a wrong email and a wrong password.
- **Keys:** only the publishable key is in the app, read from a git-ignored file (`/env/*.json`, confirmed with `git check-ignore`). No secret key appears in the repository.
- **Row Level Security** is on every table. A student reads only their own profile, changes only area, system, grade and branch (column-level grant), and cannot insert or delete (the profile is created by the trigger and removed with the account). The database tests check this.
- **The database enforces the rules** the app also checks: age 10 to 30, name length, and that the branch belongs to the system and grade. A modified app cannot bypass them.
- **No account without a profile:** the profile is created by a trigger in the same transaction as the account, so a bad sign-up fails as a whole.
- **Double taps** cannot submit twice (the screens ignore a second press while one is in flight).
- **Offline and server errors** come back as typed failures, never as a crash; each refusal has its own message.

## Findings

| # | Finding | Severity | Status |
|---|---|---|---|
| 1 | The first migration granted no SELECT privilege on the reference tables, so a study-details update failed in the validation trigger | Functional bug (found by the database tests) | **Fixed** in `…000002_reference_table_grants.sql` (applied by hand for `track_options`; the file records it and covers the other four) |
| 2 | The names, date of birth and study choices sent with the sign-up are kept in `auth.users.raw_user_meta_data`. That metadata is copied into every access token the phone sends, and the student can edit it. A child's date of birth in a token is more exposure than needed | Privacy, medium | **Applied 25 Nov 2026** (`…000003_account_hardening.sql`: removes them once the profile exists, and from existing accounts that have a profile row; one transaction; rollback in `supabase/rollbacks/`). **Verified by the owner for one new account** (profile present, targeted metadata cleaned). Not yet reported: `accounts_hardening_test.sql` (T2) and an older account (T4). Known limit: the token issued by the sign-up request itself keeps them until refreshed (about an hour) |
| 3 | The two trigger functions (one `SECURITY DEFINER`) were executable by `anon` and `authenticated` by default | Hygiene, low (trigger functions cannot be called directly) | **Applied 25 Nov 2026** (revoked in `…000003`). Still to confirm: that students can still update their profile afterwards (T2, T5) |
| 4 | A session that began outside the app's own sign-in (for example by opening the email confirmation link) was never loaded: the app would stay on Sign in | Reliability | **Fixed** in `SupabaseAuthRepository` (the `signedIn` event is adopted when no account is loaded and no sign-in is running) |
| 5 | If the session was created but the profile could not be read (offline, or a missing row), the app held a session it could not show | Reliability | **Fixed:** the session is dropped and a failure returned, so the student signs in again |
| 6 | The simulated registrations and bookings are one global in-memory world, so a second account on the same phone would see the first account's | Privacy (demo only) | **Fixed:** the world resets when the account changes (`bootstrap.dart`). Not covered by a test, because the wiring is in the composition root |
| 7 | A failed sign-out was silent; the student stayed signed in without a message | Reliability, low | **Fixed:** Profile shows a message |
| 8 | Sign-up says "an account with this email already exists", which tells anyone who tries that the email has an account (account enumeration) | Privacy, low | **Accepted for now** (it is the usual trade for a clear message). Sign-in does not reveal it. Revisit with the legal review of the sign-up flow |
| 9 | The session (including the refresh token) is saved by `supabase_flutter` in `shared_preferences`, which is not encrypted. On a rooted phone another app or person can read it | Security, medium | **Open.** The fix is encrypted storage (`flutter_secure_storage`, a new dependency that needs approval) plugged into Supabase's `localStorage` option. Do before release |
| 10 | Deep links are not handled, so password reset and email confirmation links open a web page instead of the app, and the project's Site URL is the default | Functional gap | **Open** (B7 later); confirmation must stay off for real users until done |
| 11 | No account deletion, which Google Play and the App Store require | Compliance | **Open** (needs a server function; B7 later) |
| 12 | The release `AndroidManifest.xml` has no `INTERNET` permission (the Flutter template adds it only for debug), so a release build could not reach Supabase | Release blocker | **Open** by design: release builds are blocked until the catalog is real; check in Phase 11 |
| 13 | No brute-force or bot protection beyond Supabase's default rate limits | Security, medium | **Open, owner action:** turn on *Authentication → Attack Protection* (CAPTCHA, leaked-password check) before real users |
| 14 | The date of birth and names belong to minors (most students are under 18). Egypt's personal-data protection law and the stores' children's-data rules apply | Legal | **Open, owner action:** legal review of what is collected, parental consent and the privacy policy before launch |
| 15 | If the profile cannot be read at start-up (offline), the app shows Sign in although a valid session is saved | Reliability, low | **Accepted:** signing in again works; a cached profile would fix it later |
| 16 | The Supabase repository cannot be run in tests without a server, so it has no automated tests; the same contract is tested on the in-memory implementation | Test gap | **Open:** run the contract suite against a Supabase test project (B7), and a manual run covered the happy path |
| 17 | The main Android manifest does not set `android:allowBackup`, so it defaults to **true**: Android Auto Backup may copy the app's `shared_preferences` file, which holds the sign-in session (finding 9), to the student's Google account and restore it on another phone | Security, medium | **Open.** Part of the encrypted-storage step (`allowBackup="false"` or explicit backup rules, with the secure-storage keys excluded). Found 25 Nov 2026 while reading the manifest |
| 18 | `env/example.json`, which is **meant to be committed**, had been filled with the real project URL and publishable key. It was never committed (git history was searched), but one `git add env` would have published it to a public repository | Secret hygiene, medium | **Fixed 25 Nov 2026:** the file holds placeholders again. The real values exist only in `env/supabase.json` (git-ignored). The publishable key is designed to be public, but it must not be published before attack protection is on. No key rotation is needed because it was never committed or pushed |

## Before real users (checklist)

1. ~~Run `…000003`~~ (applied 25 Nov 2026). Still to run and report: both SQL test files, the hosted state check, and the metadata of an older account (T1 to T4).
2. Turn on Attack Protection; set minimum password length 8; decide *Confirm email* (on, with deep links).
3. Encrypted session storage (finding 9) and deep links (finding 10).
4. Account deletion (finding 11) and the `INTERNET` permission check (finding 12).
5. Legal review (finding 14).
6. Rotate the publishable and secret keys if either was ever shared in a chat, screenshot or commit.
