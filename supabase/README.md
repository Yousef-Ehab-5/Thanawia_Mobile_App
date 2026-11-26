# Thanawia backend (Supabase): accounts

This folder holds the database. Supabase is a service that gives you, in one place:

- **PostgreSQL**: the database that stores the tables (students, areas, grades...).
- **Auth**: the sign-in system. It stores emails and **hashed** passwords in its own protected table.
- **Row Level Security (RLS)**: rules inside the database that decide who may read or change each row.

The app talks to it with the Flutter package `supabase_flutter`, using only a **public (publishable) key**. That key is safe to put in the app because RLS, not the key, protects the data.

## What the first migration creates

`migrations/20261124000001_accounts.sql`:

| Table | What it holds |
|---|---|
| `areas`, `education_systems`, `grades`, `academic_tracks`, `track_options` | The study choices (the same values as the app's catalog). `track_options` says which branches each system and grade offers. Anyone can read them; nobody can change them from the app. |
| `student_profiles` | One row per student: first, second and last name, date of birth, area, system, grade, branch. Created automatically when the account is created. |

Rules enforced **in the database** (nobody can bypass them, even with a modified app):

- age between 10 and 30; names 2 to 40 characters;
- a branch is required exactly when the system and grade have branches, and must belong to them (Thanaweya Amma: Secondary 2 has Literary or Scientific, Secondary 3 has Literary, Science or Mathematics; Egyptian Baccalaureate: Secondary 2 and 3 have the four branches; Secondary 1 has none);
- a student reads only their own profile, and can change only area, system, grade and branch (names and date of birth are fixed after sign-up).

## Migrations, in order

| File | What it does | Hosted project status (owner-reported) |
|---|---|---|
| `20261124000001_accounts.sql` | Reference tables, `student_profiles`, triggers, security rules. **Never run it a second time**: it creates tables that already exist. | **Applied** in the SQL editor. `tests/accounts_test.sql` passed once, after the grant fix below |
| `20261124000002_reference_table_grants.sql` | Corrective: grants SELECT on the five reference tables. The first migration created the access *policies* but forgot the *privilege*, so a student's study-details update failed inside the validation trigger (found by test 7). The owner first fixed `track_options` by hand. Safe to run any time (a grant that exists changes nothing) | **Applied** (25 Nov 2026, "Success. No rows returned") |
| `20261124000003_account_hardening.sql` | Security review fixes: removes the student's private details from the account's user metadata after the profile is created (new accounts, and existing accounts that have a profile row), and stops app roles running the two trigger functions. One transaction. Undo: `rollbacks/20261124000003_rollback.sql` | **Applied** (25 Nov 2026, "Success. No rows returned"). The owner then created an account through the real app and confirmed its profile row exists and its targeted metadata is cleaned |
| `20261125000004_delete_my_account.sql` | Account deletion: `delete_my_account()` deletes the caller's own account (and, by cascade, the profile and sessions) after a fresh sign-in. Takes no parameters; `EXECUTE` for signed-in users only. Test: `tests/delete_account_test.sql` (rolled back by itself). Undo: `rollbacks/20261125000004_rollback.sql` | **Applied** (owner-confirmed 25 Nov 2026; its SQL test result was not itemised and stays pending). **Rule from now on (decision A8):** every future table holding a student's data must cascade from the account; the test fails otherwise |

| `20261125000005_education_catalog.sql` | The education catalog: subjects, centers, branches, teachers, teacher-to-center assignments, offerings, grades and weekly slots, contact channels, role grants for the future portals, and the two public photo buckets. Public reads see published records only; nobody writes through the API. Undo (destructive, development only): `rollbacks/20261125000005_rollback.sql`. Design: `docs/decisions/education-catalog.md` | **Written and verified on a local PostgreSQL; NOT applied to the hosted project.** Apply it with checklist F1 to F4 |

| `20261126000006_registration_booking.sql` | Annual registration and booking on the server: academic years, registration policies, per-group booking settings (closed by default; a real group opens only with a written-agreement reference), booking periods and sessions, registrations, bookings; the student functions `submit_registration`, `cancel_registration`, `request_booking`, `cancel_booking`; the center functions `decide_registration`, `decide_booking`; `period_availability` (seats derived, expired holds excluded). Undo (destructive, development only): `rollbacks/20261126000006_rollback.sql`. Design: `docs/decisions/registration-booking-backend.md` | **Written and verified on a local PostgreSQL (SQL tests and real-connection race tests); NOT applied to the hosted project** (checklist G) |
| `20261126000007_registration_workflow.sql` | The registration workflow and end-to-end integration: the server clock `app_now()` used by every expiry and deadline check; registration versions, idempotent submission (`p_idempotency_key`), consent text version, correction requests and staff-assisted retry requests (all with RLS, read-only to clients); the student functions `edit_registration`, `update_registration_contact`, `request_registration_correction`, `request_submission_retry` and a new `submit_registration` signature; the center functions `return_registration_for_correction`, `apply_registration_correction`, `grant_submission_retry`, `cancel_booking_by_center` and a versioned `decide_registration` (refuses a stale version); `group_availability` for one request per group; `expire_holds()` for the service role only. Undo (destructive, development only): `rollbacks/20261126000007_rollback.sql`, then `rollbacks/20261126000006_rollback.sql` | **Written and verified on a local PostgreSQL (SQL tests, race tests, the shared contract through PostgREST, and the emulator journey); NOT applied to the hosted project** (checklist H) |

Each later migration is a new file; an applied file is never edited.

The synthetic development catalog is **not a migration**: `seed/dev_demo_catalog.sql` (generated by `dart run tool/generate_dev_seed.dart`, every row `is_demo = true`) and `seed/remove_dev_demo_catalog.sql`. A plain PostgreSQL for fast checks without Docker: `local-postgres/README.md`.

## Local files against the hosted project (reconciliation)

The three migrations were run by pasting them into the **SQL editor**, not with the Supabase CLI. The editor does not write to the project's migration history table (`supabase_migrations.schema_migrations`), so the hosted project does not "know" that these three files were applied. Nothing is wrong with the data; only the bookkeeping differs. Rules until the CLI is adopted:

1. **Never re-run an applied file.** The status table above is the record of what ran.
2. **The repository is the source of truth for the schema.** Run `checks/hosted_state_check.sql` (read-only) to confirm that the hosted project matches what the repository says; it also reports whether the history table is empty.
3. **When the Supabase CLI is introduced** (the automated-tests step of the authentication completion phase), link it to the project and mark the three files as already applied, **before** any `supabase db push`, so the CLI does not try to run them again:

   ```
   supabase link --project-ref <your project ref>
   supabase migration repair --status applied 20261124000001 20261124000002 20261124000003
   supabase migration list      # local and remote columns should now match
   ```

   These commands only write history rows; they run no SQL from the files. They have **not been run**; the owner runs them (they need the owner's database password).
4. The `rollbacks/` folder is outside `migrations/` on purpose: a migration tool must never run it.

## Local test stack (automated integration tests)

A throw-away Supabase on this computer, separate from the hosted project. It needs WSL2, Docker Desktop and the Supabase CLI (`docs/manual-verification-checklist.md`, L1 to L3), which are **not installed yet**, so the integration tests below are written but have **never been run**.

```
supabase start        # starts the stack from supabase/config.toml and prints a local URL and keys
supabase db reset     # replays supabase/migrations from an empty database (proves they apply cleanly)

# in PowerShell, with the local values printed by `supabase start`:
$env:SUPABASE_TEST_URL = "http://127.0.0.1:54321"
$env:SUPABASE_TEST_PUBLISHABLE_KEY = "<the local anon/publishable key>"
flutter test test/supabase_integration --tags supabase

# for the email-link tests, set enable_confirmations = true in supabase/config.toml,
# run `supabase stop` then `supabase start`, and add:
$env:SUPABASE_TEST_CONFIRM_EMAIL = "on"
```

- The tests **refuse to run against anything but a server on this computer** (or a separate test project named in `SUPABASE_TEST_ALLOW_HOST`); they can never touch the hosted development project.
- Without the variables they skip, with the reason shown, so a plain `flutter test` stays green.
- The same contract (`test/data/auth/auth_repository_contract.dart`) also runs on the in-memory Demo implementation in every `flutter test`.
- The SQL tests in `tests/` can also be run on the local stack (`psql` against `postgresql://postgres:postgres@127.0.0.1:54322/postgres`).

## Steps for you (about 15 minutes)

1. **Create a project.** Go to <https://supabase.com>, sign up, choose *New project*. Pick a region close to Egypt (for example Frankfurt), set a strong database password and save it in a password manager. (The free plan is enough for development. Note: free projects pause after a week without use.)
2. **Create the tables.** In the project, open *SQL Editor*, paste the whole of `migrations/20261124000001_accounts.sql`, and press *Run*. It should say "Success".
3. **Run the database tests.** Paste `tests/accounts_test.sql` into a new query and run it. Look for the notice "tests passed". If anything fails, send me the message. (These tests were written without a database to run them on, so a failure here is likely a small mistake in the test, and it is useful to know.)
4. **Auth settings.** *Authentication → Sign In / Providers → Email*:
   - *Confirm email*: turn it **off** while developing, so a new account can sign in at once. Turn it **on** before real users (the app already handles the "confirm your email" screen).
   - *Minimum password length*: set to **8**.
5. **Copy the keys.** *Project Settings → API Keys*: copy the **Project URL** and the **Publishable key** (older projects call it "anon"). **Never** copy or use the `service_role` / secret key in the app.
6. **Put them in a git-ignored file.** Copy `env/example.json` to `env/supabase.json` and fill in the two values. This file is ignored by git, so it is never committed.
7. **Run the app against it.**

   ```
   flutter run --dart-define-from-file=env/supabase.json
   ```

   Without that flag the app still works, but accounts live only in memory and disappear when the app closes.

## Acceptance tests still to be run (status of 25 Nov 2026)

Reported by the owner so far: migrations 2 and 3 returned "Success. No rows returned"; one account created through the real app after migration 3 has its profile row and cleaned metadata. **Not yet reported** (so not claimed here as passing):

| # | Test | Where | Expected |
|---|---|---|---|
| T1 | `tests/accounts_test.sql` again, after migration 3 | SQL editor | notice "tests passed" |
| T2 | `tests/accounts_hardening_test.sql` (never run) | SQL editor | notice "hardening tests passed" |
| T3 | `checks/hosted_state_check.sql` (never run) | SQL editor | every row `ok` (rows 100 and 101 are information) |
| T4 | An account created **before** migration 3: User Metadata has no names, date of birth or study ids, and its `student_profiles` row is intact | Dashboard | clean metadata, profile present |
| T5 | In the app: sign out, sign in, change the area in Profile, restart the app | Emulator | still signed in, the new area is kept, and it shows in `student_profiles` |
| T6 | In the app: wrong password | Emulator | "Wrong email or password." |

If any fail, send me the exact output. T1, T2 and T3 were written without a database to run them on, so a failure may be a mistake in the test and not in the migration.

## After the hardening migration

Order used: `20261124000002_...sql`, `20261124000003_...sql`, then the tests above. Check *Authentication → Users → (an older user) → User Metadata*: the names and date of birth should be gone (the profile row in *student_profiles* still has them). The SQL tests insert users directly, so only a real sign-up proves that Supabase's own sign-in service does not write the details back: the owner reported that check as done for one new account on 25 Nov 2026 (profile present, targeted metadata cleaned).

If sign-up ever fails after the third migration, run `rollbacks/20261124000003_rollback.sql` and tell me the error message.

One known limit: the access token issued by the sign-up request itself still carries the details until it is refreshed (about an hour). Every later token is clean.

## What to check after the first run

- Create an account in the app, then in Supabase open *Table Editor → student_profiles*: your row should be there with the names and study details.
- *Authentication → Users* shows the email (the password is never visible).
- Sign out and sign in again.

## Security notes (from the review of 24 Nov 2026; full list in `docs/decisions/accounts-security-review.md`)

- Only the **publishable** key is in the app. `env/supabase.json` is ignored by git; if the secret/service_role key was ever pasted anywhere, rotate it in *Project Settings → API Keys*.
- Turn on *Authentication → Attack Protection* (CAPTCHA and leaked-password protection) before real users.
- Add `thanawia://auth-callback` under *Authentication → URL Configuration → Redirect URLs* (checklist D1) so confirmation and reset links return to the app (development scheme; verified https links are required before public release).
- Paste the two email templates from `email-templates/` (checklist D2).

## Not done yet (honest list)

- **The new app code is not yet proven against the hosted project:** password-reset and email-confirmation links, account deletion and encrypted storage were tested with the in-memory implementation and unit tests; the real-server tests need the local stack (checklist L1 to L3), and the hosted project needs D1, D2 and migration M4.
- **Verified App Links and Universal Links** (needs the Thanawia domain), custom SMTP with Resend and **Confirm email on** are production-only items (checklist section E). Do not onboard real students before them.
- **Release builds** still refuse to start because the teachers and centers are demo data. Real catalog tables come next.
- **Support for changing a name or date of birth** goes through support for now.
