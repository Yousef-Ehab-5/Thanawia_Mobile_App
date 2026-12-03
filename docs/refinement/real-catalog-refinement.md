# Real-catalog refinement (3 Dec 2026)

The owner paused Phase 9 (production provisioning; its code and documents are kept in `docs/production/` for later) and asked to keep refining Thanawia on the **existing hosted development project** and local applications, entering **real** centers, teachers, branches, classes and regions through the dashboards.

**This is not a production release.** The environment stays `development`; migration 36's irreversible production switch was **not** used; real bookings stay disabled; no purchase, deployment, push or new project happened.

## 1. Three configurations (do not confuse them)

| | **Real-catalog refinement** (now) | **Fixtures testing** (isolated) | **Production release** (paused) |
|---|---|---|---|
| Purpose | Enter and refine real data on the development project | Tests and design work with the fictional catalog | Real students and centers |
| Build setting | `CATALOG_MODE=real` (the default when a backend is configured) | `CATALOG_MODE=fixtures`, always explicit | `APP_ENV=production` |
| Backend | The existing hosted **development** project | The development project (shows everything) or no backend at all (in-memory world) | A separate production project (does not exist) |
| Fictional records (`is_demo`) | **Hidden everywhere** (database-enforced) | Shown, labelled "Demo" | Refused by the database (migration 36) |
| Demo fallback if the backend is down | **Never**: error, offline or empty state | In-memory demo world only when no backend is configured | Never |
| Simulated bookings, fictional notifications, fictional study books | **None** | Present | None |
| Real bookings | Disabled (safety gate unchanged) | Demo centers only (labelled simulation) | Disabled until the pilot approval |
| `bootstrap` verification | Accepted | Accepted (never in release builds) | Accepted only for a production project |

Commands (student app on the emulator; dashboards in Chrome):

```
flutter run --dart-define-from-file=env/development.json                     # real-catalog refinement
cd apps/center_dashboard && flutter run -d chrome --dart-define-from-file=../../env/development.json
flutter run --dart-define-from-file=env/development.json --dart-define=CATALOG_MODE=fixtures   # fictional fixtures, isolated
flutter run --dart-define=CATALOG_MODE=fixtures --dart-define=DEV_SIGNED_IN_DEMO=true          # in-memory world, no backend
```

`env/development.json` (git-ignored) now carries `"CATALOG_MODE": "real"`; `env/development.example.json` shows it. A build with **no backend and no `CATALOG_MODE=fixtures` refuses to start** with a message (the app never falls back to demo data by itself). `tool/build/verify_env_file.dart` checks the same rules.

## 2. How the isolation works (and what it covers)

**Server side (migration 38).** A request says it wants the real catalog with the header `x-thanawia-catalog: real` (the apps and dashboards send it automatically in real mode). `public.catalog_real_only()` reads it. Every table that has an `is_demo` column (12 today, found by name) gets a **restrictive** row-level-security policy: in real mode its fictional rows do not exist for anyone who reads through RLS: students, the anonymous visitor, and the Center and Teacher dashboards. Tables without the column follow their parent through the existing policies. The header can only **hide**; any other value or a malformed header changes nothing, so a spoofed header reveals nothing.

**The administrator functions** (security definer, so RLS does not apply to them) apply the same rule where they count and list: the overview, the attention queues, centers, teachers, branches, classes, registrations, bookings, and the report (`admin_report`).

**Not filtered** (documented limits): student and account counts (accounts are not flagged fictional; the eight disposable test accounts remain), the attendance overview and scan log, audit log, permissions and invitations, Supabase Realtime change signals (they are only refresh hints; the data read afterwards is filtered), and `admin_students`. These show test accounts' activity until the accounts are retired (the owner decides; nothing was deleted).

**Client side.** Real mode uses the server booking path only, switches the fictional study books and the center-staff console off, shows no "Demo" or "Test" sentences (`BookingNotices.real`), and never builds the in-memory world.

### Evidence (what was actually run)

| Check | Result |
|---|---|
| SQL test `supabase/tests/geography_and_real_catalog_test.sql` (rolled back): header on and off, spoofed and malformed headers, every `is_demo` table has the policy, administrator counts and lists | Passed; the whole local SQL suite passes |
| **Real PostgREST API (local):** anonymous requests with and without the header over the demo seed plus one real center, branch and teacher | Without the header 4 centers (3 fictional), 8 teachers, 13 classes, 6 branches; **with `x-thanawia-catalog: real`: 1 center, 1 teacher, 0 fictional classes, 1 branch, all real**; child tables follow their parents (schedule slots 15 to 0, class grades 20 to 0, teacher-center assignments 8 to 0); an unknown header value behaves like none; embedded classes of a real teacher exclude fictional ones |
| `test/supabase_integration/local_real_catalog_test.dart` (the app's own listings repository over the local API) | 4 of 4 passed: real catalog sees no fictional record, fixtures see everything, areas with Arabic names and the active flag load, a spoofed header only hides |
| Unit tests of the environment rules (`CATALOG_MODE`) and of `BookingNotices.real` (no "demo", "test", "fictional", "prototype", "simulat") | Passed |
| Hosted development project | **Not yet exercised for 37 and 38**: see `apply-migrations-37-38.md` |

## 3. Hosted development project state

Applied and verified: migrations 1 to 36 (36 applied by me through the connector on 3 Dec 2026; the migration history was corrected to the file version `20261203000036`; the environment is still `development`, the audit function lists the fictional data as expected, nothing else changed). **Migrations 37 (geography) and 38 (real-catalog mode) are NOT applied**: the connector declined them (it also declined 29 and 35 earlier, so nothing was retried or split). The owner applies them from the files with the Supabase CLI (`apply-migrations-37-38.md`); until then the apps still read areas through the old columns and the fictional records still show on the hosted project. After the owner applies them I run `supabase/checks/geography_real_catalog_check.sql` and the real-session checks.

## 4. What changed in the applications

* **Student app:** real-catalog configuration and verification; areas read from the database (kept on the device, refreshed every five minutes while open, so a new area appears with no update); area pickers search English and Arabic and show the student's own area even after it is switched off ("No longer offered"); the Explore filter keeps its approved chips up to 8 areas and becomes a searchable choice beyond that; Home, Explore and discovery search match Arabic and English area and governorate names; honest copy in real mode; a bug found by screenshot and fixed (Home kept saying "Choose area" when the list of areas arrived after the first draw).
* **Admin Dashboard:** new **Geography** section (`geography.md`); areas moved out of the Catalog page; real-only counts and lists; no fictional-record switches.
* **Center Dashboard:** the branch form offers the database's areas with search in both languages; a switched-off area is offered only to the branch that already has it.
* **Teacher Dashboard:** sends the real-catalog header.
