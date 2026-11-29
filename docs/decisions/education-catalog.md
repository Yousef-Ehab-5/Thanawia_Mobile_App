# Education catalog on Supabase (milestone "Real Education Catalog")

| | |
|---|---|
| Date | 25 Nov 2026 |
| Status | Built on branch `prototype-and-accounts`. Verified on a local PostgreSQL 17 with stubbed Supabase schemas (not on the hosted project); the hosted steps are in `docs/manual-verification-checklist.md` section F |
| Migration | `supabase/migrations/20261125000005_education_catalog.sql` (rollback `supabase/rollbacks/20261125000005_rollback.sql`) |
| Seed | `supabase/seed/dev_demo_catalog.sql` (synthetic, generated; removal `remove_dev_demo_catalog.sql`) |

## What exists

| Need | Where |
|---|---|
| Real teachers | `teachers` (name, main subject, about, photo path, status, `is_demo`, optional `account_id`) |
| Real centers and branches | `centers`, `branches` (area, address, opening information, verification date, status, `is_demo`) |
| Teachers at several centers | `teacher_center_affiliations` (teacher, center, `pending`/`active`/`ended`) and `offerings`; a published in-person offering needs an **active** assignment to the branch's center (trigger) |
| Subjects, grades, tracks | `subjects`, `offering_grades` (grades per offering), `track_subjects` (which subjects a branch/track sees; the table that was in `subject_scope.dart`), plus the existing `grades`, `areas`, `academic_tracks`, `track_options` |
| Prices and schedules | `offerings.price_piasters/price_unit/price_verified_on` (all or none), `schedule_slots` (weekday, times, validity), `offerings.verified_on` (slots need it) |
| Contacts | `contact_channels` (one owner each; international format; never for demo owners) |
| Photographs | Storage buckets `teacher-photos` and `center-photos` (public read, 2 MB, jpeg/png/webp); objects named `<teacher or center id>/<file>`; the app builds the public address from the path (`CatalogImageUrls`); upload policies by role |
| Search and filtering | The database returns the published catalog (row level security); the shared engine `SnapshotListingsRepository` filters, matches and sorts (S05 rules). See "Decision: search" |
| Demo vs real | every row has `is_demo`; the seed is `is_demo = true` only; the app labels per record |

## Security

Public read of **published** records only: a branch only while its center is published, an offering only while its teacher and branch are. No insert, update or delete policy exists and the privileges are revoked (hosted Supabase may grant new tables to the API roles by default). Anonymous callers cannot read `role_grants`. Tested in `supabase/tests/catalog_test.sql`, and a mutation check showed the test fails when RLS is switched off, when the branch rule is weakened, and when a write grant is added.

## Built for the portals (E0 to E3)

- `role_grants(account_id, role, center_id | teacher_id, status, granted_by)`: roles `thanawia_admin`, `center_owner`, `center_staff`, `teacher`; the scope must match the role; one active grant per account, role and scope. **This resolves E-D1** of `ecosystem-roadmap.md`: one general table (the `staff_roles` of hard rule 7 is this table). Roles are never read from user metadata and nobody can write a grant through the API.
- Helper functions `is_admin()`, `is_center_member(center_id)`, `is_teacher_account(teacher_id)` (security definer, answer only about the caller).
- Members read their own center's or teacher's unpublished records (centers are isolated from each other; tested with two centers). Storage: a center member may upload only into their own center's folder, a teacher only into their own folder.
- `teachers.account_id` links a teacher profile to a sign-in account for the Teacher Management Portal.
- **Not yet built, by design:** write functions for the portals (status changes, publishing), the audit log, invitations. They come with E0 to E3.

## Decision: search

The catalog for a pilot area is tens to hundreds of records, so the app reads the published catalog once (cached five minutes, stale copy kept while offline) and the **same engine** the demo uses filters it. That keeps matching and sorting identical in demo and real mode (proved by a test over the real database output) and avoids a request per keystroke. When the catalog outgrows this, the search moves into a database function behind the same `ListingsRepository` interface, with the engine's tests as the specification.

## Catalog administration (Phase 6, 28 Nov 2026)

Platform owners manage areas, education systems, grades, tracks, the grade-track options, subjects, the subjects of each track and academic years in the Admin Dashboard (`admin_save_catalog`, `admin_set_catalog_active`). Nothing is deleted: an item is turned off (`active = false`). A trigger (`refuse_inactive_choices`, migration 16) refuses **new or changed** references to an inactive item in student profiles, classes, class grades and branches, while existing records keep it.

### Class classification (Phase 7A, 29 Nov 2026, migration 21)

Built, replacing the earlier proposal. A class names its **education system**, **grades** (as before), **track scope** (`none`: the grades have no tracks in that system; `all`: every track; `listed`: the tracks in `offerings.track_ids`), **subject** and **academic year**. The tracks are an array column, not a link table: editing them needs no row deletion and every id is validated on write.

**Rules come from the catalog tables only** (`class_classification_problem`): the system, grades, subject and year must be active (the year not ended); tracks are required exactly when a chosen grade has track options in the system (`track_options`); a listed track must be an option of a chosen grade, and each chosen grade with tracks gets at least one; the subject must be on each listed track's subject list (`track_subjects`), and a track with no list (today: Thanaweya Amma "Scientific", Secondary 2) allows any subject. The dashboards' forms apply the same rules from `class_catalog()` (shared code: `packages/thanawia_dashboard_kit/lib/class_catalog.dart`); the server checks everything again.

**Legacy classes are never guessed.** A class saved before migration 21 keeps `system_id` null ("Needs classification"). A listed one stays listed and keeps matching every student, as before. It is classified by its center (the class form requires a classification at the next save) or by an administrator in the Admin Dashboard (Classes → Needs classification), with a reason recorded in the audit log; suggestions (systems and the tracks that fit its subject) are hints only. A class can be listed again only with a valid classification (`center_set_offering_status` refuses `not_classified`).

**Students:** classes whose system, grade and track match the student's come first in Home recommendations and in Explore's "Most relevant" and "Recently verified" orders; explicit orders (price, name) stay as chosen. "Classes for my studies" (Explore filters) hides classes classified for other studies; unclassified classes stay (they may fit). Exploring other options stays possible. The teacher profile shows each classified class's "For: …" line and whether it matches. Which subjects a track sees on Home now comes from `track_subjects` on the server; the bundled table (`lib/data/catalog/subject_scope.dart`) is used only by the fictional demo world and when the server list is unavailable.

**Academic year:** a class names the year it runs in. Booking periods are not yet checked against the year's dates (documented limit).

## Known limits

- Hosted Supabase has not been touched: the migration and seed are for the owner to run (checklist F).
- No real photographs yet: teachers and centers show the illustrated placeholder until an image is uploaded; failures and slow loads fall back to the placeholder.
- The registration, booking and Schedule simulation still uses the in-memory demo world over the same record IDs.
- Contact numbers exist in the schema but the seed has none (demo listings never carry them).
