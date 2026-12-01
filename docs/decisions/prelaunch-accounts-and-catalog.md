# Pre-launch refinement: role-specific accounts and real catalog onboarding

Owner's instruction of 30 Nov 2026 (the feature freeze is reopened for this
scope only). Built on branch `prototype-and-accounts`; migrations 28 and 29.
This record covers the account architecture, the activation screens, the
invitation review, catalog onboarding and data collection, center agreements
and the booking gate, the production import strategy, the compatibility
analysis, the security review and the test results.

**Status on the hosted development project (1 Dec 2026):** migrations 28,
29 and 30 are applied and recorded; the hosted schema is identical to
migrations 1 to 30 in every compared kind. Migration 28 was applied by Claude
(30 Nov 2026). The connector declined migration 29; the owner applied it in
the SQL editor (1 Dec 2026) and Claude recorded it without rerunning it.
Migration 30 corrects the one function whose Arabic letters were corrupted on
the way into the editor (section 12).

## 1. What was wrong (owner's UAT findings)

1. `handle_new_user()` created a student profile for **every** new account and
   refused a sign-up without student metadata. Center owners, staff, teachers
   and administrators had to register as students first.
2. An account could not be created in Supabase Authentication directly (the
   same trigger failed without metadata).
3. A real class could not open for bookings because no written agreement could
   be recorded anywhere (correct behaviour, but with no workflow behind it).

## 2. Account architecture (migration 28)

One sign-in identity per person (Supabase Auth, one table `auth.users`), never
four auth systems. Everything else is attached to it:

```
auth.users (identity: email, password hash, MFA factors, sessions)
 │
 ├── account_profiles      1:1, every account. full_name, phone (E.164).
 │                          No role, no school data. Own read/update only.
 ├── student_profiles      0..1, students only. names, date of birth,
 │                          WhatsApp (E.164), area, system, grade, track,
 │                          status: active | review | retired.
 │        └── registrations, bookings (insert requires status = active)
 ├── role_grants           0..n. center_owner / center_staff (center_id),
 │                          teacher (teacher_id), thanawia_admin (admin_level
 │                          staff | owner). Written only by audited server
 │                          functions (invitations, administrator actions).
 │        ├── centers ── branches ── offerings (classes) ── booking_periods
 │        └── teachers (account_id links the teacher's own account)
 └── account_suspensions   0..1 active. A suspended account reads and changes
                            nothing (migration 24).
```

Rules:

- **A student profile never grants a role, and a role never needs a student
  profile.** One identity can hold several roles and a student profile.
- **Auth metadata is never read for authorization.** `handle_new_user()` copies
  the person's own details into the profiles and then clears them from the
  editable metadata. A sign-up that claims `role`, `admin_level` or a center in
  its metadata gets nothing (tested locally and on hosted).
- A student profile is created only by an explicit student sign-up
  (`account_kind = 'student'`, WhatsApp number required, every study rule
  checked), by the previous student metadata shape (older app builds and tests),
  or later by `complete_student_onboarding()` for a signed-in account.
- **Only an active student profile registers or books** (triggers on
  `registrations` and `bookings`). Student counts (`student_account_ids()`)
  count active profiles.
- Profiles the old sign-up made for accounts that hold a role and never
  registered or booked are marked **review**: kept, not deleted, not counted,
  unable to book. An administrator decides each one with a reason (active again,
  or retired), audited; the person can also complete student onboarding
  themselves.

## 3. Screens

| Where | Screen | What it asks | What it never asks |
|---|---|---|---|
| Student app | Create account | First, second and last name, date of birth, **WhatsApp number**, email, password, area, education system, grade, track when the system and grade have tracks | A role |
| Student app | **Complete your student profile** (after signing in with an account that has none) | The same student details without email and password; "Not a student? Sign out" leaves without creating anything | A role |
| Center Dashboard | **Activate your account** | Invitation code, full name, email, mobile, password, confirm password | School details |
| Teacher Dashboard | **Activate your account** | The same; links the account to the teacher profile Thanawia prepared | School details |
| Admin Dashboard | **Activate your account** | Invitation code, full name, email, password, confirm password; then two-step verification before anything opens | School details, a mobile |

Activation works for a **new** account (created with the person's own details
only) and an **existing** one (same email and password: the second role is
added to the same identity, no duplicate account). The invitation is redeemed
only after the account exists and is signed in, so creating an account never
consumes an invitation.

Screenshots (outside the repository): `D:/Thanawia_review/prelaunch/`.

## 4. Invitation architecture review

Unchanged and verified: single use; 7-day expiry; revocation; bound to the
invited email, which must be **confirmed**; the code stored as a SHA-256 hash
(about 74 random bits); one generic refusal (`invalid_code`) for a wrong, used,
revoked, expired or someone else's code; 10 failed attempts per account per
hour; acceptance in one transaction (grant, teacher link, invitation status,
audit); privilege restrictions (centers invite staff only; only platform owners
invite administrators; an administrator invitation always gives the **staff**
level; promotion is a separate, audited owner action; no self-promotion; the
last platform owner cannot be removed).

**Enumeration.** With email confirmation on (production), sign-up answers a new
and an existing email the same way (no session), and the screens say the same
words for both. In development (confirmation off) an existing email is opened
only with its own password; any other answer is the same generic sentence.

**Email confirmation.** `accept_invitation` already requires a confirmed email.
In production, activation becomes: create the account, open the confirmation
link, sign in, enter the code (the dashboards say this; the code stays valid
until it expires). No email service was bought or switched on.

**Development testing mode.** Email confirmation stays off on the development
project only (unchanged), so fictional `@example.com` accounts can activate
without a mailbox. This must not be copied to production (release checklist).

## 5. Real catalog onboarding (migration 29)

| Record | Fields added | Who edits |
|---|---|---|
| Center | Arabic name, logo (center's photo folder), business email, website | Center owner (Center Dashboard, profile) or administrator |
| Branch | Map position (latitude, longitude); **address check date** | Position: center owner. Address check: administrator only, with how it was checked; any later change of address, area or position clears it |
| Teacher | Arabic name; **approved subjects** (`teacher_subjects`, the main subject always included) | Administrator |
| Class | (unchanged) system, grades, tracks, subject, academic year (migration 21) | Center |

Decisions:

- **Teacher profile vs class information.** Grades and education systems are
  not stored on the teacher: they come from each class's validated
  classification. The teacher profile holds who the teacher is (names,
  biography, photo, approved subjects, affiliations).
- **One person, one teacher record.** Before a new teacher is created, the
  Admin Dashboard shows teachers with a similar name (English or Arabic; titles
  such as Mr., Dr., أستاذ and Arabic letter variants ignored,
  `admin_find_similar_teachers`). The CSV validator warns the same way.
- **Real and demo never mix**: a class's teacher, branch and center, a branch's
  center and an affiliation's teacher and center are all demo or all real, and
  `is_demo` never changes after creation (so real data cannot be relabelled demo
  to pass the gate).
- **Search** finds Arabic names too, with the same normalization on the server
  and in the app.
- **Nothing is scraped or invented.** Every real record comes from the center
  or teacher, with their consent, and is verified before publication.

### Data collection and verification workflow

1. **Agree with the center** (owner or manager) to be listed; record their
   consent reference.
2. **Collect** with the templates in `docs/data-collection/templates/`
   (`centers`, `branches`, `teachers`, `affiliations`, `classes`, `schedules`),
   filled from what the center and each teacher give, never from other sites.
   Each record names its `source`, who verified it and when.
3. **Verify**: visit or call the center; check each branch address on site or
   with the center (then mark it checked in the Admin Dashboard); confirm each
   teacher with the teacher themselves (identity, subjects, which centers);
   confirm each affiliation with both sides; confirm prices and lecture times
   with the center and record the date.
4. **Check the files**: `dart run tool/catalog_csv/validate.dart <folder>`
   (read-only). Errors must be fixed; duplicate warnings are looked at by a
   person.
5. **Import** (production only, owner-approved, see section 7), as drafts.
6. **Review in the dashboards**: administrators verify the center and the
   teachers; center owners activate their accounts by invitation and complete
   their profile.
7. **Publish**: only verified records are listed; contact numbers only when
   verified; photos only with permission.

## 6. Center agreements and the real-booking gate (migration 29)

- `center_agreements`: reference, signing date, effective dates, who recorded
  it and when, status; revocation with a reason. One active agreement per
  center. No client reads the table; administrators read it through
  `admin_center_agreements`.
- **Recorded only by a platform owner** at aal2, who states (checkbox and
  written statement, at least 10 characters, into the audit log) that they hold
  the agreement signed by both the center and Thanawia. Never recorded
  automatically; never for a demo center. Revoking closes bookings of the
  center's real classes at once; confirmed bookings stay.
- **A real class takes bookings only when all four hold**: the center is
  verified, not suspended, has an agreement in effect today, **and** the
  platform switch `platform_flags.real_bookings_enabled` is on. Checked when
  bookings are switched on, when a booking is requested and when one is
  confirmed. **The switch is off and has no function to turn it on**: it is an
  owner decision taken later in the production project's SQL editor. An
  agreement alone never opens real bookings.
- The Center Dashboard shows the owner **what is missing** (in words) at the top
  of Classes and groups before they try to open bookings
  (`center_booking_eligibility`). Demo centers see a note that their bookings
  are a labelled simulation.

## 7. Production provisioning and catalog import strategy

- The development project stays fictional. **No real personal information is
  copied into it**; real catalog data goes only to the production project.
- The production project (Phase 8 proposal, not created) gets migrations 1 to
  29 and **never** `supabase/seed/*` or `supabase/dev/*`. Release builds refuse
  demo data (unchanged).
- Real data is never marked demo, and demo is never imported (the validator
  refuses `is_demo` other than `false`; the server refuses mixing and
  relabelling).
- **Import**: from validated CSV files, by a reviewed, version-controlled
  script run once by the owner (or with the owner's approval) as drafts
  (`status = 'draft'`, unverified), in one transaction, with a dry run on a
  scratch copy first. The import script is written when the production project
  exists (its IDs and catalog lists are needed); this record fixes its rules.
- The real catalog can be prepared and published **before** commercial
  bookings: listings and classes are visible; bookings stay closed by the gate.

## 8. Migration compatibility analysis

| Existing thing | After migration 28 / 29 |
|---|---|
| Account IDs, passwords, sessions, MFA factors | Untouched (no change to `auth.*` other than clearing profile keys from new sign-ups' metadata) |
| Role grants, administrator levels, teacher links, affiliations | Untouched. The owner's personal platform-owner grant is unchanged (verified) |
| Student profiles with any registration or booking | Unchanged, `active` |
| Student profiles of role holders with no registration or booking (15 on hosted) | `review` (kept). Verified on hosted: 18 accounts, 18 account profiles, 18 student profiles (3 active, 15 review), 1 active platform owner, 4 MFA factors, before and after |
| Registrations, bookings, history, schedules | Untouched; new inserts need an active student profile |
| Suspension, deletion | Unchanged; deleting an account removes its account profile with it (cascade) |
| Older student app builds | Their sign-up metadata shape still creates an active student profile (no WhatsApp) |
| Dashboards and app before migration 29 | Read the new fields tolerantly (`select *`, separate eligibility read); saving details needs migration 29 |
| Existing real class on hosted (1, the owner's test) | No booking periods, bookings closed; after migration 29 it opens only through the gate |

Undo (development only): migration 28 restores `handle_new_user` and
`validate_student_profile` of migration 3 and drops the new objects; migration
29 drops its objects and restores `validate_group_booking_settings` of
migration 9. No undo deletes accounts or bookings.

## 9. Security review (findings 48 to 55)

| # | Finding | Status |
|---|---|---|
| 48 | Every new account became a student (role holders had student profiles; student counts included staff) | **Fixed (28):** student profiles only for students; old ones under review; counts use active profiles |
| 49 | Profile data came from editable metadata, which stayed on the account | **Fixed (28):** copied once by the server, then cleared; never used for authorization (tested: a sign-up claiming owner level gets nothing) |
| 50 | Accounts without a student profile could reach student-only writes through functions that assumed one | **Fixed (28):** triggers refuse registrations and bookings without an active student profile, whatever the path |
| 51 | No record of written agreements; the only gate was a free-text reference on the class | **Fixed (29, pending on hosted):** owner-only agreements with dates, statement and audit; four-condition gate checked on enable, request and confirm; a platform switch with no setter |
| 52 | Real and demo records could be combined or relabelled | **Fixed (29, pending on hosted)** |
| 53 | Duplicate teachers could be created for one person | **Mitigated (29):** similar-name check before creation; CSV warnings |
| 54 | Center business details and branch positions are public | **By design:** business contacts the center chose to publish; personal numbers are never collected here; verified contact numbers stay in `contact_channels` |
| 55 | Development activation relies on email confirmation being off | **Development only:** production turns confirmation on (release checklist); acceptance already requires a confirmed email |

## 10. Tests (all run 30 Nov 2026)

- Student app: `flutter analyze` 0 issues; `flutter test` **1 952 passed**
  (55 skipped by tag: benchmark and local REST, unchanged).
- Center Dashboard 43, Teacher Dashboard 24, dashboard kit 10, Admin
  Dashboard 35: all passed; 0 analyzer issues in each project.
- CSV validator: 7 tests passed.
- SQL (local PostgreSQL 17, migrations 1 to 29): **all files passed**,
  including `account_architecture_test.sql`, `invitation_activation_test.sql`
  and `catalog_agreements_test.sql`; concurrency tests passed.
- REST contract and isolation tests on the local PostgREST: **38 passed** (the
  contract fixture's real group now has a real teacher and stays closed: it
  mixed demo and real records, which migration 29 refuses).
- Hosted (migration 28 only): `account_architecture_test.sql` steps 1 to 10
  passed (step 11, deleting a test user, left out: the connector declined such
  deletes before; deletion is covered by the earlier hosted delete-account
  test); `invitation_activation_test.sql` passed; both rolled back, nothing
  left behind (verified).
- Hosted real sessions (`p8_uat.py`, fictional `uat8.*@example.com` accounts):
  **21/21 passed**: new student with WhatsApp; student sign-up without
  WhatsApp refused; account without metadata gets only an account profile and
  cannot register; metadata claiming a role gets nothing; staff activation (new
  account, staff only, no student profile); wrong email, used and revoked codes
  refused; an existing student accepts a staff role (two roles, one identity);
  a staff account completes a student profile (study rules enforced); existing
  student, center owner and teacher accounts keep working; a profile under
  review cannot book.
- Center Dashboard activation through the real UI against hosted: staff role
  only, name and phone saved, no student profile.
- Student app (debug build against hosted, Pixel 7a emulator): the sign-up form
  shows the WhatsApp field; signing in with the fictional account that has no
  student profile opens "Complete your student profile" (no email or password
  fields) instead of refusing the account.

**Not run on hosted** (need an owner-level administrator: the platform owner
revoked the development administrator accounts on 30 Nov 2026 at 11:42 and
11:44 UTC, and new administrators are not created behind the owner's back):
center-owner, teacher and administrator activation with real sessions; agreement
recording; everything of migration 29. These are covered by the local SQL tests
and widget tests and are listed for the owner in checklist P.

## 11. Remaining production blockers (added to the release checklist)

1. (Done 1 Dec 2026: migration 29 applied by the owner, verified; migration 30
   applied.) Production applies migrations 1 to 30 **from the files, never by
   copying text** (finding 56).
2. Email confirmation, SMTP and invitation emails (release items 5 to 7):
   activation in production needs them.
3. Written agreements with real centers, recorded by a platform owner; the
   platform switch stays off until the owner decides commercial launch (D1).
4. The production import script (section 7), written when the production
   project exists.
5. Privacy notice: name the WhatsApp number and the account profile (name,
   phone) among the data collected.

## 12. Verification after migration 29 (1 Dec 2026)

**Findings 56 to 58**

| # | Finding | Status |
|---|---|---|
| 56 | `normalize_search_text` reached the hosted project with its Arabic letters re-encoded (UTF-8 read as Windows-1252) when migration 29 was copied into the SQL editor; Arabic duplicate checks and title removal did not work there. Every other object matched | **Fixed (migration 30):** the function written with Unicode escapes only; identical results; the SQL test now also checks exact escaped values. Lesson for production: apply migrations from the files (CLI or file upload), and compare the schema afterwards, as done here |
| 57 | Migration 29's `teacher_subjects` made the API embed of `subjects` from `teachers` ambiguous (PGRST201): the Center Dashboard's Teachers and Center profile pages and the Teacher Dashboard's profile could not load. Not caught locally because no test ran the dashboards' own queries against the API | **Fixed (`6054d56`):** the three queries name `teachers_main_subject_id_fkey`; verified on hosted through the UIs; a guard test scans every application's queries for the ambiguous form |
| 58 | The dashboards kept Riverpod's default retries, so a permanent error showed a spinner for about 40 seconds before the error screen | **Fixed (`6054d56`):** only offline reads are retried, three times at most; other errors show "Try again" at once |

**Results** (details in checklist P, 1 Dec 2026)

- Schema comparison: identical to migrations 1 to 30 (after migration 30).
- Your platform-owner grant and authenticator: unchanged; not used.
- Hosted SQL tests, rolled back, nothing kept: catalog and agreements (the step
  that switches real bookings on was replaced by a check that a verified
  center with an agreement still cannot open a real class or take a booking);
  invitation activation (owner, teacher and administrator without a student
  profile; administrator at staff level, blocked until two-step verification).
- Real sessions: migration 29 functions 47/47; journey 25 passed, 2 skipped
  (administrator), 0 failed; negative checks 27/27 refused (one with a
  different reason: the former administrator is no longer one); integration
  12/12 (administrator report skipped).
- Search: the app's own catalog loader and search engine against hosted found
  a fictional center by English and Arabic name with spelling variants.
- State: switch off; no agreement; no real class open; no real booking; no
  mixed records.
- All four applications connected to hosted and working (student app on the
  emulator; Center and Teacher dashboards in the browser; Admin Dashboard
  sign-in and activation screens).
- After the fixes: Center Dashboard 43, Teacher Dashboard 24, Admin Dashboard
  35, kit 11 tests passed; analyzers 0 issues.

**Left for the owner:** the administrator, teacher and center onboarding with
your own accounts (`docs/testing/prelaunch-onboarding-manual-test-guide.md`,
checklist P6 to P12), and the decisions on the 15 profiles under review (P4).
