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

### Limitation: classes record no education system or track

A class (offering) records its subject and its grades (`offering_grades`), but not the education system (Thanaweya Amma, American, IGCSE...) or the track (science, mathematics, literary). A Thanaweya Amma science student and an IGCSE student in the same grade can therefore both see the same class.

**Proposed migration (not built; it changes the class form, so it waits for the owner):**
1. Two link tables, `offering_systems (offering_id, system_id)` and `offering_tracks (offering_id, track_id)`, with the same RLS as `offering_grades` (public read of published classes, writes only through the center functions).
2. **Backward compatible:** a class with no rows means "every system" / "every track", so all existing classes keep matching everyone; nothing is rewritten.
3. `center_save_offering` gains two optional arrays; the Center Dashboard's class form offers them (default: none chosen).
4. The student app's search engine matches a class when its list is empty or contains the student's system and track; the shared contract tests and the demo world get cases for both.
5. The inactive-choice trigger is extended to the two tables; the Admin Dashboard's catalog "used by" counts include them.

## Known limits

- Hosted Supabase has not been touched: the migration and seed are for the owner to run (checklist F).
- No real photographs yet: teachers and centers show the illustrated placeholder until an image is uploaded; failures and slow loads fall back to the placeholder.
- The registration, booking and Schedule simulation still uses the in-memory demo world over the same record IDs.
- Contact numbers exist in the schema but the seed has none (demo listings never carry them).
