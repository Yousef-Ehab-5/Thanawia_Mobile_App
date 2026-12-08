# Targeted UI/UX refinement 01 (8 Dec 2026)

Three items from the owner's manual testing. Local branch `prototype-and-accounts`; nothing pushed, merged, deployed, bought, provisioned or deleted. No hosted record was changed (only read-only queries). Real bookings and real registrations stay closed.

## 1. Geography dialogs (Admin Dashboard)

Add and Edit forms for areas and governorates have labels above the fields, 16 px between field groups, 24 px around the title and the buttons, coordinates side by side on wide screens and stacked below 420 px, and they scroll. Governorate sections on the page are separated. Validation and saved data are unchanged.

## 2. Location picker (student app)

Governorates first, then one governorate's areas; one search over both levels (English and Arabic) that selects an area directly; the current area shown; a Back control and Android back; loading, offline, saved-copy, error and empty states. Used by sign-up, Study preferences, Home and the Explore filter.

**Behaviour change:** choosing an area on Home is browsing for that session. It no longer rewrites the saved area. Only sign-up, onboarding and Study preferences do.

Also fixed: areas of a switched-off governorate or country are no longer offered (the server already refused them); an Arabic name next to a number rendered in the wrong order.

## 3. Missing subjects

**Root cause.** The seven subjects added in the Admin Dashboard (French, History, Integrated Science, "Philosphy and logic", Statistics, German, Geography) are active but on **no track's subject list**. The Home bar shows only the subjects on the student's track list, so it left them out. The Explore filters ignored the track and listed every subject. The Admin Dashboard gave no hint that linking was needed. Smaller causes: the catalog was cached for 5 minutes and pull to refresh did not read it again, and no screen could set a subject's icon.

**Rule now shared by Home and Explore** (the server's rule for classes, migration 21): a track with a subject list takes only the listed subjects; a track without one, or a student with no track, takes all. There is no per-grade subject list: grades reach subjects through tracks.

**Student app:** "Subjects" heading with **View all** (searchable grid; "Your subjects", then "Other subjects"); "Show all subjects" in the filters; new icons and a neutral default; "No {subject} teachers yet" and "not in this area" states; lists read again on refresh.

**Admin Dashboard:** "On no track list" marker and explanation; a warning before a track's first link; icon chooser (needs migration 42); the link dialog no longer overflows with long track names.

## Your actions

1. **Link the new subjects to their tracks:** Admin Dashboard → Catalog → Track subjects → Add a link. Which tracks study which subject is your decision; nothing was linked for you.
   `Medicine and Life Sciences` and `Scientific` have no list today, so their students see every subject. The first link you add to one of them narrows it to the linked subjects.
2. **Apply migration 42** (subject icons). PowerShell in `D:\Thanawia_app`; the dry run must list **only** `20261208000042_subject_icons.sql`:

   ```powershell
   npx supabase@latest db push --remote --dry-run
   npx supabase@latest db push --remote
   ```

   It changes no row. Without it everything works and new subjects show the default icon. Then choose icons with the pencil on each subject.
3. "Philosphy and logic" is spelled that way in your data; correct it with the pencil if it is a typo.

## Tests actually run

| Test | Result |
|---|---|
| `flutter analyze` (root, three dashboards, kit), `dart format` | 0 issues, no changes needed |
| Student app tests | 2093 passed, 63 skipped (need a local API or `THANAWIA_SHOTS`) |
| Center / Teacher / Admin / kit tests | 58 / 29 / 57 (2 skipped) / 11 passed |
| Local PostgreSQL: migrations 1 to 42 and every SQL test, including `subject_icons_test.sql` | ALL OK |
| Race tests / local PostgREST API tests | Passed / 43 passed |
| Builds | Release APK and Admin web with `env/development.json` (not production releases) |
| Hosted, read only | Migrations 40 and 41 recorded and their 11 functions identical to the files; `check_real_catalog.py` 26 of 26; counts unchanged (35 users, 8 centers, 18 branches, 12 teachers, 28 classes, 5 registrations, 26 bookings, 5 attendance records, 24 student profiles); real bookings off |

**On the emulator against a local database with test fixtures:** a new governorate, area and two subjects were added through the administrator server functions while the app was open; after pull to refresh they appeared in the picker, the bar, the grid and the filters; search and direct selection worked; the saved area stayed unchanged after browsing another; a switched-off subject disappeared. On the hosted project (disposable student, nothing saved): your seven subjects appear under "Other subjects".

## Not verified

* The Admin Dashboard with your session: its screenshots come from a temporary preview with test fixtures, and the "add" steps above called the server functions the dashboard calls, not the dashboard's forms.
* Arabic **typing** on the emulator (it cannot type Arabic); Arabic search is covered by widget tests.
* Migration 42 on the hosted project; any physical device; Q1d and Q2 to Q5 stay pending.

## Seen and left alone

* The Admin side menu overflows on very short windows.
* The Center Dashboard's branch form still lists areas of a switched-off governorate (the server refuses them).
* If a refresh fails while the app is open, the picker keeps the last list without saying it is a saved copy.

## Screenshots

`D:\Thanawia_tools\screenshots\ui-refinement-01\` (`before\`, `after\`), outside the repository. Files named `hosted_*` show your data; the rest show test or fictional records.
