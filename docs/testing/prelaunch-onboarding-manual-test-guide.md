# Manual test guide: onboarding screens and real catalog management

For: the owner, testing on the **development** project with your own accounts.
Prepared 1 Dec 2026 (hosted schema = migrations 1 to 30). Record each result in
`docs/manual-verification-checklist.md`, section P (rows P6 to P12).

**Ground rules while testing**

- Development project only. Nothing here touches production (none exists).
- Use **your own email addresses** for every invited person. Gmail-style
  "plus" addresses reach your inbox and count as different accounts, for example
  `you+center@gmail.com`, `you+staff@gmail.com`, `you+teacher@gmail.com`,
  `you+admin@gmail.com`. Never invite a real teacher or center owner yet.
- Email confirmation is off on development, so activation works without
  opening an email. Production will require it (release checklist, item 6).
- **Do not record a written agreement unless you hold one signed by both
  sides.** The agreement form asks you to state that you do; a test entry
  would be a false record. Section 6 tests everything around it without
  recording one.
- Real bookings stay closed: the platform switch is off and no screen can turn
  it on.
- Nothing in these steps deletes an account or a record. Access you give for a
  test can be removed afterwards (section 9).

## 0. Start the applications (commands you should run)

Open PowerShell. The dashboards run in your browser from your own computer.

**Admin Dashboard** (in one PowerShell window; leave it open):

```
cd D:\Thanawia_app\apps\admin_dashboard
flutter build web --dart-define-from-file=..\..\env\supabase.json
cd build\web
python -m http.server 8091 --bind 127.0.0.1
```

Then open <http://127.0.0.1:8091>. Do the same for the **Center Dashboard**
(`apps\center_dashboard`, port **8088**) and the **Teacher Dashboard**
(`apps\teacher_dashboard`, port **8089**), each in its own window.

If a page looks out of date after a rebuild, press **Ctrl+Shift+R** (the
browser keeps the previous version).

**Student app** (Android emulator started from Android Studio, or a phone with
USB debugging):

```
cd D:\Thanawia_app
flutter run --dart-define-from-file=env/supabase.json --dart-define=BOOKING_SOURCE=server
```

To test as different people at once, use a private browser window for each
extra person (each window keeps its own sign-in).

## 1. Your platform-owner account (P6)

1. Admin Dashboard: sign in with your own account and your authenticator code.
   **Expected:** the Overview opens and the dashboard shows you as **Platform owner**.
2. Permissions: you are listed as **Platform owner**, active.

## 2. Administrator onboarding (P7)

1. Permissions → **Invite an administrator** → `you+admin@gmail.com`.
   **Expected:** a code shown once (copy it). The invitation gives the
   **staff** level, never owner.
2. In a private window, Admin Dashboard → **Activate your account**: the code,
   a full name, `you+admin@gmail.com`, a password twice. **No mobile, no school
   details are asked.**
   **Expected:** "Next, set up two-step verification…".
3. Sign in as that administrator. **Expected:** you must add an authenticator
   (scan the QR code) before anything opens; then the Overview opens.
4. As that staff administrator, check: no "Invite an administrator", no
   Suspend, no catalog changes, no **Record a signed agreement**.
5. As yourself: Permissions shows the new person as **Administrator staff**.
   Raising them to owner is a separate action with a reason (do it only if you
   want a second platform owner; production needs two).

## 3. Teacher onboarding (P8)

1. Admin Dashboard → Teachers → **New teacher**: type the name of a teacher who
   already exists (for example "Mr. Omar Nabil"). **Expected:** "This teacher
   may already exist", listing Omar Nabil; choose Cancel. Then create a clearly
   fictional teacher, for example "Test Teacher Karim", main subject Physics,
   tick **Fictional demo teacher**.
2. Open the teacher → **Arabic name and approved subjects → Edit**: an Arabic
   name (for example كريم الاختبار) and a second subject. **Expected:** both
   shown; the main subject cannot be removed.
3. **Invite the teacher's account** → `you+teacher@gmail.com` → copy the code.
4. Teacher Dashboard (<http://127.0.0.1:8089>) → **Activate your account**:
   code, name, `you+teacher@gmail.com`, mobile, password twice.
   **Expected:** the dashboard opens on that teacher's profile; My profile shows
   the name and subject as kept by Thanawia (not editable); no school details
   were asked.
5. Student app: this account has no student profile. Signing in with it opens
   **Complete your student profile** (see section 7).

## 4. Center owner and staff onboarding (P9)

1. Admin Dashboard → Centers → **New center**: "Test Center Nour", tick
   **Fictional demo center**. Add a branch with an address in the Center
   Dashboard later (step 4).
2. Open the center → **Invite an owner** → `you+center@gmail.com` → copy the
   code.
3. Center Dashboard (<http://127.0.0.1:8088>) → **Activate your account**:
   code, full name, `you+center@gmail.com`, mobile, password twice.
   **Expected:** the dashboard opens as **Owner** of that center only. No
   school details asked; no student profile created.
4. As that owner: Branches → **New branch** (an address) → **Map position**
   (for example 30.0444 and 31.2357). **Expected:** "Address checked by
   Thanawia: Not yet".
5. Center profile → **Business details**: an Arabic name, a business email, a
   website starting with `https://`, a logo. Try `http://…` first.
   **Expected:** refused with a clear message; `https://` is saved.
6. Staff → **Invite staff** → `you+staff@gmail.com` → activate it the same way
   in a private window. **Expected:** **Staff** of that center: branches are read
   only, and the Staff and Center profile pages are not offered.
7. Try the staff code a second time, or with another email. **Expected:** the
   same generic refusal ("invalid code"), nothing gained.
8. Admin Dashboard → the center → **Branch addresses → Mark address checked**
   with how you checked it. **Expected:** "Checked" with today's date. Change
   the branch address in the Center Dashboard. **Expected:** back to "Not
   checked".

## 5. Existing account accepting another role (P10)

1. Invite `you+teacher@gmail.com` as **staff** of Test Center Nour (as its
   owner), then in the Center Dashboard sign in with that account and enter the
   code (or use Activate your account with the same email and password).
   **Expected:** the same account is now teacher **and** center staff; no
   second account was created.

## 6. Real-booking gate and agreements, without recording one (P11)

1. Center Dashboard, as a center owner of a **demo** center → Classes and
   groups. **Expected:** "Demo center: bookings here are a labelled
   simulation…".
2. Admin Dashboard → your existing **real** test center → **Real bookings**.
   **Expected:** the reasons listed (for example not verified, no written
   agreement in effect, real bookings closed on the whole platform), and
   "Platform switch for real bookings: closed".
3. On a **demo** center, **Record a signed agreement** is not offered (demo
   centers never have agreements). As a staff administrator it is not offered
   at all.
4. Do **not** fill the agreement form on a real center unless you hold the
   signed agreement. The full record-and-revoke cycle was tested on the hosted
   project in a rolled-back test on 1 Dec 2026 (nothing kept).
5. If the owner of your real test center opens Classes and groups, the panel at
   the top lists the same missing conditions, and switching bookings on for a
   real class is refused.

## 7. Student side (P12)

1. Student app → **Create an account**: the form asks names, date of birth,
   **WhatsApp number**, email, password, area, system, grade and branch.
   Try `12345` as WhatsApp. **Expected:** refused; `010 1234 5678` accepted.
2. Sign out. Sign in with `you+center@gmail.com` (an account with no student
   profile). **Expected:** **Complete your student profile** (no email or
   password fields). Tap **Not a student? Sign out**. **Expected:** back to
   sign-in; nothing created. Sign in again, complete it. **Expected:** Home
   opens; the account keeps its center-owner role.
3. Explore → Centers: search the Arabic name you gave in section 4, also typed
   differently (أ instead of ا, ة instead of ه). **Expected:** the center is
   found. (The fictional Delta Study Hub now has the Arabic name مركز الدلتا
   للتعليم; it is in Ain Shams, so change your area to see it.)
4. Admin Dashboard → **Approvals → Student profiles to review**: the 15
   profiles the old sign-up made for role holders (including the development
   accounts). Decide each with a reason. **Expected:** "Kept as not a student.
   Nothing was deleted."

## 8. Real catalog management (the procedure for real data)

Use this when the first real center agrees to be listed; not before.

1. **Agreement to be listed:** the center agrees (in writing) to appear on
   Thanawia and gives a consent reference.
2. **Collect** with the templates in `docs/data-collection/templates/` (open
   them in Excel or Google Sheets, save as CSV UTF-8): `centers`, `branches`,
   `teachers`, `affiliations`, `classes`, `schedules`. Only what the center
   and each teacher give you; every row names its `source`, who verified it
   and when. Never copy from other websites.
3. **Verify:** visit or call; check each branch address; confirm each teacher
   personally (identity, subjects, centers); confirm affiliations with both
   sides; confirm prices and times and write the date.
4. **Check the files** (reads files only):
   ```
   cd D:\Thanawia_app
   dart run tool/catalog_csv/validate.dart D:\path\to\your\folder
   ```
   Fix every ERROR; look at every WARNING (possible duplicate teacher or
   center).
5. **Enter or import** on the **production** project only (not created yet):
   a reviewed import script is written when it exists. Until then, a few
   records can be entered by hand in the Admin Dashboard on development to
   rehearse, always ticked **Fictional demo**, never with real people's data.
6. **Verify and publish:** verify the center and teachers in the Admin
   Dashboard (Approvals); invite the owner and teacher accounts; mark addresses
   checked; publish only verified records.
7. **Agreement and bookings:** after the written agreement is signed by both
   sides, record it (platform owner only). Real bookings still need the
   platform switch, which you decide separately at commercial launch.

## 9. After testing (optional clean-up)

- Revoke test access in the Admin Dashboard: Permissions (administrators),
  the teacher record (**Revoke access**), the center (owners), or the Center
  Dashboard Staff page (staff). Revoking keeps the history; nothing is deleted.
- Fictional test centers and teachers can be unlisted or suspended; they are
  never deleted.
- Tell Claude which results passed or failed (P6 to P12); it records them.
