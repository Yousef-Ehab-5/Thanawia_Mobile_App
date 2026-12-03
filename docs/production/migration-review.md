# Review of migrations 1 to 36 for a clean production database

Reviewed 3 Dec 2026, file by file, before they are applied to production. Question asked of each: **does it insert, assume or depend on data that must not exist in production?**

## 1. Method

1. Searched every migration for `insert into` (data written at migration time), `is_demo`, fixture prefixes (`demo-`, `rh-`), test domains, e-mail addresses, URLs, the development project reference, secrets, extensions and `alter database`.
2. Applied migrations 1 to 36 in order to a **clean local PostgreSQL** (no seed, no tests), promoted it with `01_mark_production.sql`, and counted every business table.

## 2. Findings

| Kind | Where | Verdict |
|---|---|---|
| Reference data inserted | M1: 3 areas, 2 education systems, 3 grades, 8 tracks, 13 track options. M5: 6 subjects, 22 track-subject links. M6: 2 academic years (2026-2027, 2027-2028) | **Required reference data; no person, center or teacher.** Needs your confirmation of content (§3) |
| Single configuration rows | M29: `platform_flags` (real bookings **off**). M31: `ticket_keys` (the QR signing secret is **generated in each database** with `gen_random_bytes`, so production never shares the development key) | Correct and project-specific |
| Storage | M5: two public buckets `center-photos`, `teacher-photos` (2 MB, JPEG/PNG/WebP), and role-restricted write policies | Required |
| Backfills over existing rows | M28 (an `account_profiles` row for every existing account), M29 (`teacher_subjects` from teachers) | **No-ops on an empty database** (no accounts, no teachers) |
| Other `insert into` statements | Inside functions and triggers (registrations, bookings, audit, events, receipts, grants...) | Run only when someone uses the application; not at migration time |
| Fictional rows (`is_demo = true`) | **None.** The only mentions are comments and M36's refusal rule | Clean |
| Fixture ids, test domains, e-mail addresses, URLs, secrets, the development project reference | **None** in any migration (the only URL-like text is a `https://` pattern check on a website column) | Clean |
| Extensions, `alter database`, cron jobs | None. Scheduled jobs are deliberately outside the migrations (`supabase/schedules/maintenance_cron.sql`, run by you after M27) | Clean |
| Demo and test data sources | `supabase/seed/*`, `supabase/tests/*`, `supabase/local-postgres/test_support.sql`, `supabase/dev/*` | **Never applied to production.** The CLI is never given `--include-seed`; `supabase/config.toml` configures no seed. Migration 36 would refuse the rows anyway |
| Development auth settings | `supabase/config.toml` (confirmation off, a development redirect) | **Local only. Never run `supabase config push` against production** |

## 3. Reference data you must confirm (it was a draft)

Two items in the migration comments say "a first draft, to be confirmed by the owner (D8)". They are real education facts, not fictional people, but they are **assumptions until you confirm them**:

| Data | Today | Confirm |
|---|---|---|
| Areas | Shoubra, Shoubra El Kheima, Ain Shams (the pilot area) | Is this the pilot area? More areas are added later by an administrator in the Catalog (not SQL) |
| Education systems, grades | Thanaweya Amma, Egyptian Baccalaureate; Secondary 1 to 3 | Correct names |
| Tracks and which grade offers them | Thanaweya Amma: Scientific, Literary (Secondary 2); Science, Mathematics, Literary (Secondary 3); four Baccalaureate tracks | Correct against the current Ministry structure |
| Subjects | Physics, Chemistry, Math, English, Arabic, Biology (6) | Complete enough for the pilot? |
| Subject-by-track table (22 links) | A first draft | Correct (this decides which subjects a student of each track sees) |
| Academic years | 2026-2027 (1 Sep 2026 to 31 Aug 2027), 2027-2028 | Dates |

Anything you change afterwards is done in the Admin Dashboard (Catalog), which records it in the audit log. If you want any value changed **before** production, tell me and I will change the migration (a clean project has no data to migrate).

## 4. Evidence (clean local database, migrations 1 to 36, then `01_mark_production.sql`)

Promotion **accepted**; `production_data_audit()` returned **no rows**; centers 0, branches 0, teachers 0, classes 0, booking periods 0, registrations 0, bookings 0, attendance 0, receipts 0, role grants 0, accounts 0, account profiles 0; areas 3, systems 2, grades 3, tracks 8, track options 13, subjects 6, track-subject links 22, academic years 2, buckets 2; real bookings **off**. (Local PostgreSQL, not Supabase: the hosted checks are step 16 of `phase-9-runbook.md`.)

## 5. Conclusion

Migrations 1 to 36 are safe to run unchanged on a clean production project. No migration inserts fictional content. The risk that remains is operational (running a seed, a test script or `config push` against production): the runbook forbids each, and the database itself refuses fictional rows once marked production.
