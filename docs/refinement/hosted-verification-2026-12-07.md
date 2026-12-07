# Hosted verification of the real catalog and geography (7 Dec 2026)

Project: the existing hosted **development** project (`aqrbdpgqtdbzohkoyzbb`), after you applied and recorded migrations 37 and 38 with the Supabase CLI. Nothing was bought, provisioned, deployed, pushed or deleted.

> **Later the same day:** migration 39 was applied and verified, and complete builds work again. See [academic-data-and-builds-2026-12-07.md](academic-data-and-builds-2026-12-07.md). The text below is the earlier record.

## 1. What you asked to be verified

| Check | Result | Evidence |
|---|---|---|
| All 38 migrations match the hosted database | **Yes** | 38 history rows with the file versions; all 12 lines of `geography_real_catalog_check.sql` ok; schema compared kind by kind with a clean replay of the files (constraints 289, functions 235, indexes 107, policies 61, table privileges 48, triggers 66 identical; 427 columns identical; the one other column, `ticket_keys.secret`, differs only in how its default is printed) |
| Fictional records hidden in real-catalog mode | **Yes** | `tool/hosted_catalog_checks/check_real_catalog.py`: 19 of 19 on the hosted REST API. Without the header 6 centers (5 fictional); with it 1 center, 1 branch, 1 teacher, 1 class, none fictional |
| Geography management works | **Partly verified** | Reading, refusals for non-administrators, a new area reaching both apps, deactivation removing it, and refusal to newly choose it (`23514 area_id is no longer offered`, rolled back) are verified. **The Admin Geography page itself needs your administrator session** and is not verified |
| New areas appear in the student app and Center Dashboard | **Yes** | Screenshots 02, 04, 13, 14; removed again after deactivation: 03, 15 |
| Existing real centers, teachers, classes intact | **Yes** | EL-Ra3y Center (Shoubra), its branch, Reda Elfarouk, 1 class. Counts before and after testing are identical (35 users, 8 centers, 18 branches, 12 teachers, 28 classes, 5 registrations, 26 bookings, 5 attendance records, 24 student profiles) |
| Accounts and permissions preserved | **Yes** | The eight disposable accounts sign in; test owner and teacher grants active; your owner grant untouched |
| Real bookings disabled | **Yes** | `real_bookings_enabled = false`, 0 real bookings, 0 booking periods and 0 open groups for the real center; the student app shows "Booking is not open yet". **But see finding 85: real registration was not closed** |

The one thing added to the hosted project: the area `verification-area-test` ("Verification Area (test)"), now **inactive**. It was inserted by direct SQL, so it has no audit entry. It is unused; you can delete it in Admin → Geography.

## 2. Findings

| # | Finding | Severity | State |
|---|---|---|---|
| 85 | **Real annual registration was open.** The four-condition gate covered bookings only. The real center's policy (30 Nov to 30 Dec 2026, EGP 150) is offered to students with "Start registration", and the server would store a student's details. No registration exists | High | **Fixed in files (migration 39), NOT applied to hosted: your decision.** Until then, do not submit that form |
| 86 | The teacher profile header cut off the top of a real teacher's face (S07 §4.2 asks for the face in the upper-middle third) | Medium | **Fixed** and seen on the emulator (screenshots 06 before, 07 after) |

### Migration 39 (finding 85)

A real center offers and accepts registration only when it could take a real booking (verified, not suspended, written agreement in effect, platform switch on). Before that, its own members still see their policy; students and visitors do not; a direct call is refused. Demo centers are unchanged and no row is modified: your policy stays and takes effect when the gate opens. Tested locally: every migration replayed, every SQL test (including `registration_gate_test.sql`), the race tests, and the registration and booking contract through a local PostgREST.

To apply it (PowerShell, in `D:\Thanawia_app`); the same route you used for 37 and 38; the dry run must list **only** `20261207000039_registration_gate.sql`:

```powershell
npx supabase@latest db push --remote --dry-run
npx supabase@latest db push --remote
```

Tell me when it is done and I will check it on the hosted project.

## 3. The four applications against hosted

| Application | What was run | How it was built |
|---|---|---|
| Student app | Emulator, real mode, disposable student: sign in, Home, area picker, Explore, filters, teacher and center profiles, Schedule (empty), Profile (no prototype tools) | The 3 Dec debug APK, hot-restarted with the current Dart code |
| Center Dashboard | Real mode (disposable owner of a fictional center: zeros, no fictional data, new area in the branch form, Arabic search) and fixtures mode. Nothing was saved | See the note below |
| Teacher Dashboard | Fixtures mode only, disposable teacher | See the note below |
| Admin Dashboard | Sign-in, and refusal of a non-administrator. **No administrator page was verified** | See the note below |

**Note on the web builds and screenshots.** Windows Smart App Control (enforce mode) now blocks Flutter's shader compiler `impellerc.exe`. A complete web build, APK or AAB **cannot currently be produced on this computer**. For these screenshots the compiled JavaScript was served with the static web files. They show the real code against the real database, but they are not releasable builds. I did not change or work around the Windows setting; it is a security setting and yours to decide.

## 4. Screenshots

`D:\Thanawia_tools\screenshots\real-catalog-2026-12-07\` (outside the repository), files `01` to `20`.

## 5. Observations about the data and small gaps (not changed)

* The center's cover photo is its logo, so it is cropped. Upload a wide photo as the cover and keep the logo in the logo field.
* The branch has the same name as the center, so cards print the name twice. A branch name such as the street reads better.
* The real teacher, center and branch have no Arabic name, so an Arabic search does not find them yet. Neither has contact details.
* In real mode, staff of a fictional center see "Center · Owner" with no center name and zero counts.
* In the web dashboards Arabic text shows as boxes for a moment while the fallback font downloads.
* The student area picker adds a search box only beyond 7 areas; with 4 areas Arabic area search was not exercised there (it is covered by tests).

## 6. Not verified

Admin Dashboard pages with your session (including Geography), the Teacher Dashboard in real mode, any physical device, and Q1d and Q2 to Q5, which stay **pending**.
