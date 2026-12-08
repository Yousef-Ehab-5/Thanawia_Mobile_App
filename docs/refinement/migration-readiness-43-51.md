# Final upgrade: migrations 43 to 51 (9 Dec 2026)

**Approved by the owner** (8 December: 43 to 49; 9 December: 50 and 51, subject to the final SQL and security review). **Nothing is applied yet.** The hosted development project is still at migration 42. You run the backup and apply them.

**Do any of the nine open real bookings or annual registration? No.** The switch stays off, no class and no center is authorized.

## 1. What the final review changed in migration 50

Please read these: they are **new since the version you saw**. All follow your rules; each has a local test.

| Found | Fixed in 50 |
|---|---|
| A student with a booking lost the class, its periods and lectures as soon as it was unlisted or sent to review, and the app could not load their bookings | Booked students keep reading what they booked (nothing private) |
| A waiting request ran out while Thanawia was reviewing or had suspended, because it could not be confirmed | It is held until joining closes; the student can still cancel; an expired one is not revived |
| Moving the first lecture earlier shortened the time to cancel | The lecture time promised when the seat was requested still counts; someone who has attended asks the center |
| Every lecture of a period could be cancelled, which the apps cannot display | The only lecture left can be moved, not cancelled (**all** periods) |

Two choices to check:

* A booked student now still sees an unlisted class, including a title or description edited but not yet re-approved, and the name of a suspended teacher or center.
* Bookings made **before** the upgrade have no promised time; they keep the earlier rule.

Not built (say if you want them): single-lecture reschedule or cancel for **independent** classes; holding back an edited join link until re-approval (confirmed students see a new link at once).

Already met by 43 to 50 and checked: lecture moves need a reason, are recorded and signalled to booked students (in the app only); independent classes need approval again after material edits; price, weekly times and payment instructions are locked while booked.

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
* **Applications:** student app 2104 passed (63 skipped: need a local server); Center 64; Teacher 34; Admin 69 (2 skipped); shared kit 21; analyze clean.

Limits: invented data on local PostgreSQL 17, not a copy of your data. The applications have not run against an upgraded hosted project.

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
