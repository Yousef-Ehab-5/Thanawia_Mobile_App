# Migration readiness report: 43 to 49 (8 Dec 2026)

**Approved by the owner (8 December)** for hosted integration, after the preflight, backup and recovery checks. **Not yet applied:** the backup needs the database password, so you run it, then the commands in section 8.

**New since your message:** you asked about 43 to 48. Completing class editing and the security review needed a seventh, **49**.

**Do any of them enable bookings or annual registration? No.** The global switch stays off, no class and no center is authorized, and both new authorization tables start empty. This was tested on a local database holding records (below).

## Preflight results (8 December, read only)

| Check | Result |
|---|---|
| Linked project | `aqrbdpgqtdbzohkoyzbb`, name Thanawia, Frankfurt, PostgreSQL 17, healthy; the same ref as `env/supabase.json`; environment `development` |
| Migration history | Exactly 1 to 42; the 42 version numbers equal the local file names |
| Schema at 42 | Equal to a local build from the files in every kind of object (241 functions, 62 policies, 67 triggers and so on). One known difference: the written form of the `ticket_keys.secret` default |
| Pending | Exactly 43 to 49 in `supabase/migrations/`; SHA-256 prefixes match the table below. The proposed 50 and 51 are in `supabase/proposed/`, where `db push` does not look |
| Real bookings | Switch off; 0 real classes with bookings enabled; 0 real periods; 0 real bookings |
| Real annual registration | **Closed:** 0 real centers open, 0 real registrations. Three real policies are marked enabled but have no effect while the gate is closed |
| Records to be kept | 18 teachers (7 real), 10 centers (3 real), 24 branches, 40 classes (13 real), 42 accounts |
| Public API today | 8 of 30 checks pass: the internal columns are still readable, as expected before 43 |
| Upgrade rehearsal | `upgrade_test.py` passed again |

Baseline to compare after applying (`supabase/checks/migrations_43_49_counts.sql`, read 8 December):

| Item | Value | Item | Value |
|---|---|---|---|
| teachers | 18 | ids: teachers | `961efb3a5cf129da016166330223264d` |
| centers | 10 | ids: centers | `0039e86c718b7c1ab53c5726d44d81a5` |
| branches | 24 | ids: branches | `34e163b09ee5ad87d68d8dc1acf7b874` |
| classes | 40 | ids: classes and prices | `3d540a2d9c2677ac7e6116a0c09948a9` |
| weekly times | 39 | ids: weekly times | `0aebf432b399252f99e6bb5333243c09` |
| accounts | 42 | ids: accounts | `d93a3cca20c205121bb9d2f573e6db17` |

Also: booking periods 26, booking settings 25, bookings 26, registrations 5, registration policies 8, teacher-center assignments 21, role grants 36, student profiles 23, real booking switch `false`.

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

* **Required:** builds made from the current head of `prototype-and-accounts` (student app and all three dashboards). Rebuild and install them **before** applying.
* **Older student app builds:** after 43 they ask for columns they may no longer read, so teachers and centers **stop loading**.
* **Older Center Dashboard builds:** the center profile stops loading for the same reason. Older Admin and Teacher Dashboards keep their old screens but have none of the new actions. Replace all four.
* The new builds also work before the migrations: booking states stay hidden and the new actions say a database update is needed.
* The new builds work with or without the proposed 50 and 51.
* Evidence for "compatible": the server tests run on a database at 49 (and again with 50 and 51), and the three dashboards were run against a local build at 49. They have **not** run against the upgraded hosted project yet.

## 5. Security implications

Closes an exposure that exists on hosted **today**: with the public key, anyone can read account IDs, verification notes, suspension reasons and agreement references of published records. Apply 43 even if you postpone features (it can be applied alone, after the new builds are installed). Full review: [security-review-43-49.md](security-review-43-49.md).

## 6. Backup before applying (you run it)

The free development project has no backup you can rely on. The script reads only, asks for the database password without showing or saving it, writes to `private\backups\` (ignored by Git), then **restores the file into a throw-away database on this computer and compares the row count of every table**.

```powershell
cd D:\Thanawia_app
npx supabase@latest login
npx supabase@latest link --project-ref aqrbdpgqtdbzohkoyzbb
D:\Thanawia_tools\pg17\bin\pg_ctl.exe -D D:\Thanawia_tools\data -o "-p 54399" -l D:\Thanawia_tools\pg_run.log start
powershell -ExecutionPolicy Bypass -File tool\backup\backup_hosted_database.ps1
```

("already running" from `pg_ctl` is fine.) It must end with **BACKUP VERIFIED**. If it says anything else, stop and send me the message (never the password).

* The database password is the one set when the project was created. If you do not have it, you can reset it in the Supabase dashboard (**Project Settings > Database**); the applications do not use it.
* Covers the `public` schema, which holds every Thanawia record. Not included: sign-in accounts and passwords, and photo files in Storage. Migrations 43 to 49 change neither.
* The file holds personal data. Keep it on this computer; delete it when the integration is accepted and you no longer need a way back.
* Tested against the local database (58 tables restored, counts equal). Not yet run against hosted.

## 7. Recovery

1. **A migration fails:** it changes nothing (its own transaction); earlier ones stay applied. Stop and send me the error. The new apps work in that state.
2. **Something misbehaves afterwards:** we write a new forward migration that restores the earlier grant or function. There are no down scripts. Do not delete the new tables once they hold records.
3. Undoing 43 would expose the internal columns again; prefer updating the app that fails.
4. **Data damaged (last resort, only with your explicit approval):** restore the backup into an empty database on this computer first, find exactly which rows differ, and put back only those with a reviewed script. Overwriting the whole hosted schema from the dump would lose everything entered after it and is not a routine step; we would write that procedure together when needed.

## 8. Apply (you run it; after BACKUP VERIFIED and with the new apps installed)

```powershell
cd D:\Thanawia_app
npx supabase@latest db push --remote --dry-run
```

The dry run must list **exactly** the seven files of section 1. Otherwise stop.

```powershell
npx supabase@latest db push --remote
npx supabase@latest migration list --remote
python supabase\checks\hosted_public_api_check.py
```

Expected from the last command: **30 of 30 checks passed**. Then tell me, and I run the read-only comparisons of section 9. Never add `--include-seed` and never run `supabase config push`.

I did not apply them myself: the verified backup comes first and needs your password, and applying through the connector would mean retyping seven files instead of sending the reviewed ones.

## 9. Verification afterwards

| Step | Who | Expected |
|---|---|---|
| `supabase/checks/migrations_43_49_counts.sql` again | you | Same as before |
| `supabase/checks/migrations_43_49_after_check.sql` | you or me | 9 rows, all `true` |
| Compare the schema with the files (`supabase/checks/schema_fingerprint.sql`) | me | No unexplained difference |
| `python supabase/checks/hosted_public_api_check.py` | you or me | 30 of 30 |
| Rolled-back SQL tests on hosted | me, or you if the connector declines | Pass |
| Student app and three dashboards | you (checklist U) | Load and keep the page on refresh |

The two SQL check files were run on the upgraded local database: all rows true. After checks have not run on hosted yet.

## 10. Two further proposals, awaiting your approval (not part of 43 to 49)

Read the exact files. Neither is applied anywhere; neither is in `supabase/migrations/`.

| # | File | What it does |
|---|---|---|
| 50 | [20261209000050_booking_protection.sql](../../supabase/proposed/20261209000050_booking_protection.sql) | Blocks changes to booked terms through the center, branch, policy and administrator paths too, and adds teacher, meeting address, platform and payment instructions to the independent-class rule |
| 51 | [20261209000051_public_moderation_columns.sql](../../supabase/proposed/20261209000051_public_moderation_columns.sql) | Hides verification, suspension, archive and decision dates from visitors and ordinary accounts |

**Why 50 is needed:** with 43 to 49 alone, protection covers independent classes and teacher proposals only. A center can still change the price, weekly times, teacher, branch or address of a booked class. No real class can be booked today, so there is no exposure yet. **Apply 50 before opening any real booking.**

What 50 blocks while a confirmed booking or an unexpired request exists: price and type of the booked period; fewer seats or capacity than taken; weekly times; teacher; branch; subject and classification (adding a grade is allowed); the way and place of teaching; the branch's area, address and map position; for independent classes also the meeting address, platform and payment instructions; adding a registration requirement to a waiting request; a longer cancellation notice.

What stays allowed: names, titles, descriptions, join link, opening information, the class list price, new periods with new prices, more seats, more grades, a shorter cancellation notice, closing bookings.

Choices I made that you may want to change:

* **Moving or cancelling one lecture stays possible** for a center (the existing action, with a required reason that students see). It is not ordinary editing. Say if you want it blocked too.
* **Weekly times stay locked while any booking is live**, including for later periods: different times mean creating a new group.
* **Payment instructions are locked** for booked independent classes, so a wrong payment number cannot be corrected there; tell students directly, or ask me for a reviewed correction path.
* An independent class edited in an allowed way (title, description, join link) still returns to draft for review, as in 46; waiting requests cannot be confirmed until it is approved again.
* No rescheduling workflow was built.

Tests with 50 and 51: all SQL tests; booking-against-edit races on two real connections in both orders (the same test fails without 50); the 43 server tests.

```powershell
cd D:\Thanawia_app
$env:THANAWIA_PROPOSED="supabase/proposed/20261209000050_booking_protection.sql,supabase/proposed/20261209000051_public_moderation_columns.sql"
python supabase\local-postgres\run_sql.py all
python supabase\local-postgres\run_server_tests.py
python supabase\local-postgres\run_sql.py reset
python supabase\proposed\tests\booking_protection_concurrency.py
Remove-Item Env:THANAWIA_PROPOSED
```

On approval I move the file(s) into `supabase/migrations/`, update the upgrade rehearsal, and you apply them with the same backup and `db push` steps.
