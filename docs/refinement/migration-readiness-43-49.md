# Migration readiness report: 43 to 49 (8 Dec 2026)

**Decision needed from you:** apply these seven migrations to the hosted **development** project, or not. Nothing has been applied.

**New since your message:** you asked about 43 to 48. Completing class editing and the security review needed a seventh, **49**.

**Do any of them enable bookings or annual registration? No.** The global switch stays off, no class and no center is authorized, and both new authorization tables start empty. This was tested on a local database holding records (below).

## 1. Files

All in `supabase/migrations/`. Apply in number order; each depends on the ones before it, and on 1 to 42. Each file is one transaction: it applies completely or not at all. If a later one fails, the earlier ones stay applied.

| # | File | SHA-256 (first 16) |
|---|---|---|
| 43 | `20261208000043_catalog_column_privacy.sql` | `3eb2df7d38175913` |
| 44 | `20261208000044_teacher_lifecycle.sql` | `62fe2394c2a31220` |
| 45 | `20261208000045_teacher_profiles_and_links.sql` | `c2b5a4fb239a66c6` |
| 46 | `20261208000046_independent_classes.sql` | `349fabda9eae03a4` |
| 47 | `20261208000047_class_booking_authorization.sql` | `5986725adead743f` |
| 48 | `20261208000048_registration_authorization.sql` | `2598787623b7e656` |
| 49 | `20261208000049_class_changes_and_booking_states.sql` | `b34a588aa474003f` |

## 2. What each one does

| # | Purpose | Schema | Permissions and rules | Needs |
|---|---|---|---|---|
| 43 | Stop the public key reading internal columns | none | Column-level read grants on teachers, centers, classes, teacher-center assignments and booking settings. **Columns added later are hidden until granted.** | 1 to 42 |
| 44 | Archive, restore, disconnect, safe permanent delete of teachers | Archive columns on teachers; triggers that refuse new work for an archived teacher | Administrator functions; only `archived_at` is public | 43 |
| 45 | Experience, qualifications, modes; moderated https links | Tables `teacher_profile_details`, `teacher_links` | Public reads approved links and details of published teachers; writes only through functions | 44 |
| 46 | Private-group and online classes; teacher proposals | Tables `class_details`, `class_private`, `class_proposals`; price unit "per course"; `my_ticket` wrapped | `class_private` (address, join link, payment text) readable only through functions for confirmed students | 45 |
| 47 | Each real class closed until a platform owner opens it | Tables `teacher_agreements`, `class_booking_authorizations`, `class_booking_events` (append-only) | Replaces the real-booking gate, group settings validation and seat availability; wraps `decide_booking` | 46 |
| 48 | Annual registration authorized per center | Table `center_registration_authorizations` | Replaces `registration_open_for` | 47 |
| 49 | Safe changes to classes and periods; booking state per class; review authorship | Column `class_proposals.base`; table `review_authorship` | Seat availability can no longer be called directly; adds `class_booking_states`; replaces or wraps the proposal, period, class and schedule functions | 48 |

## 3. Effect on existing records

* No existing row is changed or deleted. The one data step: 49 fills the new `base` column of class proposals still waiting (a table that 46 creates, so it is empty at that moment on hosted).
* Demo classes and centers behave as before.
* Real classes and real center registration are closed afterwards, as they are today.
* Existing registration policies and fees are kept.
* Visible change at once: students and visitors can no longer read the hidden columns.

**Tested:** `python supabase/local-postgres/upgrade_test.py` builds a throw-away database at migration 42 with demo data, real catalog rows, an account link, an enabled real registration policy, a suspended teacher and a confirmed demo registration and booking, then applies 43 to 49 one at a time. Result: **passed**; 273 existing rows in 32 tables unchanged, new tables empty, seat availability unchanged, nothing real opened. This is invented data on local PostgreSQL 17, not a copy of your hosted data.

## 4. Compatibility and required app versions

* **Required:** builds made from the current head of `prototype-and-accounts` (student app and all three dashboards).
* Older builds read whole rows of teachers, centers, classes and booking settings. **After 43 they stop loading the catalog.** Replace every installed copy first.
* The new builds also work before the migrations: booking states stay hidden and the new dashboard actions say a database update is needed.

## 5. Security implications

Closes an exposure that exists on hosted **today**: with the public key, anyone can read account IDs, verification notes, suspension reasons and agreement references of published records. Apply 43 even if you postpone features (it can be applied alone, after the new builds are installed). Full review: [security-review-43-49.md](security-review-43-49.md).

## 6. Backup before applying

The free development project has no backup you can rely on, so make one. It reads only. Take the **Session pooler** connection details from the Supabase dashboard (**Connect**). Type the password when asked; do not put it in the command or send it to me.

```powershell
cd D:\Thanawia_app
New-Item -ItemType Directory -Force private
& "C:\Program Files\PostgreSQL\18\bin\pg_dump.exe" -h <pooler host> -p 5432 -U postgres.aqrbdpgqtdbzohkoyzbb -d postgres -W --schema=public --format=custom --file=private\hosted-before-43.dump
& "C:\Program Files\PostgreSQL\18\bin\pg_restore.exe" --list private\hosted-before-43.dump | Select-String "TABLE DATA" | Measure-Object
```

The count should be in the dozens and the file not empty. `private\` is git-ignored; the file contains personal data of your test accounts, so keep it off shared drives.

* It covers the `public` schema, which is all these migrations touch. It does not contain sign-in accounts or stored photos.
* The same command was tried on the local database. **Neither it nor a restore has been tried on hosted.**

## 7. Recovery

1. A migration that fails changes nothing (its own transaction). Stop and send me the error.
2. Something misbehaves afterwards: we write a new forward migration that restores the earlier grant or function. There are no down scripts. Do not delete the new tables once they hold records.
3. Undoing 43 would expose the internal columns again; prefer updating the app that fails.
4. Restoring the dump overwrites data. It is a last resort and only with your explicit approval.

## 8. Apply (only after you approve)

First run `supabase/checks/migrations_43_49_counts.sql` in the SQL editor and keep the result.

```powershell
cd D:\Thanawia_app
npx supabase@latest login
npx supabase@latest link --project-ref aqrbdpgqtdbzohkoyzbb
npx supabase@latest db push --remote --dry-run
```

The dry run must list **exactly** the seven files above. Otherwise stop.

```powershell
npx supabase@latest db push --remote
npx supabase@latest migration list --remote
```

Never add `--include-seed` and never run `supabase config push`.

## 9. Verification afterwards

| Step | Who | Expected |
|---|---|---|
| `supabase/checks/migrations_43_49_counts.sql` again | you | Same as before |
| `supabase/checks/migrations_43_49_after_check.sql` | you or me | 9 rows, all `true` |
| Compare the schema with the files (`supabase/checks/schema_fingerprint.sql`) | me | No unexplained difference |
| Public-key requests for hidden columns | me | Refused; catalog still loads |
| Rolled-back SQL tests on hosted | me, or you if the connector declines | Pass |
| Student app and three dashboards | you (checklist U) | Load and keep the page on refresh |

Both check files were run on the upgraded local database: all rows true. They have not been run on hosted.
