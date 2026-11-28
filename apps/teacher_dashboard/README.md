# Thanawia Teacher Dashboard (Flutter Web)

For teachers: one view of their classes, schedule, confirmed students, centers and analytics across every center they teach at. Architecture: `docs/decisions/ADR-002-management-apps.md`.

It uses the **same Supabase project** as the student app and the Center Dashboard. An account sees a teacher only with an active `teacher` row in `role_grants`, and every read or change goes through the teacher server functions of migration `20261128000015_teacher_dashboard.sql`, which check that grant again.

## Run it

From this folder (`apps/teacher_dashboard`), with the git-ignored `env/supabase.json` of the repository (publishable key only):

```
flutter pub get
flutter run -d chrome --dart-define-from-file=../../env/supabase.json
```

or build and serve it:

```
flutter build web --no-web-resources-cdn --dart-define-from-file=../../env/supabase.json
python -m http.server 8090 --bind 127.0.0.1 --directory build/web
```

then open http://127.0.0.1:8090.

## Teacher accounts (development)

A teacher account is an ordinary Thanawia account linked to a teacher record by a `teacher` grant. **Nobody can give themselves this grant**: sign-up never creates it and clients cannot write `role_grants`. A Thanawia administrator invites the teacher's account from the Admin Dashboard; the teacher signs in with that email and enters the code on the "No teacher access" screen ("Join with an invitation code"). One teacher record has one account. An administrator revokes the access from the Admin Dashboard; the dashboard then shows "No teacher access" and every server function answers "not found". (`supabase/dev/grant_dev_teacher.sql` linked the Phase 5 development accounts and is superseded.)

## What a teacher can and cannot do

- Can: see their groups at every center (prices, seats and periods read-only), their schedule with the centers' moves and cancellations and reasons, the students with a **confirmed** booking in their own groups (name, grade, group, confirmation date only), their centers and the history of requests; accept or decline a center's request; edit their biography and photo; see analytics and in-app notifications.
- Cannot: approve, reject or cancel bookings; change prices, seats, periods, times or listing (the center does); see contact details, birth dates, guardians or registrations; change their name, subject or verification; see another teacher's data.

## Notifications and updates

In-app only: no email or push is sent. Changes arrive live through Supabase Realtime on the teacher's own `teacher_events` rows (no student data in them); without a live connection the dashboard reads again every 20 seconds.

## Password reset

"Forgot password?" sends a Supabase Auth reset link that brings the browser back to this dashboard, where the new password is chosen. For the link to work, the dashboard's address must be in **Supabase → Authentication → URL Configuration → Redirect URLs**; until a production email provider is set up, Supabase's built-in mailer only delivers to the project team's addresses.

## Test

```
flutter analyze
flutter test
```

The mapping tests read `test/fixtures/*.json`, which are real answers of the teacher functions on a local PostgreSQL (`python supabase/local-postgres/export_teacher_fixtures.py`, scenario of `supabase/tests/teacher_dashboard_test.sql`).
