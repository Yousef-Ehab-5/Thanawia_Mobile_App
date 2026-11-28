# Thanawia Admin Dashboard (Flutter Web)

For Thanawia administrators: platform figures, students, teachers, centers, branches, classes, registrations, bookings, approvals, the education catalog, analytics, permissions, the audit log, review notices and settings. Architecture: `docs/decisions/ADR-002-management-apps.md`.

It uses the **same Supabase project** as the student app and the Center and Teacher Dashboards, with the **publishable key only**. Every read and change goes through the admin server functions of migrations `20261128000016_admin_foundation.sql`, `20261128000017_admin_operations.sql` and `20261128000018_admin_fixes.sql`. Each one checks, on the server:

- an active `thanawia_admin` grant in `role_grants` (and that the account is not suspended);
- a session that passed **two-step verification** (`aal2`, Supabase Auth MFA with an authenticator app);
- for owner work, the **platform owner** level.

No service-role key, management credential or log access exists in this application.

## Run it

From this folder (`apps/admin_dashboard`), with the git-ignored `env/supabase.json` of the repository:

```
flutter pub get
flutter run -d chrome --dart-define-from-file=../../env/supabase.json
```

or build and serve it:

```
flutter build web --no-web-resources-cdn --dart-define-from-file=../../env/supabase.json
python -m http.server 8091 --bind 127.0.0.1 --directory build/web
```

then open http://127.0.0.1:8091.

## Administrator accounts

- **Nobody becomes an administrator by signing up**, and clients can never write `role_grants`.
- The **first platform owner** of a development project is made once with `supabase/dev/bootstrap_platform_owner.sql` (SQL editor, development project only; it does nothing if any administrator grant exists). On 28 Nov 2026 it was used for the disposable account `thanawia.dev.admin1@example.com`.
- Every other administrator is **invited by a platform owner** (Permissions → Invite an administrator). The invited person signs in with that email, enters the code on the "No administrator access" screen and joins as **administrator staff**. Only a platform owner raises staff to owner.
- At the first sign-in the dashboard asks to **set up an authenticator app**; afterwards every sign-in asks for its 6-digit code. Nothing administrative is read before that.
- Nobody changes their own access, and Thanawia always keeps at least one platform owner.

## Owner and staff

| | Staff | Platform owner |
|---|---|---|
| Read every section | yes | yes |
| Create and edit draft centers and teachers, verify, list, unlist, photos, phones | yes | yes |
| Invite center owners and teacher accounts; revoke them | yes | yes |
| Suspend or reactivate a student account | yes | yes |
| Suspend or reactivate a center, a teacher or an account with a role | no | yes |
| Invite, raise, lower or revoke administrators | no | yes |
| Change the catalog (add, rename, turn off) | no | yes |
| Cancel a booking (exceptional, a reason of 10+ characters) | no | yes |

Registrations and bookings are decided by centers; administrators never write their status, except the owner's exceptional cancellation above (audited, under the same seat lock as every booking change).

## Invitations

Codes are made once, shown once, stored only as a hash, expire after 7 days and work only for the invited, confirmed email. **No invitation email is sent yet** (a production dependency): give each code to its person privately. Owners enter theirs in the Center Dashboard, teachers in the Teacher Dashboard, administrators here.

## Updates

Figures are counted by the server when a page is read. The dashboard reads again on **Refresh** and every minute while open (review queues, notices); there is no live feed for administrators.

## Password reset

"Forgot password?" sends a Supabase Auth reset link back to this dashboard; an administrator then confirms with the authenticator app before choosing the new password. The dashboard's address must be in **Supabase → Authentication → URL Configuration → Redirect URLs**, and the built-in mailer only reaches the project team until a production email provider is set up.

## Test

```
flutter analyze
flutter test
```

The mapping tests read `test/fixtures/*.json`, real answers of the admin functions on a local PostgreSQL (`python supabase/local-postgres/export_admin_fixtures.py`, scenario of `supabase/tests/admin_dashboard_test.sql`). The server rules are tested in `supabase/tests/admin_dashboard_test.sql`.
