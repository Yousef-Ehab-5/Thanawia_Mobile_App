# UI/UX and content audit of the four applications (3 Dec 2026)

Method: searched the code for placeholder, prototype, demo and hard-coded content; read the screens that the real-catalog work touches; drew the new and changed screens with real fonts (screenshots below, kept outside the repository); ran the layout tests at 320 dp and 200% text. The approved visual identity (`docs/design/design-system.md`) was **not** changed: no token, component style or navigation was altered; new screens reuse the existing components.

## Fixed in this round

| Finding | Where | Fix |
|---|---|---|
| Area lists were a constant in the app; a new region needed a release | Student app | Areas come from the database (Geography), kept on the device, refreshed while open |
| A long list of areas as chips or an unsearchable sheet does not scale | Home, Explore filter, sign-up, Study preferences, Center branch form | Searchable choice in English and Arabic beyond 7 rows (sheet) and beyond 8 areas (Explore filter); approved chips kept for short lists |
| Home kept saying "Choose area" when the list of areas arrived after the first draw (found with a screenshot) | Home | Home reads the areas when they arrive; regression test |
| Demo, test and "development database" wording shown in the real catalog (notifications banner, reminders caption) | Student app | `BookingNotices.real`; reminders caption honest; no demo sentence in real mode; test |
| The Admin Dashboard offered "Fictional demo center/teacher" creation and demo counts | Admin | Only in the fixtures configuration |
| The search field label was cut off ("Search places (English or Ara...") and the area form's fields touched | Admin Geography | Shorter label with a hint; spacing |
| The filter showed "Area" twice (heading and selector label) | Explore filter (long list) | One label |
| Fictional records visible in every list and count when entering real data | All apps | Real-catalog mode (`real-catalog-refinement.md`) |

## Open defects and decisions (nothing here was changed without your say)

| # | Item | Detail | Suggestion |
|---|---|---|---|
| 1 | **Admin Catalog edits to systems, grades, tracks and subject scope do not reach the student app** | Only areas became dynamic. The education systems, grades, tracks and the subject-by-track table are bundled in the app (and used by the onboarding rules). An administrator can edit them in the Catalog page, but the student app still shows its bundled list | Decide whether they too should be read from the database (a bigger change: the study rules depend on them). Today they change rarely; revisit when you need to change them |
| 2 | **Many student screens use English text written in the widgets instead of the localization file** | Counts of literal strings: registration 38, booking 33, auth 26, account 21, staff 17, schedule 9, notifications 5, ticket 5 (the approved Home, Explore, profile and center screens use the file). The project rule is "all strings through l10n" | Move them in one pass when the wording settles; no user-visible effect |
| 3 | **Arabic names are searchable but never displayed** | The interface is English in V1 (Arabic UI is out of scope). Cards show the English name only; the Arabic name finds the record | Decide whether cards and profiles should also show the Arabic name (right-to-left line under the English one) |
| 4 | **Arabic right-to-left layout is not tested outside the Geography page** | Where Arabic is shown (Admin Geography) it is wrapped in a right-to-left direction; no other screen shows Arabic text yet | Test when Arabic content is displayed or the interface is translated |
| 5 | **The student app keeps no offline copy of listings**, only of the areas | Offline, Home and Explore show the offline state with Retry (tested) rather than the last results | Optional: keep the last catalog snapshot on the device |
| 6 | **Real-mode counts leave out accounts and attendance** | Student and account counts, the attendance overview, scan log, audit and permissions still include the disposable test accounts' activity (see `real-catalog-refinement.md` §2) | Retire the test accounts when you finish manual acceptance, or ask me to filter more functions |
| 7 | **Realtime hints still mention changes to fictional rows** | They only prompt a refresh; the data read afterwards is filtered | No action |
| 8 | **Coordinates are typed, not picked on a map** | No in-app maps (out of scope) | Keep |
| 9 | **The `thanawia://auth-callback` link is shared by the development and production identities** | Install one at a time until verified links exist | Paused with Phase 9 |

## Accessibility, validation, states, performance (checked, not redesigned)

* **Accessibility:** the new sheet and selector have semantic labels, minimum touch targets and keep focus; layout tests at 320 dp and 200% text pass for the choice sheet and the existing screens; contrast uses the approved tokens.
* **Form validation:** the area form checks names, number formats and coordinates on the server and shows the server's plain-language reason (duplicate, invalid coordinates, in use).
* **Empty, loading, error and offline states:** the areas show "could not be loaded" when nothing is known; every list has empty and error states (`test/production/empty_world_test.dart` covers a world with no listings).
* **Performance:** the catalog is read as one snapshot and searched on the device (fine for hundreds of listings; the plan to move search to the database is recorded in `SupabaseListingsRepository`). Refreshing the list of areas every five minutes costs one cached read. Real-catalog filtering adds one `(select ...)` per query (evaluated once, not per row). No measurement against hosted data was possible until migration 38 is applied; run the existing performance workload (`supabase/local-postgres/perf_workload.py`) after it is.

## Screenshots (drawn from the real widgets with fixture data, not from the hosted project)

Kept outside the repository (git-ignored): `apps/admin_dashboard/test/shots/` (Geography list, duplicate warning) and `test/shots_src/out/` (student Home with the area picker, Explore filters, Arabic search, Profile). Re-create them with `THANAWIA_SHOTS=1 flutter test <shots test> --update-goldens`. Arabic glyphs show as boxes in the typed search field of one picture only because the test engine has no Arabic fallback font; the search itself is covered by tests. Screenshots of the running app on an emulator against the hosted project wait for migrations 37 and 38.
