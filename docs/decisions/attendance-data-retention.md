# Attendance, scan log and cash receipt retention: decision table

Prepared 2 Dec 2026 at the owner's request. **Nothing in this document has been changed in the system.** The behavior described under "Today" is **provisional**, exactly as built in migrations 31 to 35; no retention rule, deletion job or anonymization has been added, and none will be until the privacy and legal requirements are approved. The questions marked **(legal)** are not engineering decisions.

## 1. What is stored

| Data | Table | Contains | Who can read it |
|---|---|---|---|
| Attendance of a student at one lecture | `attendance_records` | booking, lecture date and time, status (present, late, absent, excused), method (QR, typed code, by hand), who recorded it (account and role), when | The student (own); the center's owner and staff; through functions only: the group's teacher (names and grades, no payments) and administrators (counts, no names) |
| History of every change to those records | `attendance_events` | previous and new status, method, actor, role, **reason**, time. Append-only | Nobody through the API (clients get a permission error); read in the database. The corrections are also written to the audit log (migration 35) |
| Scan log | `ticket_scans` | center, the staff member who scanned, method (QR or code), result (accepted, repeated, each refusal), booking and lecture **references**, time. Never the QR text | Administrators (scan log page); no client table access |
| Cash receipts | `payment_records` | booking, amount, optional note (200 characters), who recorded it, when, cancellation with reason and who. Method is always cash | The student (own); the center's owner and staff; the booking's payment status is a summary on `bookings` |
| Audit log of corrections and cancellations | `audit_log` | actor, center, action, the booking, reason, previous status, role. Append-only | Center owners (their center); administrators |
| Live-update signals | `student_events`, `teacher_events` | kind and a reference, no personal data | The owner of the signal. `student_events` older than 14 days are pruned by the maintenance job; **`teacher_events` are not pruned** (one row per check-in; a small number to add before production) |
| Signing key | `ticket_keys` | one secret per database | Nobody (not readable by any client role) |

## 2. What happens today (provisional)

| Event | Attendance records and history | Scan log | Cash receipts | Audit log |
|---|---|---|---|---|
| A booking is canceled (student or center) | **Kept** (the attendance happened); the student's history still shows past lectures only while the booking is confirmed | Kept | Kept; the balance stays recorded | Kept |
| A lecture is canceled or moved | Records of the old lecture are kept (nothing links them to the lecture row) | Kept | Unaffected | Kept |
| The student deletes their account | **Deleted** (cascade through the booking) | Kept, with the booking and the student detached (a reference set to nothing); the staff member stays | **Deleted** (cascade through the booking) | Kept; the actor is detached when the actor's account is deleted |
| A center staff member's or teacher's account is deleted | Kept; the person who recorded it is detached | Kept; the actor is detached | Kept; the recorder is detached | Kept; actor detached |
| A center or period is deleted by a platform operation | Deleted with it (cascade) | Deleted with the center | Deleted with the booking | Deleted with the center |
| Time passes | Kept indefinitely | Kept indefinitely | Kept indefinitely | Kept indefinitely |

Two consequences to look at before real use:

1. **Deleting a student account deletes the center's cash receipts for that student.** A center may need to keep its own cash records for accounting or tax reasons **(legal)**. Today the receipt, and so the center's record that it received the money, disappears with the booking.
2. **Nothing is ever removed on a schedule.** Attendance of a minor therefore lives as long as the account unless the student deletes it.

## 3. Options

| | A. Keep today's behavior (provisional) | B. Retain by purpose, with periods | C. Anonymize instead of deleting |
|---|---|---|---|
| Attendance and history | Deleted with the account; otherwise kept forever | Kept for the academic year plus a stated period (for example 1 year), then deleted; deleted at once on account deletion unless a legal duty says otherwise | Student reference removed; counts and dates kept for the center and teacher |
| Scan log | Kept forever, detached on account deletion | Deleted after a short period (for example 90 days): its purpose is security and support | Kept as anonymous counts only |
| Cash receipts | Deleted with the account | **Kept for the period the law requires for the center's accounts**, but detached from the student's identity on account deletion | Same as B: kept, anonymized |
| Audit log | Kept forever | Kept for a stated period, as it records who changed what | Kept; actors detached |
| Needs | Nothing | A written retention policy, a scheduled job, an approved period per data type, a privacy notice that states them | A reviewed migration for detachment (the references are `not null` for receipts and attendance today) |
| Risk | Missing financial records; over-retention of a minor's data | Wrong period chosen; a job that deletes too much | Re-identification through dates and class sizes in a small group |

## 4. Recommendation (engineering view, not a legal opinion)

1. Keep option A until the questions below are answered; it is the only behavior that never destroys a record without the student asking.
2. Plan for **B with C's detachment for money**: keep receipts as the center's accounting record but detach them from the student on account deletion, instead of deleting them. This needs a migration (receipts keep a booking reference today, which is `not null` and cascades).
3. Prune `teacher_events` like `student_events` (a safe, signal-only job) before production.
4. Do not add any retention or deletion job before the periods are approved in writing.

## 5. Decisions needed from the owner (with legal advice where marked)

| # | Question | Needed for |
|---|---|---|
| R1 | **(legal)** For how long must a center keep proof of cash it received (and may it keep the student's name)? Does that duty bind Thanawia, the center, or both? | Receipts on account deletion |
| R2 | **(legal)** The legal basis and parental-consent position for recording a minor's attendance, and the retention period that follows | Attendance, history, scan log |
| R3 | For how long should a teacher and a center see a former student's attendance after the booking ends? | Roster and history views |
| R4 | May attendance statistics be kept after the student leaves, anonymized (option C)? | Analytics |
| R5 | How long should the scan log and the audit log be kept? | Security and support |
| R6 | Who may ask for an export or a correction of a student's attendance (the student, the guardian, the center)? | Privacy requests |
| R7 | Who is the controller for attendance: the center, Thanawia, or jointly (the written center agreement should say)? | Agreements, privacy notice |

When these are answered, the changes needed are a small number of migrations and one scheduled job, each of which will be reviewed with you before it is applied anywhere.

## 6. The financial record retention issue, in detail (finding 70)

**What is wrong today.** `payment_records` references the booking with `on delete cascade`, and the booking references the student's account with `on delete cascade`. So when a student deletes their account (the in-app "Delete account" function, which is a required feature), **every cash receipt a center recorded for that student is deleted with it**, along with the center's record of how much money it received for that booking. The booking's payment summary disappears too.

**Why it matters.** A center that took cash at the desk may need to keep that record for its own accounts and tax obligations, independently of the student's later wish to erase their data **(legal)**. Today the center cannot. The audit log keeps an entry for each receipt (`record_cash_payment` with the amount) because the audit log is not tied to the booking, so the fact that money was recorded survives, but the receipt itself (amount, date, note, who recorded it, any cancellation reason) does not.

**What is not wrong.** Receipts are never deleted by normal use: only an owner can cancel one, a canceled receipt stays in the list, and nothing deletes receipts on a schedule.

**Options (none applied).**

| | What changes | Cost and risk |
|---|---|---|
| A. Leave as is | Receipts go with the account | No work; the center loses its record. Only acceptable if the law and the center agreement say receipts are Thanawia's convenience record and not the center's books |
| B. Detach, keep amounts | On account deletion the receipt keeps its amount, date, center and booking reference, loses the link to the student (the scan log already keeps its rows with the booking reference set to nothing) | A migration: `payment_records.booking_id` stops cascading and the booking keeps a student-less husk, or receipts get their own `center_id` and `booking_ref` columns. Needs the legal retention period (R1) and a purge job after it |
| C. Export before delete | The student deletion first writes the center's receipt into a center-owned record | New table and flow; heavier than B |

**Recommendation (engineering view).** B, after R1 is answered. Until then keep A and tell centers, in the written agreement, that receipts exist for the center's convenience and are removed if the student deletes the account. **Nothing in account deletion or retention has been changed.**

**What is needed to decide.** R1 and R7 in section 5; whether the center's own books are the legal record (so Thanawia's receipts need not be kept) or Thanawia's receipts are (so they must be).
