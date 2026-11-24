# Authentication completion phase: implementation plan

| | |
|---|---|
| Date | 25 Nov 2026 (revised the same day after the owner's reply) |
| Status | **APPROVED FOR IMPLEMENTATION (owner, 25 Nov 2026), under the autonomous-delivery rules now in `CLAUDE.md`.** Decisions A1 to A9 were answered in the owner's message of 25 Nov 2026 (table in §2 shows the original wording; where it differs, **that message and the commit log win**: A3 = Cloudflare Turnstile, A5 = keep the development age limit pending legal review, A6 = deferred to legal review with a design that can accommodate it, A7 = Frankfurt for development, A9 = prepare requirements, invent no contact details). Pending hosted tests (T1 to T6) are in `docs/manual-verification-checklist.md` and do not block unrelated work. The migration for account deletion is numbered `20261125000004` (not `20261124000004`) |
| Follows | Accounts first slice (sign up, sign in, profile in Supabase), `docs/decisions/accounts-security-review.md` |
| Scope (owner, 25 Nov 2026) | Encrypted session storage · password-reset deep links · email-confirmation deep links · secure account deletion · Android `INTERNET` permission · automated Supabase integration tests · email-enumeration protection · attack protection and rate limiting · privacy and data protection for minors · production authentication readiness |
| Not in scope | Teachers, centers, bookings and payments on the backend (B7 and later); push notifications; parent-managed accounts; social sign-in; new UI beyond the screens named here. The four-interface roadmap is in `docs/decisions/ecosystem-roadmap.md` (proposal) |
| Standing rules | Preserve the architecture (ADR-001), the approved UI and navigation, and the security model. No push, deploy, `docs/documents/` change, re-run of an applied migration or key exposure without explicit approval. **Email confirmation stays off for development only** and must be implemented, tested and **enabled before any real user**. **No real student is onboarded** until email verification, privacy and security requirements are met |

## 0. Implementation status (25 Nov 2026, local branch `prototype-and-accounts`)

| Step | Status | Evidence actually obtained |
|---|---|---|
| S1 manifest: `INTERNET`, backup off | Done | 6 policy tests passed |
| S2 test stack and contract tests | **Partly:** contract suite passes on the Demo implementation; Supabase-tagged tests and `config.toml` written, **skipped** (no Docker, WSL2 or CLI on this machine) | 16 tests skipped with the reason shown; never run against a server |
| S3 encrypted session storage | Done in code; app starts on the emulator with it | 14 unit tests passed; emulator launch. **Not yet confirmed with a real signed-in session**; iOS unverified |
| S4 confirmation link, resend, neutral sign-up | Done in code and widget tests | Widget and contract tests passed; a bogus link on the emulator shows the failure message. **Real email end to end not run** |
| S5 password-reset link and new-password screen | Done in code and widget tests | Widget tests passed; **real reset email not run** |
| S6 enumeration protection | Done in the app and the Demo contract | Server answer unverified |
| S7 account deletion | Done in the app; migration `20261125000004` written, **not applied**; SQL test written, **not run** | Demo contract and widget tests passed |
| S8 attack protection | Prepared: CAPTCHA seam, `captcha_failed` mapping, local limits in `config.toml`. Turnstile widget and dashboard settings **not done** (need the owner's Cloudflare account and dashboard) | 1 unit test passed |
| S9 privacy for minors | Requirements in §9; the written policy documents are **not done** (legal review needed) | none |
| S10 verified App Links / Universal Links | **Not started** (needs the Thanawia domain) | none |
| S11 production readiness | **Not started** | none |

## 1. Prerequisites (before step S1 starts)

1. The owner reports the results of acceptance tests **T1 to T6** (`supabase/README.md`). None is claimed as passing until reported.
2. The current work is committed on the branch `prototype-and-accounts` (three local commits, approved by the owner on 25 Nov 2026; not pushed). Every step then starts from that commit.
3. The owner explicitly approves this finalized plan and answers the open decisions in §2. Each new tool or package is approved again at the start of its step.

## 2. Decisions A1 to A9: status after the owner's reply of 25 Nov 2026

| ID | Decision | Options | Recommendation | Consequence | Status |
|---|---|---|---|---|---|
| **A1** | **Deep-link style** | (a) Custom scheme `thanawia://auth-callback`. (b) Verified https links: Android App Links and iOS Universal Links on our own domain | (a) for development, **(b) required before public release** | (a) works at once; another Android app could register the same scheme, but sign-in uses PKCE, so a hijacker gets a code it cannot exchange without the secret verifier on the student's phone. (b) needs the Thanawia domain (A4), a hosted `assetlinks.json` and `apple-app-site-association`, the Android `autoVerify` intent filter and the iOS Associated Domains entitlement. iOS can only be verified in a cloud build (no Mac) | **DECIDED (owner): (a) now, (b) before public release** (new step S10) |
| **A2** | **Test environment** | (a) Local Supabase stack: Supabase CLI plus Docker Desktop. (b) A second hosted Supabase project used only for tests | (a), if the machine can run it | (a) is isolated, resettable, replays the migrations from an empty database and has a local mailbox for confirmation and reset emails. (b) needs no Docker but has shared state and real email limits | **PREFERENCE (owner): (a); evaluate this Windows machine first, (b) if impractical.** Evaluation below; **final choice made at the start of S2** |
| **A3** | **CAPTCHA** on sign-up, sign-in and reset | Cloudflare Turnstile; hCaptcha; none before launch | Turnstile or hCaptcha, decided before real users; server-side rate limits first | Needs a package, a provider account and a verified entry in `dependencies.md`; without it a bot can still attempt sign-ups within the rate limit | **OPEN** (needed at S8) |
| **A4** | **Email delivery** (custom SMTP, sending domain) | Resend over SMTP; another provider | Resend, with a verified Thanawia-owned domain | Required before Confirm email is enabled for real students: Supabase documents its built-in email service as for testing, with a very low hourly limit and, on the free tier, delivery restricted to team members (confirm in this project's Auth settings). Needs a domain and DNS access for SPF and DKIM records; the Resend API key becomes the SMTP password and is stored only in the Supabase dashboard, never in the repository or the app | **PLANNED (owner): Resend with custom SMTP and a verified Thanawia-owned domain. Nothing is purchased or configured yet** (details below) |
| **A5** | **Minimum age.** The database and app accept 10 to 30 | Keep 10; raise to 13; raise to 15 | 13 or 15 (secondary-school students are about 15 to 18) | Under 13 brings stricter store and legal regimes; raising it is a new migration plus an app rule and removes no current real user | **OPEN** (needed at S9) |
| **A6** | **Parental consent** for students under 18, and the legal basis | Consent at sign-up; consent by the center; none if the lawyer agrees | Ask a lawyer (Egypt's Personal Data Protection Law 151 of 2020 and regulations; store rules for children's data). **This plan is not legal advice** | Decides the sign-up screens and the privacy notice | **OPEN** (needed at S9, before real users) |
| **A7** | **Data location.** The hosted project's region is outside Egypt | Keep the region; choose another region; ask the lawyer first | Ask the lawyer whether minors' data abroad needs consent or a license | Moving a project's region means a new project and a data copy | **OPEN** (needed at S9, before real users) |
| **A8** | **What account deletion removes** | Delete everything; or delete and keep what a center may legally keep (anonymized) | Delete everything today (only the account and profile exist). **Rule from now on: every future table holding student data cascades from the account or is an approved exception** | Needed before registrations and bookings go to the backend; decides retention at centers | **OPEN for future tables.** Deletion of the account and profile is approved (S7) |
| **A9** | **Support contact and deletion web page** | The owner provides a support email now and a page on the domain later | Provide both before store submission | Google Play requires a web address where a person can request deletion, plus a privacy-policy URL | **OPEN** (needed at S9 and store submission) |

**Other items approved by the owner on 25 Nov 2026:** encrypted session storage with `flutter_secure_storage`, **subject to final compatibility and security verification at the start of S3**; Android backup protection; the account-deletion, password-reset, email-confirmation, Android `INTERNET` permission, email-enumeration, attack-protection and rate-limiting work, to be implemented step by step as set out below.

### A2: evaluation of this machine (25 Nov 2026, read-only checks)

| Finding | Result |
|---|---|
| Memory and disk | 23.4 GB RAM (about 9 GB free at the time), 12-core CPU, 142 GB free on C: and 70 GB on D: (enough: the local Supabase stack needs several GB of RAM and some GB of disk) |
| Windows | 11 Home (supports Docker Desktop through **WSL2**; the Hyper-V based backend is not available on Home) |
| Virtualization | The Windows hypervisor is already running (`HypervisorPresent: True`), which is consistent with the Android emulator working; Windows reports the firmware flag as false when the hypervisor owns it, so the final proof is only to install and run |
| Installed today | **Not installed:** WSL, Docker Desktop, the Supabase CLI. Node/npm 11.19 is present |
| What the owner must do | Install WSL2 (`wsl --install`, administrator, a restart), Docker Desktop (free for personal use and small companies; check the license terms), and the Supabase CLI (a Windows package manager or the release binary; a global `npm install -g supabase` is not supported by the CLI). I install nothing without approval |
| Verdict | **Likely compatible; unproven until installed.** Fallback: (b) the second hosted test project, which costs nothing on the free plan but has shared state and low email limits |

### A4: custom SMTP with Resend (plan only; nothing purchased or configured)

1. The owner buys or already owns the Thanawia domain (not done by me).
2. In Resend, add the domain and publish the DNS records it shows (SPF, DKIM; a DMARC record is recommended). Then create an API key limited to sending.
3. In Supabase *Authentication → SMTP Settings*, enter the Resend SMTP details (host, port, user, and the API key as the password, as given by Resend's own documentation **at that time**), a sender such as `no-reply@<domain>` and the sender name "Thanawia". Then set the email rate limit.
4. The key lives only in that dashboard field. It is never put in the repository, the app, `env/*.json` or a chat. If it is ever exposed, revoke and recreate it in Resend.
5. Free-tier sending limits and prices are **not verified here**; they are checked at configuration. Until step S11, Confirm email stays off.

## 3. Architecture

Everything stays behind the existing `AuthRepository` interface. Views never touch Supabase (ADR-001). Imports keep pointing downward only.

```
features/auth, account  ── views and notifiers, call the interface only
        │
data/auth/auth_repository.dart   interface (+ new methods and event stream, below)
   ├── DemoAuthRepository          in memory; every new method has a demo twin (tests, builds without server settings)
   └── SupabaseAuthRepository      uses SupabaseClient
data/auth/secure_auth_storage.dart (NEW)   implements supabase_flutter's AuthAsyncStorage with flutter_secure_storage
bootstrap.dart                     composition root: chooses the storage and the repository; release rules unchanged
supabase/migrations/…000004        delete_my_account() (NEW, S7)
```

### 3.1 Interface additions (`lib/data/auth/auth_repository.dart`)

| Addition | Purpose |
|---|---|
| `Stream<AuthLinkEvent> linkEvents` | Reports what a deep link did: `emailConfirmed`, `passwordRecovery`, `linkFailed(reason)`. The router and notifiers react; no widget listens to Supabase |
| `Future<Result<bool>> updatePassword(String newPassword)` | Sets the new password during a recovery session (password rules shared with sign-up) |
| `Future<Result<bool>> resendConfirmation(String email)` | Sends the confirmation email again (the screen enforces a 60 s cooldown; the server limits too) |
| `Future<Result<bool>> deleteAccount({required String password})` | Re-checks the password, calls the server function, then ends the local session and clears stored tokens |

All return `Result<T>` with the existing sealed `Failure`s; no new throw across layers. The Demo implementation gets the same methods so tests need no server.

### 3.2 Encrypted session storage (approved subject to final verification)

- **Mechanism.** `supabase_flutter` supports a custom `AuthAsyncStorage` (documented in its README with a `flutter_secure_storage` example). A `SecureAuthStorage` class implements `getItem/setItem/removeItem` and is passed to `Supabase.initialize(authOptions: FlutterAuthClientOptions(asyncStorage: …))` in `bootstrap.dart`. The session (including the refresh token) and the PKCE verifiers then live in Keystore-backed storage on Android or the Keychain on iOS instead of `shared_preferences`.
- **Android:** the plugin's default (RSA-OAEP wrapping an AES-GCM key held through the Keystore). **iOS:** Keychain with accessibility `first_unlock_this_device`, so the session is not synced to iCloud or restored on another device.
- **Backup protection (approved; finding 17).** `android:allowBackup="false"` in the main manifest, so Android Auto Backup cannot copy the session or restore it on another phone (a restored Keystore-encrypted file cannot be decrypted and raises `InvalidKeyException`, which the plugin documents).
- **Failure behaviour.** Any storage exception on read is caught inside `SecureAuthStorage`: the entry is cleared and the app starts **signed out**. It never crashes and never loops.
- **Legacy session.** Only test accounts exist, so **no migration code**: on first start the old `shared_preferences` session entry is deleted and the student signs in again.
- **Final verification at the start of S3 (before the dependency is added):** re-run the dry run against the then-current lockfile; build a debug APK and read the **merged manifest** (no new permission, `minSdk` still 24); check the plugin's open issues and release notes for Keystore and Android 14/15 regressions; confirm the Tink dependency resolves; a release build compiles. Any failure stops the step and is reported.
- **Limits stated honestly:** on a rooted or compromised phone, or with the phone unlocked in an attacker's hands, encryption at rest does not help. It protects against file extraction and backups.

### 3.3 Deep links (confirmation and password reset)

- **Development link (A1 decision):** `thanawia://auth-callback`. Registered as a Supabase redirect URL (owner action in *Authentication → URL Configuration*), and declared in `AndroidManifest.xml` (an `intent-filter` with `VIEW`, `DEFAULT`, `BROWSABLE` and the scheme) and `ios/Runner/Info.plist` (`CFBundleURLTypes`). **Public release requires step S10 (verified links).**
- **Receiving:** `supabase_flutter` already uses `app_links` (version 7.2.2, already in `pubspec.lock`) and completes sign-in when the app opens through a link carrying a `code` (PKCE, the default). **No new package.** A `detectSessionInUriPredicate` restricts handling to the host `auth-callback` with a `code` or error parameters, so other links are never treated as auth callbacks.
- **Email confirmation (Confirm email ON).** Sign-up returns no session. The app shows the existing "check your email" state. Opening the link signs the student in on the phone that started the sign-up (it holds the PKCE verifier) and the router moves to Home. If the link is opened elsewhere the exchange fails; the screen then says the email may already be confirmed and offers **Sign in** and **Resend**. Whether Supabase confirms the email before the redirect is **proven in the local test stack** (S4), not assumed.
- **Password reset.** `resetPasswordForEmail(redirectTo: …)` already exists. New: opening the link produces a recovery session and the event `passwordRecovery`. A new route `/reset-password` (path in `core/route_paths.dart`) shows the new-password screen. **While the app is in the recovery state the router keeps the student on that screen**; it does not open Home with a half-proven session. Success calls `updatePassword`, then signs out the other sessions and continues signed in; Cancel signs out.
- **Link failures** (expired, used twice, wrong device) show a plain message and a way to request a new link; never a raw error.
- **Email templates** (English, Thanawia wording, the link only; no personal details) are version-controlled in `supabase/email-templates/` and pasted into the dashboard by the owner.

### 3.4 Email-enumeration protection

- **Sign in** already returns one message for a wrong email and a wrong password, and **password reset** already always reports success.
- **Sign-up** is the leak: with Confirm email **off** (today) Supabase answers "user already exists". With Confirm email **on** (production) Supabase is expected to return a success-shaped answer for an existing address (**proven in S2/S4**), and the app shows one neutral, **truthful** message in both cases: *"If this email can be used for a new account, we have sent it a message. Open the link in it to finish. Nothing arrived? Check your spam folder, or try Sign in or Reset password."* It does not say "we sent a confirmation" as if certain, and it does not say the email is free.
- **Development behaviour is kept**: with Confirm email off the clear "already exists" message remains, because a developer needs it; it can only occur while confirmation is off, so production never shows it. A contract test checks both modes.
- **Accepted residual leaks:** response timing differences and the dashboard's own Auth logs. Server-side rate limits and CAPTCHA (§8) make bulk probing impractical.

### 3.5 Secure account deletion

- **Server function** (new migration `…000004_delete_my_account.sql`; an applied file is never edited): `public.delete_my_account()`, `SECURITY DEFINER`, `search_path = ''`, `EXECUTE` revoked from `public` and `anon`, granted to `authenticated` only. It takes **no parameters**: it deletes the caller's own account (`auth.uid()`), so nobody can name another user.
- **Re-authentication:** the app asks for the password and signs in again just before the call, creating a fresh session; the function refuses a session older than 5 minutes (it reads the session's creation time from `auth.sessions` using the `session_id` claim).
- **What is deleted:** the `auth.users` row; the cascade removes `student_profiles`, identities, sessions and refresh tokens. Refresh tokens stop working at once. An already-issued access token stays valid until it expires (default one hour), but every row it could read is gone.
- **Client:** Profile gets a "Delete account" row → a screen that says exactly what is deleted and that it cannot be undone → password → button. Afterwards: local session and secure storage cleared, the simulated records reset, back to Sign in with "Your account was deleted."
- **Failure cases:** offline → nothing changes and a retry is offered. If the server deleted the account but the answer was lost, the next sign-in fails with the normal wrong-credentials message, which is correct.
- **Future tables (A8):** the rule is recorded in `supabase/README.md`; a database test fails if a table that references `auth.users` lacks `on delete cascade` and is not on an approved exception list.
- **Stores:** Google Play requires an in-app deletion path **and** a web page for requesting deletion; the in-app path is built here, the page needs decision A9.

### 3.6 Android `INTERNET` permission

Add `<uses-permission android:name="android.permission.INTERNET"/>` to `android/app/src/main/AndroidManifest.xml` (today it exists only in the debug and profile manifests, so a release build could not reach Supabase). A plain Dart **policy test** reads the manifest and fails if it is missing. Release builds still refuse to start while the catalog is demo data; this change makes the permission correct for the day they do not.

### 3.7 Compatibility with the Thanawia ecosystem roadmap

The roadmap (`docs/decisions/ecosystem-roadmap.md`, a proposal) adds a Teacher Management Portal, a Center Management Portal and an Administration Dashboard on the same backend, with several roles per account. This phase is built so it does not block that:
- **Roles never come from sign-up, `user_metadata` or client code.** The sign-up form creates a student only.
- `student_profiles` stays **student-specific**; it is not treated as "the account".
- Account deletion (S7) deletes the student profile and the sign-in account **today**; it is written so a later role-aware rule (a teacher's or center's records under the same person) can be added in a new migration without changing the client.
- Redirect URLs, email templates and rate limits are written generically (not "student" wording only) so other portals can reuse them.

## 4. Dependencies and tools

| Item | Version | Why | Verification (25 Nov 2026) |
|---|---|---|---|
| `flutter_secure_storage` | **11.2.0** (exact pin) | Keychain and Android Keystore storage for the session (S3). **Approved by the owner subject to the final verification in §3.2** | Publisher `steenbakker.dev`; published 16 Sep 2026; **BSD-3-Clause**; 160/160 pub points; 4,512 likes; Android and iOS supported; needs Dart ≥ 3.8 and Flutter ≥ 3.19 (met by 3.44.6). **`flutter pub add --dry-run flutter_secure_storage:11.2.0` resolved: 18 packages would be added, none changed** (`flutter_secure_storage_darwin`, `_linux`, `_web`, `_windows`, `_platform_interface`, `jni_flutter`, `path_provider` and its platform packages, `win32`, `yaml` and build-hook helpers; the linux, web and windows ones are unused by this Android and iOS project). The plugin's repository shows `minSdk 24` (the project's is also 24) and a dependency on Google Tink (`tink-android`); both are re-checked on the merged manifest in S3. Permissions: none added. The pubspec was **not** changed by the dry run |
| `app_links` | 7.2.2 (already locked, brought by `supabase_flutter`) | Receiving deep links | Not added by us; configured only. Publisher `cow-level.ovh`; needs Dart ^3.12 and Flutter ≥ 3.44 |
| CAPTCHA widget | Not chosen (A3) | Only if A3 says so | A separate verification in `dependencies.md` before it is added |
| Docker Desktop, WSL2, Supabase CLI | Tools, not packages (A2) | Local test stack | Installed by the owner after the machine evaluation in §2; versions recorded in `supabase/README.md`; they do not touch the app |
| Resend (SMTP) | Service, not a package (A4) | Production emails | Nothing purchased or configured; verified at configuration time |

Each package is recorded in `docs/decisions/dependencies.md` with the full table row **before** it is committed.

## 5. Files to create or modify

| Step | Create | Modify |
|---|---|---|
| S1 | `test/policy/android_manifest_test.dart` | `android/app/src/main/AndroidManifest.xml` (`INTERNET`, `allowBackup="false"`) |
| S2 | `supabase/config.toml`, `supabase/seed.sql` (empty or fixtures only), `test/supabase_integration/` (`supabase_test_config.dart`, `auth_repository_contract.dart`, `supabase_auth_repository_test.dart`), `test/data/auth/demo_auth_contract_test.dart`, `dart_test.yaml` (tag `supabase`) | `supabase/README.md` (how to start the stack, run the tests) |
| S3 | `lib/data/auth/secure_auth_storage.dart`, `test/data/auth/secure_auth_storage_test.dart` | `pubspec.yaml`, `pubspec.lock`, `lib/bootstrap.dart`, `docs/decisions/dependencies.md` |
| S4 | `supabase/email-templates/*.html`, `lib/features/auth/presentation/check_email_screen.dart` (if the existing state is not enough), `test/features/auth/email_confirmation_test.dart` | `AndroidManifest.xml`, `ios/Runner/Info.plist`, `lib/data/auth/auth_repository.dart`, `supabase_auth_repository.dart`, `demo_auth_repository.dart`, `lib/bootstrap.dart` (predicate, redirect URL), `lib/routing/app_router.dart`, `lib/core/route_paths.dart`, `sign_up_screen.dart`, `auth_notifiers.dart` |
| S5 | `lib/features/auth/presentation/reset_password_screen.dart`, `test/features/auth/reset_password_test.dart` | the files of S4 that carry the event stream and routes; `sign_in_screen.dart` (neutral reset copy) |
| S6 (with S4) | contract test cases for both Confirm email modes | `sign_up_screen.dart`, `auth_notifiers.dart`, `supabase_auth_repository.dart` (mapping) |
| S7 | `supabase/migrations/…000004_delete_my_account.sql`, `supabase/rollbacks/…000004_rollback.sql`, `supabase/tests/delete_account_test.sql`, `lib/features/account/presentation/delete_account_screen.dart`, `test/features/account/delete_account_test.dart` | `auth_repository.dart` and both implementations, `profile_screen.dart` (one row), `app_router.dart`, `route_paths.dart`, `supabase/README.md` |
| S8 | `docs/decisions/auth-attack-protection.md` (settings, values, who set them, when) | `supabase/config.toml` (local mirror of the limits); CAPTCHA files only if A3 is approved |
| S9 | `docs/decisions/privacy-and-minors.md`, `docs/decisions/store-data-disclosures.md` | `docs/decisions/accounts-security-review.md`; a migration only if A5 raises the minimum age |
| S10 | `supabase/app-links/assetlinks.template.json`, `apple-app-site-association.template.json` (no real fingerprints committed until final), `test/policy/` checks for the intent filter | `AndroidManifest.xml` (`autoVerify` filter), iOS entitlements (Associated Domains), dashboard redirect URLs; **needs the domain (A4)** |
| S11 | `docs/decisions/auth-production-readiness.md` (checklist with evidence) | `CLAUDE.md` status |

## 6. Implementation order

Each step is its own branch from the committed base, with its own report (changed files, tests run **and their real results**, failures, open items), and **waits for the owner's approval before the next step starts**.

| # | Step | Needs | Size | Why this position |
|---|---|---|---|---|
| S1 | Manifest hygiene: `INTERNET` + backup off + policy test | none | S | Tiny, independent, closes findings 12 and 17 |
| S2 | Local Supabase test stack and the **auth contract tests** (Demo always; Supabase when tagged) | A2 final choice, Docker and CLI installed (or the test project) | M | Built **before** behaviour changes, so every later step is checked against a real server. Closes finding 16. Replays the three migrations from an empty database |
| S3 | Encrypted session storage | final verification in §3.2 | M | Independent of links and deletion; fixes finding 9 |
| S4 | Email-confirmation deep link (development scheme), resend, neutral sign-up copy, local mailbox tests | A1 (decided) | L | Needs S2's stack and mailbox |
| S5 | Password-reset deep link and the new-password screen | S4 | M | Reuses the link plumbing |
| S6 | Enumeration protection verified in both Confirm email modes | S4 | S | A contract-test pass over S4's copy and the server's answers |
| S7 | Secure account deletion | A8 (for future tables) | M | New migration, new screen; tested on S2's stack |
| S8 | Attack protection and rate limits (server settings, local mirror, optional CAPTCHA) | A3 | M | Mostly dashboard settings and documents |
| S9 | Privacy and data-protection requirements for minors, store disclosures, minimum-age decision | A5 to A7, A9 | M | Documents plus the legal review list; may add a migration |
| S10 | **Verified Android App Links and iOS Universal Links** (required before public release) | the domain (A4), a signing certificate fingerprint | M | iOS part can only be verified in a cloud build |
| S11 | Production readiness: custom SMTP with Resend, enable Confirm email on the hosted project, final end-to-end run on a real device, evidence checklist | A4, S1 to S10 | S | The gate before any real student |

S1 and S2 can be approved together. S3 can run in parallel with S4 only if reviewed separately.

## 7. Acceptance criteria and tests

| Step | Acceptance criteria | Tests (written in the step; **results reported only after they are run**) |
|---|---|---|
| S1 | The main manifest declares `INTERNET`; `allowBackup` is false; debug and release merged manifests contain the permission | Policy test reading the manifest; manual `aapt dump permissions` on a built APK |
| S2 | `supabase start` and `supabase db reset` apply the three migrations to an empty database with no error; the contract suite runs against the local stack and passes; tests **refuse to run** against any URL other than the local one or the approved test project | Contract suite on Demo and on Supabase (sign up, sign in, wrong password, duplicate email, weak password, sign out, profile read and update, offline mapping, session restore); SQL tests T1 and T2 re-run on the local stack |
| S3 | After sign-in the session is not present in `shared_preferences`; killing and reopening the app keeps the student signed in; a storage failure results in a signed-out start, no crash; the old plain session entry is deleted on first start | Unit tests with a fake secure store (read failure, write failure, clear); emulator walk-through; inspection of the app's shared-preferences file after sign-in |
| S4 | With Confirm email **on** (local stack): sign-up shows the neutral message; the email arrives in the local mailbox; opening its link in the emulator signs in and opens Home; an expired or reused link shows a clear message and a way to resend; a link opened on a device that did not start the sign-up is handled as designed; resend respects the cooldown | Widget tests (states and copy); contract tests reading the mailbox and exchanging the code; manual emulator test with the real link (`adb shell am start -a android.intent.action.VIEW -d "thanawia://auth-callback?…"`) |
| S5 | Reset email → link → new-password screen; the app cannot be used as signed in until the password is set or the flow is cancelled; the old password stops working; an invalid or weak new password is refused; the link works once | Widget tests; mailbox-driven contract tests; emulator test |
| S6 | With Confirm email on, sign-up for a new and for an existing address returns the same screen and wording; sign-in and reset do not distinguish | Contract test in both modes; copy review |
| S7 | After deletion: the account and profile are gone, signing in fails with the normal message, the old refresh token fails, other users are untouched; another user's account cannot be deleted; a stale session is refused; `anon` cannot call the function | `delete_account_test.sql` (rolled back), contract test, widget test of the screen, emulator walk-through |
| S8 | The documented limits are set on the hosted project and mirrored locally; a burst of failed sign-ins against the **local** stack is limited as configured (never tested against the hosted project) | Local rate-limit test; the owner's confirmation of dashboard values (screenshots kept outside the repository, no keys) |
| S9 | Data inventory, purposes, retention, deletion and access rules written; open legal questions listed with an owner; the store data-safety answers drafted from the real inventory | Document review by the owner (and the lawyer) |
| S10 | The domain serves valid association files; Android verifies the links for the release signing certificate; iOS associated-domains configuration is in place; opening the real https link opens the app | Android verification (`adb shell pm get-app-links`); iOS confirmed only by the first cloud build (D7) and reported as unverified until then |
| S11 | Every item of the readiness checklist has evidence; Confirm email is enabled **with custom SMTP**; a real signup-to-Home run on a physical Android phone passes; privacy, security and legal items are closed or explicitly accepted by the owner | End-to-end manual run recorded in the checklist |

Always: `dart format`, `flutter analyze` (0 issues) and `flutter test` (all tests) before each report. Supabase-tagged tests are run only with the stack up and reported separately.

## 8. Attack protection and rate-limiting requirements

To be set in the hosted project (owner actions, one per line in `auth-attack-protection.md` with before and after values) and mirrored in `supabase/config.toml` for the local stack:

| Control | Requirement |
|---|---|
| Minimum password length | 8 (already required by the app); also require letters and digits if the project offers it |
| Leaked-password protection | Enable if the plan includes it (verify in the dashboard; it may need a paid plan) |
| Sign-up, sign-in and token-refresh rate limits | Review the per-IP and per-hour limits and lower them to values the owner approves |
| Email sending limit | Set after custom SMTP exists; the confirmation and reset links must not be abusable to mail-bomb a victim |
| Email link lifetime | Shorten the one-time link expiry (default is one hour) to 15 to 30 minutes if the dashboard allows |
| CAPTCHA | On sign-up, sign-in and reset, **if decision A3 approves it**; otherwise recorded as a known gap before launch |
| Session lifetime | Keep the default access-token lifetime (one hour); leave refresh-token reuse detection on |
| Client behaviour | One request at a time per button; 60 s cooldown on "Resend"; generic messages; no credentials, tokens or emails in logs; a failed-attempt delay is a **usability** measure, never relied on as security |
| Monitoring | Auth logs reviewed in S11; alerts on spikes are Phase 11 |

## 9. Privacy and data protection for minors (requirements to be written in S9)

*This section is a requirements outline, not legal advice. The legal items in §2 need a qualified lawyer before real users.*

1. **Data inventory:** for every item (names, date of birth, area, system, grade, branch, email, password hash, session tokens, device-local data) record where it is stored, why it is needed, who can read it (the student only; center staff only where a registration exists, later), and how long it is kept.
2. **Data minimisation:** collect only what the product needs. Review the date of birth (an age check is needed, the exact date may not be) and the three-part name against the minimum-age decision (A5).
3. **Consent and notices:** a plain-language privacy notice at sign-up (a link, shown before the account is created), written for a 15-year-old; parental consent for students under 18 if the lawyer says it is required (A6).
4. **Student rights:** access (the Profile screen shows what is held), correction (study details in-app, names and date of birth through support, with identity checks), **deletion in-app (S7)**, and export on request.
5. **Retention:** profile data lives while the account exists; deletion removes it; backups and logs follow the project's retention (documented).
6. **Third parties:** Supabase (database and sign-in), the email provider (Resend, A4), a CAPTCHA provider if used (A3): each with its purpose and location; no analytics or advertising SDK exists today and none is added.
7. **Security measures:** summarise what is built (Row Level Security, hashed passwords, encrypted session storage, rate limits, the deletion function) and the incident process (who is told, within what time; to be agreed with the lawyer).
8. **Staff, teacher and center access (later):** they see only the students registered or booked with them; every access path is audited. Required before B8 and before the ecosystem phases E1 and E2.
9. **Store disclosures:** the Google Play Data safety form and Apple's privacy details are drafted from the inventory, **not from guesses**; the audience is set so the app does not fall under children's programs unless that is a conscious decision (A5).
10. **Logging rule:** no names, emails, dates of birth or tokens in application logs, crash reports or screenshots committed to the repository.

## 10. Risks and unknowns (settled by testing, not by assumption)

| Risk | How it is settled |
|---|---|
| Supabase's answer for an existing email with Confirm email on; whether the email is confirmed before the PKCE redirect | S2 and S4 on the local stack, then once on the hosted project |
| Docker Desktop and WSL2 on this Windows 11 Home machine (not installed; hypervisor present) | The owner installs at S2; fallback is a second hosted test project |
| Keystore behaviour on emulators and physical phones | S3 emulator run, then a physical phone in S11 |
| Deleting a user with SQL from a `SECURITY DEFINER` function (cascades, sessions) | The S7 database test on the local stack |
| No Mac: iOS URL scheme, Keychain and Universal Links settings cannot be run locally | Written in S3, S4 and S10, **verified at the first cloud iOS build** (D7); stated as unverified until then |
| Built-in email limits make real-user confirmation impossible without custom SMTP | A4 completed before S11; confirm in the dashboard |

## 11. Rollback procedures

Every step is a separate branch, merged only after approval, so a step is undone by not merging it, or after merging by a `git revert` of its commits (never `reset` or force). In addition:

| Step | What else to undo |
|---|---|
| S1 | None (the manifest change is reverted with the commit) |
| S2 | Stop the stack (`supabase stop`); nothing in the hosted project changed |
| S3 | Revert the commit; students sign in again (their session was in secure storage and is not read by the old code). The old code would store a new plain session |
| S4, S5 | Revert the commit; remove the redirect URL in the dashboard; **Confirm email can be switched off again in the dashboard** (it was off before). Pending reset or confirmation links simply stop opening the app |
| S7 | `supabase/rollbacks/…000004_rollback.sql` drops `delete_my_account()` (a deleted account **cannot** be restored: that is the function's purpose; test only with test accounts) |
| S8 | The previous dashboard values are written down before each change; restore them from `auth-attack-protection.md` |
| S9 | Documents only; a minimum-age migration gets its own rollback file |
| S10 | Remove `autoVerify` and the association files; the development scheme keeps working |
| S11 | Switch Confirm email off in the dashboard; keep the custom SMTP |

## 12. Open decisions that remain (summary)

Open: **A3** (CAPTCHA), **A5** (minimum age), **A6** (parental consent, lawyer), **A7** (data location, lawyer), **A8** for future tables, **A9** (support contact and deletion page). Pending a result: **A2** final choice (after installing and trying the stack). Decided: **A1**, **A4** (plan only). Unrelated to this phase but proposed in the roadmap: E-D1 to E-D6.

## 13. Not done by this plan

Real catalog, teachers, centers, registrations and bookings on the backend (B7 onward); push notifications; password-strength meters or social sign-in; changing names or date of birth in-app; a staff login; any web portal or admin. Release builds still refuse to start while the catalog is demo data.
