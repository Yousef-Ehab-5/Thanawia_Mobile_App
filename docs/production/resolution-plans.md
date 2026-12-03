# Resolution plans for the open privacy and retention issues

**No final legal policy is written here and nothing in the product changes until you decide.** Each plan states the question, what is true today, the options, what I need from you or counsel, and the engineering that follows each answer. Dates and periods are *yours* (or counsel's) to set: this document does not invent them. Related: `privacy-retention-decisions.md`, `docs/decisions/attendance-data-retention.md`.

## How to use this

For each issue: (1) read "today", (2) take §"Ask" to counsel or decide yourself, (3) tell me the option and the period, (4) I implement the matching engineering with tests and show you before it reaches production. **Order matters:** issue 1 and 3 share a migration; do them together.

## 1. Cash receipts deleted with a student's account

| | |
|---|---|
| **Today** | Deleting a student account deletes the student's profile, registrations, bookings, history, signals **and the cash receipts a center recorded for that student** (cascade). The center loses part of its own cash record |
| **Why it matters** | The receipt is the center's financial record; the student has a right to have personal data erased. The two interests collide. (Whether and for how long a center must keep a receipt is a tax and commercial-law question that depends on Egyptian law: **I do not know the answer and will not guess**) |
| **Options** | **A.** Keep the cascade (centers lose receipts). **B. Anonymize:** keep the receipt (amount, date, center, class, recorded-by) and remove everything that identifies the student, at deletion time. **C.** Refuse deletion while a receipt is inside the legal retention period (tell the student to contact support). **D.** Soft-delete: disable the account at once, purge personal data after the retention period |
| **Engineering I recommend evaluating** | **B**: it satisfies erasure of personal data while preserving the center's record. Work: a migration that changes the receipt's link from the student to an anonymous marker on deletion; update `delete_account` and its test; the center's receipts list shows "Deleted student" for those rows; the receipt-void and audit paths keep working; a SQL test for "delete account keeps the receipt, removes the link, other students' receipts unchanged". About a day, including tests |
| **Ask** (you, counsel, accountant) | Must centers keep receipts, for how long, and may they keep them without the student's name? Should the student see a warning when deleting ("receipts recorded by centers are kept without your name")? |
| **Before launch?** | It must be decided before the **first real receipt**. Until then it only affects demo data |

## 2. Minors' privacy and consent

| | |
|---|---|
| **Today** | Students are under 18. Sign-up collects the student's name, date of birth, mobile and WhatsApp, area and study details. A center registration form also collects a **guardian's name and mobile** and records a consent text version and time. There is **no minimum age or guardian-consent rule beyond the existing age limit, which was kept pending legal review (decision A5/A6)** |
| **Questions for counsel** | (1) Minimum age to create an account alone; (2) is parent or guardian consent required for under-18s, and for which processing (account, registration at a center, attendance records, WhatsApp contact); (3) how consent must be recorded and withdrawn; (4) whether sharing a minor's data with a center and teacher needs separate consent; (5) the required content of the privacy notice for minors; (6) whether the Egyptian personal-data-protection rules apply to this processing and what registration or officer they require. **I am not a lawyer; these are questions, not conclusions** |
| **Engineering options once decided** | **a.** Guardian name/mobile and a consent record at account creation (fields exist on registration forms); **b.** an age gate with a "guardian creates the account" path (parent-managed accounts are currently out of scope: a scope change you would approve); **c.** a consent screen with versioned text and a consent log (extends the existing consent record); **d.** a withdrawal path (delete account already exists) |
| **What I can do now without deciding anything** | Prepare the factual **data inventory** for counsel (what is collected, who sees it, where it lives): the tables of `privacy-retention-decisions.md` §1 and §3 are the starting point; I can produce a per-field list from the schema on request |
| **Before launch?** | Blocker for real students. Not for onboarding centers and teachers |

## 3. Attendance and scan-log retention

| | |
|---|---|
| **Today** | Attendance records (present, late, absent), their append-only history, the QR scan log, and `attendance_recorded` signals are kept until the student's account is deleted (then they cascade). A cleanup of old `attendance_recorded` signals is **prepared but inactive** (`supabase/proposed/`, to be renumbered 37) |
| **Options** | **A.** Until account deletion (today). **B.** A fixed period tied to the academic year (for example "N months after the academic year ends"), then anonymize or delete. **C.** Scan log shorter than attendance (the scan log is for security investigation; attendance is the educational record) |
| **Ask** | Who needs attendance after a year (center, the student, the teacher)? Does the privacy notice promise a period? Is attendance personal data about a minor requiring a shorter period? Your decision on N |
| **Engineering after the decision** | A scheduled job (the maintenance mechanism already exists) that anonymizes or deletes past the period, with a dry-run report first, tests, and a rollback rule; then the proposed signal cleanup is reviewed separately and either activated or dropped |
| **Before launch?** | Decide before the first real attendance is recorded (the pilot's first lecture) so the notice is truthful from day one |

## 4. Financial records retention

| | |
|---|---|
| **Today** | Cash receipts are append-only with void and audit history; no automatic deletion except the cascade in issue 1. Thanawia processes **no payments**; centers collect cash and record it. Registration fees are recorded as the center's fee status, not as money handled by Thanawia |
| **Questions** | How long must a center keep cash records, and in what form? Does Thanawia itself have any record-keeping duty for the platform's receipts (it holds copies of centers' records)? Is a monthly export for the center's accountant needed? |
| **Engineering options** | **a.** Centers' own export (CSV of receipts per period) so the legal record lives with the center: small feature, needs your approval because of the feature freeze; **b.** keep receipts for the period you set, anonymized afterwards (links to issue 1B); **c.** administrators' read-only summary already exists |
| **Before launch?** | Decide the retention period before the first real receipt; the export is a "should have" for the pilot |

## Decisions I need from you, in one list

| # | Decision | Needed before |
|---|---|---|
| R1 | Issue 1 option (A, B, C, D) and, with counsel, the minimum period | First real receipt |
| R2 | Minimum age and guardian-consent model | First real student |
| R3 | Attendance and scan-log retention period | First real attendance |
| R4 | Financial record retention period and whether to build a receipts export | First real receipt |
| R5 | Whether the activation of the attendance-signal cleanup is wanted | After R3 |

Until you answer, deletion, retention and the cleanup proposal **stay exactly as they are**.
