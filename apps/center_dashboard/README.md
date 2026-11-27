# Thanawia Center Dashboard (Flutter Web)

For educational center staff: review booking requests and annual registrations sent from the Thanawia student app, and see the seats each class period has through Thanawia. Architecture: `docs/decisions/ADR-002-management-apps.md`.

It uses the **same Supabase project and server functions** as the student app: an account sees a center only with an active `center_owner` or `center_staff` row in `role_grants`, and every decision is checked again on the server.

## Run it

From this folder (`apps/center_dashboard`), with the git-ignored `env/supabase.json` of the repository (publishable key only):

```
flutter pub get
flutter run -d chrome --dart-define-from-file=../../env/supabase.json
```

or build and serve it:

```
flutter build web --no-web-resources-cdn --dart-define-from-file=../../env/supabase.json
python -m http.server 8080 --bind 127.0.0.1 --directory build/web
```

then open http://127.0.0.1:8080. `--no-web-resources-cdn` serves the Flutter renderer from the build instead of a CDN.

## Test

```
flutter analyze
flutter test
```

The widget tests run the dashboard over the student app's in-memory demo world (no server). The hosted journey (student requests on the phone, the center accepts or rejects here, the student sees the result) is in the milestone report and `docs/manual-verification-checklist.md`.

## Accounts

Development only: a center operator account is a normal account plus a `role_grants` row for **demo centers only**, created by Claude through the development database (see the checklist). Real centers get staff accounts only through the Admin Dashboard phase.
