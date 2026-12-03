# Geography management: Country, Governorate, Area

Migration `20261203000037_geography.sql`. Egypt is the initial country.

## What exists

| Level | Fields |
|---|---|
| Country | id, English and Arabic name, display order, active |
| Governorate | id, country, English and Arabic name, display order, active, optional coordinates |
| Area | id, governorate, English and Arabic name, display order, active, optional coordinates |

* Existing areas keep their ids (`shoubra`, `shoubra-el-kheima`, `ain-shams`) and every relationship (student profiles, branches). Two governorates were created from the names they carried (Cairo, Qalyubia) and the six existing places got their Arabic names (reference names, editable in the dashboard).
* The text column `areas.governorate` stays and follows the governorate row through a trigger, so every older query and function keeps working.
* A duplicate area name **in one governorate**, English or Arabic, ignoring case, Arabic diacritics and letter variants, is refused by a unique index and by the save function. The same name in another governorate is allowed.
* Coordinates are optional; if one is given both are required (latitude -90 to 90, longitude -180 to 180).
* An **inactive** area, or an area of an inactive governorate or country, **cannot be chosen for anything new** (new student profile, new branch, changed branch area). Records that already use it keep it. The student sees their own switched-off area in pickers marked "No longer offered".
* **No unsafe deletion.** A place that students, branches or areas refer to can only be switched off. An unused place (added by mistake) can be deleted with a written reason; every geography change is in the audit log.

## Where it is managed: Admin Dashboard, Geography (platform owners write; other administrators read)

* **Add governorate**, **Add area** (English name, optional Arabic name, governorate, optional coordinates, display order).
* **Edit** names, order and coordinates. A used area cannot be moved to another governorate.
* **On/Off** switch per governorate and per area (a reason is recorded when turning off).
* **Search** in English or Arabic (also finds areas through their governorate name), a governorate filter and an On/Off filter.
* **Duplicate warning** while typing: the form shows an exact or similar place and blocks an exact duplicate in the same governorate.
* **Usage counts** per area: centers (and how many are listed to students), branches, teachers, students; per governorate: areas on, centers, students.

## Where it is used (all read from the database, none hard-coded in the apps)

| Place | Behaviour |
|---|---|
| Student sign-up, profile editing (Study preferences), onboarding | Searchable area picker (English and Arabic); active areas plus the student's own |
| Home area pill and picker | Same list; names the student's area as soon as the list is known |
| Explore filter | Chips for up to 8 areas; a searchable choice beyond that |
| Explore and Home search | Matches area and governorate names in English and Arabic |
| Teacher discovery | A teacher appears in **every area where they have a class at a branch** of a center they are affiliated with (matching is per class and branch), so a teacher with classes in several areas is found in each; online classes count in every area |
| Center discovery | A center appears in each area where it has a published branch |
| Center Dashboard: branch create and edit | Searchable list of active areas (plus the branch's own) |
| Admin Dashboard: Branches, Centers, Overview | Area names shown; counts per area in Geography |

**No app update is needed** for a new area: the app reads the list at start and every five minutes while it is open (the catalog itself is cached for five minutes), and keeps the last copy on the device for offline use. If there is no copy and no connection the pickers say the areas could not be loaded (nothing is invented).

## Tested

SQL: `supabase/tests/geography_and_real_catalog_test.sql` (permissions, add, duplicate, coordinates, move rules, inactive rules for branches and students, safe deletion, audit, public read of Arabic names, no client write, the older catalog path still works). Dart: model and row mapping (new and old schema), `checkStudy` with changing areas, device copy, Arabic and English search through the listings engine, the searchable sheet (also at 320 dp and 200% text), Explore with many areas and a new area appearing without restart, Home naming the area once it arrives, the Admin page (list, Arabic search, duplicate stop, turn off with reason, delete offered only when unused), the Center Dashboard branch form.

## Not done

Hosted verification of migration 37 (needs the owner to apply it, `apply-migrations-37-38.md`); a map picker for coordinates (coordinates are typed); showing the Arabic name on cards (the interface stays English in V1); a bulk import of areas (add them one by one in the dashboard).
