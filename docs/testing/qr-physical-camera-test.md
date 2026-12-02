# Physical camera test of the QR check-in: exact instructions

For the owner. This is the one test no synthetic run can replace (checklist Q2). It uses **fictional data on the development project** and the existing demo center and accounts; nothing is created for real people and no money moves. Allow about 30 minutes.

**Before you start:** migration 35 is applied on the hosted development project (verified 2 Dec 2026), so the dashboard's scanner works against it. If you use a different project, apply migrations 1 to 35 there first.

## What you need

| Item | Detail |
|---|---|
| A computer with a webcam | Windows laptop with Chrome or Edge (current). A desktop with a USB webcam also works |
| A phone | Android (the student app, development build against the hosted project) **or** any phone with a browser, used only to show a QR code. The Android build is `flutter build apk --debug --dart-define=BOOKING_SOURCE=server` with your git-ignored `env/supabase.json` |
| The Center Dashboard | From `apps/center_dashboard`: `flutter run -d chrome` (opens on `http://localhost:...`, which browsers treat as secure, so the camera is allowed). A deployed address would need HTTPS |
| A demo center and a staff account | Your existing center operator account for a **demo** center. Do not create new administrator accounts |
| A student account with a confirmed booking | A demo student with a confirmed booking for a lecture **today**. If none starts soon, in the Center Dashboard open **Classes**, the group, its period, and add or move a lecture to today, starting within the next hour (the ticket opens 60 minutes before the start) |
| Good light | A normal room; no need for a studio |

## Part 1: the ticket on the phone

1. Sign in to the student app as the demo student. Open **Schedule**. Under today's lecture tap **My ticket**.
2. Expected: **Ready to scan**, a black-and-white QR code on a white card, a backup code such as `K7QM-4XPD`. If it says **Not open yet**, the lecture is more than an hour away: change its start time (above) or wait.
3. Set the phone's screen brightness to about 70 to 100 percent and turn off auto-rotate. Keep the app open on the ticket. Do **not** take a screenshot for this test.

## Part 2: the camera at the desk

1. On the computer, sign in to the Center Dashboard as the demo center's staff member. Open **Check-in** in the side menu. Open today's lecture (**Open**).
2. Press **Scan tickets**. The browser asks to use the camera: choose **Allow**. If you pressed Block by mistake: click the camera icon at the right of the address bar, set the camera to Allow, reload, and try again.
3. Hold the phone 15 to 30 cm in front of the webcam, screen facing the lens, the QR code filling about a third of the picture, steady.
4. Expected within 1 to 3 seconds: a card **Confirm check-in** with the student's name, the class, "Will be recorded as present" (or **late** if more than 15 minutes after the start), the cash balance, and the line "Nothing is recorded until you confirm." The attendance counts of the lecture have **not** changed.
5. Press **Not this student**. Expected: the card disappears and nothing is recorded. Show the QR again and press **Confirm check-in** this time. Expected: **Checked in** (or **Checked in late**).
6. Within about 25 seconds, the phone's ticket changes by itself to **Checked in: You were marked present at ...**
7. Show the same QR again to the camera. Expected: **Already checked in** with the first check-in time. The lecture's "Present" count must not go up a second time.

Write down for each step: pass or fail, the distance, the lighting, how long the read took.

## Part 3: things that must be refused

Do each with the scanner open on the same lecture:

| Try | Expected |
|---|---|
| A **screenshot** of the QR (take one, wait 3 minutes, show it from another device) | "This QR code has expired." |
| The ticket of a student booked in a **different lecture of the same center** (another branch or time) | "This ticket is for ... not this lecture. Nothing was recorded." |
| A QR code from any other app (a website's QR) | "This is not a valid Thanawia ticket." |
| Cover the camera or turn off the computer's Wi-Fi after the card **Confirm check-in** appears, then press Confirm | "You're offline. Nothing was recorded." The card stays; no success is shown; the roster shows no change. Turn Wi-Fi back on and press Confirm again: it records |
| Wait more than 2 minutes on the **Confirm check-in** card, then press Confirm | "The confirmation ran out ... Nothing was recorded." Scan again |

## Part 4: the typed code (no camera)

1. Press **Type a ticket code** (close the scanner first). Type the backup code from a second student's phone.
2. Press **Find ticket**: the same **Confirm check-in** card appears; press it. Expected: **Checked in**, and the roster shows "Typed code" as the method.
3. Type a wrong code (for example `ZZZZ-ZZZZ`). Expected: "That code does not match a ticket for this lecture." Do **not** type 30 wrong codes unless you want to see the temporary block.

## Part 5: the other applications while you scan

Keep the **Teacher Dashboard** (a demo teacher of that class) open on **Attendance** and the **Admin Dashboard** (your own account, two-step verification) on **Attendance**. Expected: the teacher's counts follow the center's scan within a few seconds (read-only: there is no Mark button); the administrator's figures follow within 15 seconds and show the scan in the **scan log** (the staff member's e-mail, the class, never the student's name).

## Record the result

Copy this into the checklist (Q2) with your own values:

```
Date / browser and version / webcam / phone and screen brightness:
Part 2 step 4 (read time, distance, lighting):        pass / fail
Part 2 step 5 (confirm, then Checked in):              pass / fail
Part 2 step 6 (phone ticket changed by itself):        pass / fail
Part 2 step 7 (duplicate refused):                     pass / fail
Part 3 (five refusals):                                pass / fail each
Part 4 (typed code):                                   pass / fail
Part 5 (teacher read-only, admin scan log):            pass / fail
Anything that did not read, flickered, or felt slow:
```

## If the camera does not read the code

| Symptom | Try |
|---|---|
| The browser never asks about the camera | The page is not secure. Use `localhost` (not an IP address) or HTTPS |
| "The camera could not be opened" | Another program (Teams, Zoom) is using it; close it. Check the camera permission for the site |
| The picture shows but nothing is read | Move the phone closer or farther; raise the brightness; avoid glare from a lamp on the phone's glass; tilt slightly |
| It reads, but says expired | The phone and computer are fine; the QR is more than 2 minutes old. Reload the ticket on the phone |
| It reads but is refused as another lecture | You opened a different lecture in the dashboard than the one on the ticket |

A failure of the read itself (not a refusal) is the finding that matters: note the distance, light and phone model, so the scanner (the jsQR decoder and its frame settings, `apps/center_dashboard/lib/ui/browser_qr_scanner.dart`) can be tuned.

## After the test

Nothing needs cleaning up: attendance records belong to demo data. If you want to repeat the test, in the Center Dashboard use **Mark…** to set a student back to "Absent" with a reason, or use another demo student.
