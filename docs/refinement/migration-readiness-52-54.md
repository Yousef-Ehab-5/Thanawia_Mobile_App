# Upgrade: migrations 52 to 54 (9 Dec 2026)

**Not applied.** Hosted is at migration 51. You back up and apply these yourself. **Do this before switching any real booking on.**

**Do they open anything? No.** The platform switch stays off, no class and no center is opened, no existing record is rewritten.

## 1. Why 52 exists: your final conditions are not on hosted yet

Checked read only on 9 December: hosted matches the files for 1 to 51, but **migration 50 was applied in the form it had before your final conditions**. Missing today: the lock on requested independent classes, the freeze of a suspended center's listing, the withheld joining link, the earlier cancellation rule for older bookings, and the "Under review" status. No real class can be booked, so no student is affected. Migration 50 is not edited; 52 adds exactly the difference (a local build of "applied 50 then 52" has the same schema as the final 50 you approved). The limitations listed in section 1 of the [earlier guide](migration-readiness-43-51.md) still apply.

## 2. The three files

| # | File | SHA-256 (first 16) | Purpose |
|---|---|---|---|
| 52 | `20261209000052_booking_protection_conditions.sql` | `b36580b87f81c0b1` | Your final booking-protection conditions |
| 53 | `20261209000053_booking_settings.sql` | `45ec8893cf5e19ec` | Platform-owner booking switch with history; fuller class checklist |
| 54 | `20261209000054_link_platforms.sql` | `fcac4a6cac67cafe` | Telegram links; which learning platform a link is |

All in `supabase/migrations/`, each in one transaction. 54 replaces three functions and widens one check on `teacher_links`; saved links keep their address, name and review state.

## 3. Verified locally (not on hosted)

* **Rehearsal** from 51 to 54 on invented records (confirmed registration and booking, attendance, receipt, teacher link, session, photo): 280 existing rows unchanged, accounts and storage unchanged, nothing real opened, the hosted check files pass (40 fingerprints, 16 checks).
* **Your two scripts**, run on a local stand-in of this upgrade: BACKUP VERIFIED, then UPGRADE VERIFIED (the public API step runs only against hosted).
* **SQL tests** (also with Supabase-style default grants), server tests and both two-connection race tests pass.
* **Applications:** student app 2111 passed (63 skipped: need a local server); Center 64; Teacher 34; Admin 74 (2 skipped); kit 23; analyze clean.

Limits: local PostgreSQL with invented data. The new Admin Dashboard screens are covered by widget tests; they were not opened in a browser with an administrator session.

## 4. Your commands

Close the dashboards first. Type your database password only when a prompt asks; never after `-p` or `--password`, in an address, a variable or a file.

**The backup folder `private\backups\` is empty**, so there is no copy from the last upgrade. Do not skip step 1.

Step 1, back up (**continue only if it ends with BACKUP VERIFIED**):

```powershell
cd D:\Thanawia_app
D:\Thanawia_tools\pg17\bin\pg_ctl.exe -D D:\Thanawia_tools\data -o "-p 54399" -l D:\Thanawia_tools\pg_run.log start
powershell -ExecutionPolicy Bypass -File tool\backup\backup_hosted_database.ps1
```

("already running" from `pg_ctl` is fine.)

Step 2, preview (**continue only if it lists exactly 52, 53 and 54**):

```powershell
npx supabase@3.5.0 db push --remote --dry-run
```

Step 3, apply and verify, **before** touching Booking settings:

```powershell
npx supabase@3.5.0 db push --remote --skip-vault
npx supabase@3.5.0 migration list --remote
powershell -ExecutionPolicy Bypass -File tool\backup\verify_hosted_upgrade.ps1
```

**Expected:** 54 equal rows, then **UPGRADE VERIFIED** (40 counts and fingerprints the same, 16 checks `ok`, 40 of 40 public API checks). A yellow NOTE about booking states is acceptable.

Never add `--include-seed`, never run `config push` or `db reset`. If `supabase link` or `login` is asked for again, use the commands of the earlier guide.

If something fails, stop and send me the message (never the password); recovery is as in section 7 of the earlier guide.

## 5. After UPGRADE VERIFIED

Run the dashboards from this branch ([how](manual-actions-after-43-49.md), section 0) and install the new student app:

```powershell
cd D:\Thanawia_app
C:\Developement\andriodsdk\platform-tools\adb.exe install -r build\app\outputs\flutter-apk\app-release.apk
```

## 6. Opening Physics, Tamer El-Qady, Sec 3 G1, EL-Ra3y Center

**Decide first.** Your project rules say real booking waits for the fulfilment decision (D1) and a written agreement, and this is the **development** project: real students' details would be stored here, and the legal decisions on minors and data retention in `docs/production/` are still open. The software does not decide this for you.

As read on 9 December, the class is listed, has weekly times and a center account, and needs no annual registration. If you decide to open it:

| Step | Where |
|---|---|
| 1 | Admin Dashboard → **Booking settings** → **Switch real bookings on** (reason, then type `OPEN REAL BOOKINGS`) |
| 2 | Center Dashboard (EL-Ra3y account) → **Classes** → the class → **New period**: dates, price, and only the seats the center gives Thanawia |
| 3 | Same card → **Open bookings** |
| 4 | Admin Dashboard → **Classes** → the class → **Booking** → **Open booking** (reason) |
| 5 | The dialog must say **Students can request** |

Annual registration stays closed throughout: it is authorized per center, on the center's own page.

**To stop:** Booking settings → **Switch real bookings off** (everything), or the class's **Pause** / **Close booking** (in its Booking dialog). Confirmed bookings are kept.
