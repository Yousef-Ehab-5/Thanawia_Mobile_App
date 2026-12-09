# Final upgrade: migrations 43 to 51 (9 Dec 2026)

> **Superseded.** 43 to 51 were applied on 9 December. Migration 50 reached hosted in its **earlier** form (SHA-256 `828a656992226e82`), without the final conditions of section 1; those are now migration 52. Use [migration-readiness-52-54.md](migration-readiness-52-54.md).

**Approved by the owner** (8 December: 43 to 49; 9 December: 50 and 51, subject to the final SQL and security review). **Nothing is applied yet.** The hosted development project is still at migration 42. You run the backup and apply them.

**Do any of the nine open real bookings or annual registration? No.** The switch stays off, no class and no center is authorized.

## 1. Migration 50 and your final conditions

| Your condition | What 50 and the apps do |
|---|---|
| Students keep their bookings, agreed prices, schedules and the teacher and center information they need | Booked students keep reading the class, its periods and lectures when it is unlisted, in review or suspended (nothing private). The booking page shows the branch address |
| No newly edited, unapproved content or unapproved joining links | Content versioning does not exist, so editing is restricted instead: an **independent class that has ever been requested is locked** (details, times and link; the number of seats may change). A **suspended center cannot change its listing** (classes, times, periods, branches, profile). The joining link is **not given** while the class is not approved or the teacher is suspended or archived |
| Original cancellation rules for bookings made before the upgrade | They behave exactly as before. The new protection (promised first lecture, attendance) applies only to bookings made after |
| Waiting requests protected during moderation, with a clear status and expiry | The request is held until joining closes (unchanged if that has already passed), then expires. The student sees **Under review** with that time and can still cancel. An expired request is not revived |
| The last lecture cannot be cancelled by ordinary editing | Unchanged: it can be moved, not cancelled |

Each line has a local database test, except the Schedule label and the address line in the app (see section 3).

**Known limitations (accepted or for you to decide):**

* Independent classes have no single-lecture reschedule or cancel (accepted for now).
* A requested independent class cannot be corrected at all: a broken joining link cannot be replaced, and content taken down by an administrator cannot be repaired. The teacher creates a new class. New periods may still be added to an approved one; period names are not reviewed.
* Center classes have no approval step, so the freeze applies only while the **center** is suspended, not when a class is only unlisted or its teacher is suspended.
* A suspended center could still replace a photo **file** with a hand-made request: storage rules were deliberately not changed.
* Contact details of a hidden teacher or center are not shown to booked students (the address is).
* A lecture moved by a suspended center is recorded with a neutral reason; the center's own wording is not kept.
* The server refuses to confirm real requests under review; demo classes have no such check.

## 2. The nine files

All in `supabase/migrations/`. `db push` applies them in number order, each in its own transaction.

| # | File | SHA-256 (first 16) |
|---|---|---|
| 43 | `20261208000043_catalog_column_privacy.sql` | `3eb2df7d38175913` |
| 44 | `20261208000044_teacher_lifecycle.sql` | `62fe2394c2a31220` |
| 45 | `20261208000045_teacher_profiles_and_links.sql` | `c2b5a4fb239a66c6` |
| 46 | `20261208000046_independent_classes.sql` | `349fabda9eae03a4` |
| 47 | `20261208000047_class_booking_authorization.sql` | `5986725adead743f` |
| 48 | `20261208000048_registration_authorization.sql` | `2598787623b7e656` |
| 49 | `20261208000049_class_changes_and_booking_states.sql` | `b34a588aa474003f` |
| 50 | [20261209000050_booking_protection.sql](../../supabase/migrations/20261209000050_booking_protection.sql) | `828a656992226e82` |
| 51 | [20261209000051_public_moderation_columns.sql](../../supabase/migrations/20261209000051_public_moderation_columns.sql) | `d9436a4c98684a99` |

| # | Purpose |
|---|---|
| 43 | The public key can no longer read internal columns |
| 44 | Archive, restore, disconnect and safe deletion of teachers |
| 45 | Experience, qualifications, moderated https links |
| 46 | Private-group and online classes; teacher proposals |
| 47 | Each real class closed until a platform owner opens it |
| 48 | Annual registration authorized per center, separately |
| 49 | Safe changes to classes and periods |
| 50 | Booked terms and existing bookings protected (section 1) |
| 51 | Verification, suspension, archive and decision dates hidden from the public |

## 3. Verified locally (not on hosted)

* **Upgrade rehearsal** (`upgrade_test.py`): a database at 42 holding invented records (registration, booking, attendance with history, cash receipt, sign-in session, stored photo) then 43 to 51 one at a time. 279 existing rows in 35 tables unchanged; accounts, sessions, storage and storage rules unchanged; the booked student reads the same records; new tables empty; nothing real opened. The two hosted check files give no difference and all rows true.
* **No migration writes to accounts or files:** none of 43 to 51 changes anything in `auth` or `storage`, the cron jobs or the live-update publication (searched the SQL; the rehearsal confirms accounts and storage).
* **SQL tests:** all pass, also with Supabase-style default grants, where a missing revoke would show.
* **Two-connection races** (booking against edit, hold expiry, scans, receipts): pass. **Server tests:** catalog and booking groups pass.
* **Applications:** student app 2106 passed (63 skipped: need a local server); Center 64; Teacher 34; Admin 69 (2 skipped); shared kit 21; analyze clean.

Limits: invented data on local PostgreSQL 17, not a copy of your data. The applications have not run against an upgraded hosted project. No automated app test covers the Schedule's "Under review" label, the address line or the withheld-link note (the booking page's status and the link answer are covered).

## 4. Hosted state before (read only, 9 December)

History 1 to 42. 18 teachers, 10 centers, 24 branches, 40 classes, 42 accounts, 26 bookings, 26 periods, 110 lectures, 5 registrations, 5 attendance records, 2 cash receipts, 15 stored photos (about 0.5 MB, public buckets). Real booking switch `false`; no period without a lecture. Public API: 8 of 39 checks pass (internal columns still readable, as expected before 43). The schema equalled the files on 8 December.

## 5. Backup: what it covers, and is it enough

| Item | In the backup | Why this is enough |
|---|---|---|
| All Thanawia tables (public schema) | Dump, restored locally and row-counted to prove it | Everything the nine migrations touch |
| Photo files | Copied from their public addresses, sizes checked | Not changed by the migrations; copied for safety |
| Sign-in accounts and password hashes | **Not copied** | Not changed by the migrations. Fingerprints before and after prove it. Copying hashes would add a very sensitive file for no gain |
| Storage rules and buckets, cron jobs, publication | Not copied | Defined by the migration files in Git, unchanged by 43 to 51; rules and buckets are fingerprinted |

**So: enough to recover from these migrations. It is not a full disaster backup**: it cannot rebuild a lost project with its sign-in accounts. A full backup belongs to the production plan.

The dump holds personal data and the ticket signing key. It stays in `private\backups\` (ignored by Git). Do not e-mail or share it; delete it, with the photo folder, once you accept the upgrade.

## 6. Your commands

Before you start: close the apps and dashboards (a change during the backup stops it).

**Your password:** type it only when a prompt asks. Never put it after `-p` or `--password`, in an address, in an environment variable or in a file. The two scripts ask for it hidden, keep it only in memory and remove it. If the Supabase tool asks for it, type it at that prompt. If you do not have it, reset it in the Supabase dashboard (**Project Settings > Database**); the applications do not use it.

Step 1, install the new student app (start the emulator first). Older builds stop loading teachers and centers after 43; run the dashboards from this branch too.

```powershell
cd D:\Thanawia_app
C:\Developement\andriodsdk\platform-tools\adb.exe install -r build\app\outputs\flutter-apk\app-release.apk
```

Step 2, sign in, link and back up:

```powershell
cd D:\Thanawia_app
npx supabase@3.5.0 login
npx supabase@3.5.0 link --project-ref aqrbdpgqtdbzohkoyzbb
D:\Thanawia_tools\pg17\bin\pg_ctl.exe -D D:\Thanawia_tools\data -o "-p 54399" -l D:\Thanawia_tools\pg_run.log start
powershell -ExecutionPolicy Bypass -File tool\backup\backup_hosted_database.ps1
```

("already running" from `pg_ctl` is fine.) **Continue only if it ends with BACKUP VERIFIED.**

Step 3, preview:

```powershell
npx supabase@3.5.0 db push --remote --dry-run
```

**Continue only if it lists exactly the nine files of section 2**, 43 to 51, and nothing else.

Step 4, apply and verify:

```powershell
npx supabase@3.5.0 db push --remote --skip-vault
npx supabase@3.5.0 migration list --remote
powershell -ExecutionPolicy Bypass -File tool\backup\verify_hosted_upgrade.ps1
```

**Expected:** 51 migrations with the local and remote columns equal; then **UPGRADE VERIFIED** (39 counts and fingerprints the same, 15 checks `ok`, 39 of 39 public API checks). A yellow NOTE about booking states is acceptable: the hold-expiry job runs every 5 minutes.

Never add `--include-seed`, never run `config push` or `db reset`.

## 7. If something goes wrong

Stop, and send me the message (never the password).

1. **A migration fails:** that file changes nothing; earlier ones stay applied. The new apps work in that state.
2. **The verification reports a difference:** change nothing. I compare read-only; a difference can also be ordinary use of the apps between the two runs.
3. **Something misbehaves afterwards:** a new forward migration restores the earlier grant or function. There are no down scripts. Do not delete new tables once they hold records.
4. **Data damaged (only with your explicit approval):** restore the dump into an empty local database, find exactly which rows differ, and put back only those with a reviewed script. Never overwrite the whole hosted schema from the dump.

## 8. After UPGRADE VERIFIED

| Check | Who |
|---|---|
| Schema compared with the files (`supabase/checks/schema_fingerprint.sql`) and migration history | me, read only |
| Booking protection, per-class and registration authorization behaviour | Already tested with local fixtures. Writing tests are **not** run on hosted |
| Student app and the three dashboards load; teacher and center accounts see only their own records | you (checklist V) |
| [Your actions after the upgrade](manual-actions-after-43-49.md) | you |

The security review of 43 to 49 is in [security-review-43-49.md](security-review-43-49.md).
