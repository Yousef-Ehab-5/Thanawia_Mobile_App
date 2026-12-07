# Adding real regions, centers and teachers (manual guide)

Everything is done in the dashboards; **no SQL**. Add only information you have confirmed with the center or teacher: nothing is imported from other websites and nothing is invented. Work in **real-catalog mode** (`flutter run -d chrome --dart-define-from-file=../../env/development.json`) so fictional records do not appear. (Migrations 37 and 38 must be applied first: `apply-migrations-37-38.md`.)

## 1. Regions (Admin Dashboard, Geography) - platform owner

1. **Add governorate** if the governorate is not listed: English name, Arabic name (optional but recommended: it makes the place findable in Arabic), display order (empty = last). Coordinates are optional.
2. **Add area**: choose the governorate, type the English name; the form warns if the same or a similar place exists (and blocks an exact duplicate in the same governorate). Add the Arabic name, optional latitude and longitude (for example `30.0381` and `31.2113`), display order.
3. The area is offered to students and centers **within a few minutes**, with no app update.
4. To stop offering a place: switch it **Off** (a reason is asked). Students and branches that already use it keep it; nobody can choose it for anything new. A place added by mistake and used by nobody can be deleted.
5. Edit names, order or coordinates with the pencil. An area that branches or students use stays in its governorate.

Check: search the area in Arabic and English in the Geography page; sign up (or open Study preferences) in the student app and search the new area in the picker.

## 2. A center (Admin Dashboard, then Center Dashboard)

1. **Admin, Centers, New center**: English name and description. It starts as a **draft: unverified and unlisted**.
2. Open the center: **Business details** (Arabic name, business e-mail, website), **logo and cover photo**, **contact details** (verify each by calling), then its **branches**.
3. **Branches:** the **center owner** adds them in the **Center Dashboard, Branches**: name, **area** (searchable in English or Arabic, only active areas), address, opening hours; the administrator marks the address as checked and can add a map position.
4. **Invite the center owner** (Admin, the center page): the code is shown once; they activate in the Center Dashboard (Activate your account) and then invite their own staff.
5. **Verify** the center (Admin, Approvals). A published, verified center with a published branch appears in the student app in that branch's area.
6. **Agreement:** a platform owner records the written agreement only when a signed document exists. Real bookings stay disabled in this configuration (the safety gate is unchanged); a center's classes are visible but cannot take real bookings.

## 3. A teacher

1. **Admin, Teachers, New teacher**: English and Arabic names, main subject, approved subjects, biography. The system warns about a possible duplicate. Add the photo.
2. **Invite the teacher** by e-mail (single use, 7 days); they activate in the Teacher Dashboard.
3. **Affiliation:** the center asks the teacher to teach there (Center Dashboard, Teachers), or the administrator links them; the **teacher accepts** in Invitations. A teacher can be affiliated with several centers.
4. **Classes:** the center creates the teacher's classes at one of its branches (subject, grades, tracks, academic year, weekly times, price, seat quota, booking periods). A class takes the area of its branch, so a teacher with classes at branches in several areas **is found in each of those areas**.
5. **Verify** the teacher, then publish (Admin, Approvals).

## 4. Education systems, grades, tracks, subjects, academic years (Admin Dashboard, Catalog) - platform owner

The student app and the dashboards read these lists from the database. Change them only when the real education system changes.

1. Choose a list (Education systems, Grades, Tracks, Track options, Subjects, Track subjects, Academic years) and press **Add** or **Add a link**.
2. A **track** belongs to one system. **Track options** say which tracks a grade offers in a system; only that system's tracks can be chosen.
3. **Track subjects** say which subjects a track studies; classes are checked against them.
4. **Arabic name** (optional): appears in the Add and **Edit names** forms once migration 40 is applied. Subject names in Arabic are then searchable.
5. Switch an item **Off** to stop new choices of it. Records that already use it keep it. Nothing is deleted.

## 5. Photos

* **Center cover:** a wide photograph, about three times as wide as it is tall. Cards cut it to that shape.
* **Center logo:** uploaded in the logo field (Center Dashboard, profile); it is shown whole, never cut. Do not use the logo as the cover.
* **Teacher photo:** a portrait with the face in the upper half.
* **Branch name:** use something that tells branches apart, such as the street. A branch named exactly like its center is shown as "<area> branch".

## 6. What to check as a student (real-catalog mode)

Open the student app with a student account: Home in the area shows the real center and teacher; Explore filters by area (chips up to 8 areas, searchable beyond); searching the Arabic name of a center, teacher or area finds it; a switched-off area shows only for students who already live there; no "Demo" label or fictional record appears; with no matching listing the screen says so plainly.

## 7. If something looks wrong

A fictional record still visible means migration 38 is not applied or the build is not in real mode (the app shows the "Demo" label only in the fixtures configuration). A place missing from a picker means it is Off, its governorate is Off, or the list has not refreshed yet (up to five minutes; or restart the app).
