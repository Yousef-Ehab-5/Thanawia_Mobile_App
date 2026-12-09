# Your actions after migrations 43 to 49

For the platform owner. **Only after** migrations 43 to 51 are applied and verified ([upgrade guide](migration-readiness-43-51.md)). You do these yourself, with real information only. Nothing here opens real booking or registration.

## 0. Run the applications against the hosted development project

All use `env\development.json` (the hosted development project). Open one PowerShell window per application.

```powershell
cd D:\Thanawia_app\apps\admin_dashboard
flutter run -d chrome --dart-define-from-file=../../env/development.json
```

```powershell
cd D:\Thanawia_app\apps\center_dashboard
flutter run -d chrome --dart-define-from-file=../../env/development.json
```

```powershell
cd D:\Thanawia_app\apps\teacher_dashboard
flutter run -d chrome --dart-define-from-file=../../env/development.json
```

Student app, on the Android emulator (start it first):

```powershell
cd D:\Thanawia_app
$env:THANAWIA_APP_ID_SUFFIX=".dev"
flutter build apk --release --dart-define-from-file=env/development.json
C:\Developement\andriodsdk\platform-tools\adb.exe install -r build\app\outputs\flutter-apk\app-release.apk
C:\Developement\andriodsdk\platform-tools\adb.exe shell monkey -p com.thanawia.app.dev -c android.intent.category.LAUNCHER 1
```

Skip the first two lines of that block if the APK I built is still current.

## 1. Archive Reda Elfarouk's disconnected profile

1. Admin Dashboard → sign in with two-step verification → **Teachers** → open Reda Elfarouk. Check it is the profile you mean (it has no linked account).
2. Under **Account and profile lifecycle** press **Archive the profile**, write the reason, **Archive**.
3. Expect: an **Archived** label; the student app no longer shows the profile. **Restore (unlisted)** undoes it. Do not use **Delete permanently**.

## Before sections 2 to 4: the teacher

Choose a real teacher who has asked for this. In **Teachers** check: verified, not suspended, not archived, the subject is among **Approved subjects**, and a teacher account is linked.

## 2. An independent (center-free) class

1. Teacher Dashboard (that teacher's account) → **My classes** → **New independent class**.
2. Fill in **Class type**, **Delivery**, title, grades, **Subject**, **Academic year**, price, capacity, **Starts on**, **Ends on**, weekly times, and how students pay you directly. Dates are `YYYY-MM-DD`, times 24-hour.
3. **Save draft**, check it, then **Submit for review**.
4. Admin Dashboard → **Classes** → **Independent classes waiting for review** → **Approve** (publishes it; booking stays closed) or **Send back** with a note.

## 3. A private group

As in section 2 with **Class type: Private group** and a **Private group name**. In-person and hybrid groups also need an area and the meeting address. The address is private: only confirmed students see it.

## 4. An online class

As in section 2 with **Class type: Independent online class**; delivery is **Online**. Name the platform. The join link is private: only confirmed students see it. **Check it before submitting:** once any student has requested an independent class (sections 2 to 4), its details, times and link can no longer be changed.

## 5. Approve a teacher's center-class proposal

1. Teacher Dashboard → **My classes** → **Propose a center class** → choose **Center and branch** → **Send to the center**. The teacher must be an active teacher of that center.
2. Center Dashboard (that center's account) → **Classes** → **Class proposals from your teachers**.
3. Read it, then **Approve** (saved as a draft class: check it, then list it) or **Decline** with a reason.

## 6. Learning-platform and social links

* **By the teacher:** Teacher Dashboard → **My profile** → **Your public links** → **Add** or **Change**. Then Admin → **Teachers** → the teacher → **Professional profile and links** → **Approve**.
* **By you:** the same section → **Add or change a link**.

Only `https` addresses on the platform's own website, or an Egyptian mobile number for professional WhatsApp. Use only addresses the teacher gave for public use. Never enter a password.

## 7. Prepare a class for future real booking (do not open it)

Follow [first-real-class-checklist.md](first-real-class-checklist.md), **sections 1 to 4 only**: the listing, the verified center or approved independent class, the signed written agreement (record it only if it really exists), a booking period with its price and seats. **Stop before section 5.** The platform switch stays off, so the class keeps showing that booking is not open.

Booking protection (migration 50) is part of the upgrade; verification must have passed.

## What to tell me

For each section: done, or the exact message shown. Do not send passwords or students' details.
