# Registration gate, builds and academic data (7 Dec 2026, second round)

Project: the existing hosted **development** project (`aqrbdpgqtdbzohkoyzbb`). Nothing was bought, provisioned, deployed, pushed, merged or deleted; no catalog data was created; no Windows setting was changed; real bookings stay disabled.

## 1. Registration security (migration 39, finding 85): verified on hosted

* Migration history ends at `20261207000039`; the functions, trigger and policy are present; the schema matches the files.
* The real center's registration policy is unchanged (2026-2027, enabled, 30 Nov to 30 Dec 2026, EGP 150, limit 3). 6 policies and 5 registrations are unchanged; none is real.
* Visitors and students are offered no registration at the real center. A direct submission by a signed-in student is refused (`23514 registration at this center is not open`) and stores nothing.
* The student app shows "Online registration isn't available for this center yet. Contact the center."
* The platform switch is off and the environment is still `development`.

## 2. The Windows Smart App Control blocks

| Question | Answer |
|---|---|
| Blocked files | `bin\cache\artifacts\engine\windows-x64\impellerc.exe` (shader compiler; SHA-256 `4C3AF65B...D9C70`), later `engine\android-arm-release\windows-x64\gen_snapshot.exe` (SHA-256 `3678E8FF...AFF6B`), both under `C:\Developement\flutter` |
| Origin and integrity | Unsigned, no mark-of-the-web. The SDK is the official `flutter/flutter` tag 3.44.6 with no modified file. `impellerc.exe`'s artifact archive and all three release `gen_snapshot.exe` archives were downloaded again from Google's Flutter storage and are **byte-identical** to the installed files |
| Cause | Smart App Control is in enforce mode and judges unsigned executables by cloud reputation. The verdict changed over time without any change on this computer |
| Repair or reinstall | Would restore the same bytes, so it cannot help. Not done |
| Now | The tools start again and every build succeeds (below). **It can happen again.** If it does, the choice is yours: wait and retry, build on another machine or a build service, or change the Windows setting (turning Smart App Control off may not be reversible without reinstalling Windows, so I have not touched it) |

## 3. Builds

All with `env/development.json` (real-catalog development configuration, **not** a production release).

| Output | Result |
|---|---|
| Center, Teacher and Admin Dashboard, `web --release` | Built (Center and Teacher rebuilt from the last code commit `c95be59`) |
| Student app `apk --release` (60 MB) | Built from `6f128e4`, installed and used on the emulator |
| Student app `appbundle --release` | Built from `6f128e4` |
| Student app `apk --debug` | Built from `6f128e4` |

No upload key exists, so the release APK and bundle are signed with the **debug key**: good for testing, refused by stores. The release variant carries the production application ID `com.thanawia.app`; do not hand these files to anyone as the product.

## 4. Implemented in this round

* Education systems, grades, tracks and subjects are read from the database (kept on the device, refreshed while open); items switched off are not offered for new choices and existing records keep them. Academic years follow the database in the Center Dashboard.
* Admin Catalog: optional Arabic names, track options limited to the chosen system.
* Real-catalog statistics leave out fictional records (migration 41).
* Arabic names are searchable for subjects and centers too.
* Center logo shown whole, cover guidance, smaller image decoding, branch name not repeated, hidden test records named as such.
* Fixed findings 87 to 97: [ui-ux-audit.md](ui-ux-audit.md). Findings 95 to 97 were found in this round on the running applications.

## 5. Your action: migrations 40 and 41

The applications work without them. Until they are applied, Arabic names for academic items cannot be entered, the server does not refuse a track of another system, and administrator counts still include test activity.

PowerShell, in `D:\Thanawia_app`; the dry run must list **only** `20261207000040_academic_reference_names.sql` and `20261207000041_real_catalog_statistics.sql`:

```powershell
npx supabase@latest db push --remote --dry-run
npx supabase@latest db push --remote
```

Neither migration changes or removes a row. After 41, the Admin Students page in real mode hides the test accounts.

## 6. Tests actually run

| Test | Result |
|---|---|
| `flutter analyze` (root, three dashboards, kit) and `dart format` | 0 issues, no changes needed |
| Student app tests | 2071 passed, 63 skipped (need a local API or `THANAWIA_SHOTS`) |
| Center / Teacher / Admin / kit tests | 58 / 29 / 48 (2 skipped) / 11 passed |
| Local PostgreSQL: all migrations 1 to 41 and every SQL test | ALL OK |
| Race tests | Passed |
| Local PostgREST API tests | 43 passed |
| Hosted `check_real_catalog.py` | 26 of 26 |
| Hosted counts, before and after | Unchanged: 35 users, 8 centers, 18 branches, 12 teachers, 28 classes, 6 policies, 5 registrations, 26 bookings, 5 attendance records, 24 student profiles |

## 7. Screenshots

`D:\Thanawia_tools\screenshots\real-catalog-2026-12-07-round2\` (outside the repository), from the builds above against the hosted project, with disposable accounts:

* Student app (emulator, release APK): sign-in, Home, Explore, filters, no match, center and teacher profiles, Schedule, Profile, Study preferences. Nothing was saved or submitted from the app.
* Center and Teacher Dashboards: the disposable accounts belong to **fictional** records, so they show the real-catalog behaviour for hidden records, not a real center's pages.
* Admin Dashboard: sign-in and the refusal of a non-administrator only.

## 8. Not verified, and what is left as it is

* **Test accounts are only partly filtered.** In real-catalog mode, pages that read tables hide a test account's fictional records, but pages that use server functions (all of the Teacher Dashboard's lists, and some Center Dashboard pages) still show that account's own fictional data. A real account is not affected: real and fictional records are never linked. Filtering these would need another migration; I do not think it is worth one.
* A real center's and a real teacher's own dashboard pages (no such account of mine exists).
* Admin Dashboard pages with your session (including Geography and Catalog); the Teacher Dashboard in real mode; any physical device; Q1d and Q2 to Q5 stay **pending**.
* Migrations 40 and 41 on hosted.
* Web dashboards: Arabic text can show as boxes for a moment while the fallback font downloads.
* Your data: the center's cover photo is its logo, so it is cut. Upload a wide photo as the cover and put the logo in the logo field. The real center, branch and teacher have no Arabic name and no contact details.
