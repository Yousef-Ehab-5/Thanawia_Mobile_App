# QR tickets, check-in, attendance and cash: manual test guide

For the owner. Everything here uses **synthetic demo data on the development project** (or the local emulator build). Nothing is sent to a real person, no money moves (cash is only a record a center writes), and real bookings stay disabled.

Written 2 Dec 2026. The automated results are in `docs/decisions/qr-tickets-and-attendance.md` §8 and `docs/manual-verification-checklist.md` section Q.

## What you need

- The student app on an Android emulator or phone, built against the development project (`--dart-define=BOOKING_SOURCE=server`; see checklist I).
- The **Center Dashboard** in Chrome or Edge on a computer with a webcam (a camera needs HTTPS or `localhost`; `flutter run -d chrome` from `apps/center_dashboard` is `localhost`).
- Your existing development accounts only: a student account, and a center operator account of a **demo** center. Do not create administrator accounts for this.
- A demo class with a confirmed booking for the student and a lecture **today**. If none starts soon, the center can add a lecture for today in the Center Dashboard (Classes, then the group's periods).

## A. The student's ticket

1. Open **Schedule**. Under a confirmed lecture there is a **My ticket** button.
2. More than one hour before the lecture: the ticket says **Not open yet** and shows the time it opens. No QR code. Pull down to refresh; nothing changes before the hour.
3. Within the hour: **Ready to scan**, a QR code on a white card and a backup code such as `K7QM-4XPD`. Watch for about 30 seconds: the QR code and the code change on their own.
4. A screenshot of the QR code stops working after about two and a half minutes. (Optional check: scan an old screenshot at the desk after three minutes: the center sees "expired".)
5. Turn on airplane mode for a minute: the ticket stays for a short time, then says **You are offline** with **Try again**. Turn it off and press Try again.
6. The ticket shows the amount to pay **in cash at the center**, separate from attendance. There is no payment button in the app.

## B. Check-in at the center (Center Dashboard)

Sign in as the demo center's operator. Open **Check-in** in the side menu.

1. Today's lectures show with counts: Expected, Present, Late, Absent, Excused, Not recorded. Open the lecture.
2. **Scan tickets**: allow the camera and hold the student's phone in front of it. The dashboard first shows **Confirm check-in**: the student's name, the class, whether it will be recorded as present or late, and the cash balance. **Nothing is recorded yet.** Press **Confirm check-in** to record it (**Checked in**, or **Checked in late** more than 15 minutes after the start), or **Not this student** to drop it (nothing is written).
3. Scan the same QR code again: **Already checked in**, with the time of the first check-in. No second record is made. A QR code of a **different lecture** (another branch, group or time of your center) is refused with the lecture it belongs to ("This ticket is for ... not this lecture"); nothing is recorded.
4. **Type a ticket code** (button **Find ticket**): type the backup code from the student's phone (spaces and lower case are fine). It also shows **Confirm check-in** before recording. A wrong code is refused; thirty wrong tries in ten minutes block that staff member for a while.
5. In the student app the ticket changes to **Checked in** within a few seconds (it asks the server again, and a live signal makes it faster).
6. A student who did not come: the roster row shows **Not recorded**. **Mark…** then Absent / Excused / Present / Late. A reason is always required and is kept in the lecture's history with your name. Marking is possible from one hour before the lecture.
7. **Cash**: opens the student's receipts. **Record cash** takes an amount (never more than what is due) and an optional note. A student can attend with a balance due, and pay without having attended. Only a center **owner** can cancel a receipt (it stays in the list as cancelled).

### Camera pipeline without a webcam (optional, for a developer)

`apps/center_dashboard/tool/camera_harness.dart` shows only the dashboard's scanner and writes what it reads into the page title. Built with `flutter build web -t tool/camera_harness.dart --output build/camera_harness` and opened in Edge or Chrome started with `--use-fake-device-for-media-stream --use-fake-ui-for-media-stream --use-file-for-fake-video-capture=<a .y4m video of a QR code>`, it proves the browser camera path and the decoder; it is **not** a physical camera, and it calls no server.

## C. The teacher

Sign in to the **Teacher Dashboard** as a demo teacher. Open **Attendance**.

1. The teacher's lectures of the day show with the same counts, updated as the center scans (about a second or two with the live connection).
2. Open a lecture: the students' names and grades, with how each was recorded (QR ticket, typed code, by hand; by the center). **No payment information appears.**
3. Attendance is **read-only** for teachers: there is no Mark button (corrections are made by the center). A teacher cannot see another teacher's lectures.
4. Check-ins no longer fill the **Notifications** list (migration 34); real news such as center requests stays visible.

## D. The administrator (your own account, two-step verification)

Open the **Attendance** section of the **Admin Dashboard**.

1. Totals for Today / 7 / 30 / 90 days: attended rate, present, late, absent, excused, how check-in happened, scans accepted / repeated / refused, corrections, and cash recorded by centers (always labelled as taken at the center, never by Thanawia).
2. A table by center and by day.
3. The **scan log** lists every scan and typed code with its result and the staff member's email, never a student's name. Filter by result and use **Show more**.
4. There is no button to record or change attendance. That is intended: administrators monitor.
5. Also check **Centers, then a center's agreement**: an agreement recorded for a future date reads **Starts <date>** (not "Revoked"); one in effect reads **In effect**.

## E. Refusals worth trying

| Try | Expected |
|---|---|
| A student opens another student's ticket link (`/tickets/<id>/<date>/<hhmm>`) | "No ticket for this lecture" |
| A pending or canceled booking | No ticket |
| Another center's staff scans this ticket | Refused (wrong center) |
| A teacher or administrator uses the scanner | Not available |
| A QR code from yesterday or an edited one | Refused (not valid / expired) |
| Scanning 70 minutes before the lecture | Refused: too early, with the opening time |
| Scanning after the lecture ended | Refused: lecture ended |

## F. Real bookings stay closed

In the Center Dashboard, **Classes**, the **Open bookings** button for a **real** (non-demo) center stays disabled and explains why (not verified, no written agreement in effect, the platform switch is off). Nothing in this feature changes that.

## What this guide does not cover

A **physical** camera of any kind (a laptop webcam, a phone), production HTTPS and camera permission prompts on other browsers, Android and iOS builds on real devices, and anything about real students. Those are listed in `docs/release/production-readiness.md`.
