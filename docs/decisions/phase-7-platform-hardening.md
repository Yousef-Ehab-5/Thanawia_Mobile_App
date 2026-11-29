# Phase 7: catalog integration, lifecycle history, live sync and hardening

Owner's instruction of 29 Nov 2026 (Phase 7A to 7G). This record states what was
built, the decisions an engineer could take alone, and what stays for the owner.
Results of hosted checks are in `docs/manual-verification-checklist.md` (section N).

## 7A. Explicit class classification

See `docs/decisions/education-catalog.md`, section "Class classification
(Phase 7A)". Migration `…000021_class_classification.sql`.

## 7B. Lifecycle history of registrations and bookings

Migration `…000022_lifecycle_history.sql`.

**What is recorded.** One row in `lifecycle_events` per state change, written by
triggers on `registrations`, `bookings` and `correction_requests` in the same
transaction as the change:

| Record | Events |
|---|---|
| Registration | requested · details updated · correction requested · resubmitted · confirmed · rejected · canceled · fee status changed · change requested · change applied |
| Booking | requested · confirmed · rejected · canceled · hold expired · payment status changed |

Each row keeps the entity, previous and new status, the actor's role
(`student`, `center_owner`, `center_staff`, `admin`, `system`, `other`), the
administrator's account id (administrators only, for accountability), the
business time (`app_now()`; for an expired hold, the moment the hold ended), the
recording time, the reason, and a few safe details (period, version, fee or
payment status before and after). The registration form and contact details are
never copied into the history.

**Decisions.**

1. **Triggers, not function edits.** Every status write already goes through a
   handful of server functions; a trigger on the table records all of them,
   including future functions, and cannot be forgotten. The actor's role is
   derived from the signed-in account and its grants at the time of the change.
2. **No duplicates on retries.** An idempotent retry changes no row, so no
   trigger fires; an update that changes no tracked column writes nothing.
3. **Original confirmation time.** `confirmed_at` (registrations and bookings)
   is set once when the row becomes confirmed and can never change. Rows still
   confirmed when the migration ran took their `decided_at` (exact for them);
   rows already ended keep it empty: unknown, not invented.
4. **No invented history.** Records created before migration 22 have no
   "requested" event; every timeline answers `complete: false` for them and the
   apps say "only the changes recorded since are shown".
5. **Append-only.** No client privilege on the table (not even select); a
   trigger refuses every update and every delete except the cascade of an
   account, registration or booking deletion.
6. **Privacy and account deletion.** A student's history is deleted with the
   account (cascade), like their registrations and bookings. An administrator's
   `actor_id` has no foreign key (decision A8 allows no new "set null"
   exception without the owner); after that administrator account is deleted
   the id matches nobody.
7. **Scoped timelines.** `my_lifecycle_history` (the student's own records;
   actors shown as you / the center / Thanawia / automatically; no account ids,
   no period ids), `center_lifecycle_history` (members of the record's center;
   owner or staff role, no account ids), `admin_lifecycle_history`
   (administrators at aal2; account ids of administrator actions; every read is
   audited as `view_history`). **Teachers get no timeline**: their roster and
   event feed already say who is enrolled and when, which is the minimum their
   work needs.
8. **Retry requests** (a student asking for one more submission) are not part
   of a registration's history: they are not tied to one registration. They
   stay in `retry_requests` with their own status and decision time.

**Apps.** Student app: a "History" card on the booking and registration pages
(server mode only; the labelled simulation keeps no server history and shows
none). Center Dashboard: a "History" button on every booking request and
registration card. Admin Dashboard: "Lifecycle history" in the booking detail
and a history dialog on every registration row.

## 7C. Annual registration policy in the Center Dashboard

No migration: the existing `center_set_registration_policy` (migration 9,
owners only, every value validated on the server) is used as it is.

**What was built.** The Registrations page starts with one card per planned
academic year (the year containing today and the next one): whether the center
accepts applications, the window, the fee (paid at the center; the app takes no
money), applications per student, how long booking requests are held, the
cancellation notice, how many listed classes need a registration, and what
students must provide (name, grade, area, guardian name and mobile; own mobile,
school and note optional). Owners change it in a dialog that checks the same
ranges as the server and says what a change does; staff read it.

**Impact of a change (stated in the dialog, verified in the server code).**

| Change | Effect |
|---|---|
| Applications off, or a shorter window | New applications only (`submit_registration`). Confirmed registrations and bookings stay valid; waiting applications can still be decided (`decide_registration` does not read the policy). |
| Fee | New applications (the fee is copied onto each registration when sent). |
| Hold | New booking requests (`hold_ends_at` is fixed when requested). |
| Cancellation notice | Every booking from then on, confirmed ones included (`cancel_booking` reads the policy when the student cancels). |

**Inconsistency resolved.** The Center Dashboard always sent
`p_requires_registration = true` when opening or closing bookings, silently
turning the rule back on for a class set otherwise. It now reads the class's
`requires_registration`, sends it back unchanged, and offers an explicit
"Book without registration" / "Require registration" action with a
confirmation that existing bookings are not changed. A student with a pending
registration may still request (the server allows it); confirmation still
needs a confirmed registration (hard rule 10).

**Known limitation (documented, not changed).** Applications are accepted only
under the policy of the academic year that contains today
(`current_policy`), so a center cannot take applications for next year before
that year starts. Changing this is a product decision (early registration);
the dashboard shows the next year's card so the owner can prepare it.

**Online classes: ownership (review).** A center class is always in person at
one of the center's branches (`branch_id` required by the center functions;
migration 9). An offering with no branch (online) has no center: no center
owner, staff member or center policy applies to it, `booking_center()` is null
and its history has no center. Such offerings exist only in the synthetic
catalog; nothing in the dashboards creates them, and a teacher booking flow is
out of scope (owner, Phase 7: no teacher booking management). Before online
classes take bookings, the owner decides who confirms them (the teacher, or a
center the teacher names) and the server functions gain that rule.

The student app reads the same policy (the year containing today) and the
class's own `requires_registration`.

## 7D. Live updates in the student app

Migration `…000023_student_live_updates.sql`; app code `lib/data/live/`.

**Server.** `student_events` is a signal feed: each row has only the student,
a kind (`registration_changed`, `booking_changed`, `lecture_changed`,
`period_changed`), the id of the student's own record or booked period, and a
time. No names, reasons, staff or center identity, nor any other student's
data. Triggers write it in the same transaction as the change: every lifecycle
event of the student's registration or booking (7B), a lecture moved or
canceled in a period where the student has a live booking, and a change of
such a period's seats, dates or booking switch. RLS: a student reads only their
own rows; nobody writes. The table is in the `supabase_realtime` publication,
and Realtime applies the subscriber's RLS. `prune_student_events()` (service
role only) deletes signals older than 14 days for a scheduled job; a student's
signals are deleted with the account.

**App.** `LiveSync` (one per session) subscribes for the signed-in student
only and makes every open screen read again through its repository
(`dataRevisionProvider`); it never displays a payload.

| Situation | Behaviour |
|---|---|
| Signal | Screens read again; signals arriving together are read once (400 ms). |
| Connection lost (offline, timeout, error) | Read every 60 s until it is back; read once when it reconnects. |
| App in the background (paused, hidden) | Subscription closed; on return it subscribes again and reads once. A system dialog (inactive) changes nothing. |
| Sign-out or another account | The subscription is closed before anything else is heard; nothing is kept on the device. |
| Duplicate notifications | None: in-app notifications are built from the records, so reading again never repeats one. |
| Local simulation, tests, local REST API | No live connection (`studentChangeFeedProvider` is null); screens read when opened, on pull to refresh and after the student's own changes. |

Capacity: a period's seats are re-read when a signal says a booked period
changed. For classes the student has not booked, seats are read when the
class page opens and on pull to refresh (no broadcast of every seat change to
every student). The server re-checks seats at request time in any case.

In-app only: no push notification, no external service (the owner's
restriction). Push notifications for reminders and decisions are a production
dependency (FCM/APNs keys, privacy text), listed in the release checklist.
The auth session stays in the encrypted secure storage; live updates add no
storage on the device.

**Verified on hosted (real sessions).** The student subscribed and received
both signals of a demo booking request and its cancellation, each with only
`id, student_id, kind, ref_id, at`; a second student subscribing with the
first student's filter received nothing.

## 7E. Security review

Findings 33 to 44 in `docs/decisions/accounts-security-review.md`; migration
`…000024_suspension_and_hardening.sql`. The connector declined to apply it;
the owner reviewed and applied it on the development project on 29 Nov 2026
and Claude verified it (section "Verification after migration 24" below).

**Suspension, one definition.** A suspended account (an active row in
`account_suspensions`) can do nothing with Thanawia data until it is
reactivated; its data is kept and comes back on reactivation.

| Layer | Behaviour once migration 24 is applied |
|---|---|
| Sign-in, refresh | Refused (Auth ban, refresh tokens revoked; migrations 17 and 19) |
| Roles (center, teacher, administrator) | Ignored by every check at once (migrations 16, 17) |
| Own rows through the API or Realtime with an unexpired token | Not returned (own-row policies require `is_active_account()`) |
| Own changes (requests, edits, cancellations, corrections, profile) | Refused by the database (23514) |
| Others acting on its records (center, administrator, system) | Still possible |
| Deleting the account | Still possible (privacy) |

## 7F. Performance and reliability

Bounded synthetic workload on the **local** PostgreSQL only
(`supabase/local-postgres/perf_workload.py`; its own database; 60 centers,
180 branches, 400 teachers, 2 400 classes, 4 800 periods with 19 200
lectures, 20 000 students, 15 000 registrations, 30 000 bookings with 45 000
history rows and 45 000 signals). No load was sent to the hosted project.
Each figure is the median of 5 runs, as the role that asks (anon, student,
center owner, teacher, administrator at aal2).

| What the apps ask for | Before (ms) | After migration 25 (ms) |
|---|---:|---:|
| Discovery: whole class catalog (2 400 classes with grades and times, anon) | 103 | 106 |
| Class catalog for the forms | 1.1 | 1.2 |
| Class page: seats of every period | 1.3 | 1.5 |
| Student: my bookings | **8 565** | **3.2** |
| Student: my registrations | **1 014** | **1.6** |
| Student: lecture changes of booked periods | 14 | 1.3 |
| Student: history of one booking | 30 | 1.4 |
| Student: request a booking | 4.2 | 0.9 |
| Center: bookings of the center (console read) | **302** | **26** |
| Center: every booking it may see | 8 696 | 4.3 |
| Center: registrations | 36 | 0.7 |
| Center: confirm a booking | 66 | 5.2 |
| Center: report, 30 days | 28 | 7.8 |
| Teacher: roster | 5.5 | 1.4 |
| Teacher: overview | 319 | 109 |
| Teacher: schedule, 4 weeks | 5.6 | 3.6 |
| Admin: overview | 2 693 | 2 321 |
| Admin: students, first page | **41 731** | **806** |
| Admin: students, search | 222 | 225 |
| Admin: bookings, first page | 1 222 | 1 046 |
| Admin: report, 30 days | 1 358 | 1 566 |

**Cause and fix (migration 25).** PostgreSQL combines permissive policies with
OR, so the center members' policy ran for every row, even when a student read
their own two bookings: a function call per row, and on bookings a subquery
through three tables under their own RLS. The policies now test membership in
sets computed once per query by caller-only helpers (`my_center_ids`,
`my_center_branch_ids`, `my_center_period_ids`, `my_teacher_ids`) that apply
exactly the rules of `is_center_member` and `is_teacher_account`. The
administrators' student list counted registrations per student without an
index on `registrations.student_id`; the index was added. Every SQL suite, the
concurrency tests and the 38 REST contract and isolation tests pass with it;
applied to hosted (schema identical to migrations 1 to 23 and 25 at the time; after the owner applied 24, identical to 1 to 25 in file order).

**Left as measured (no speculative change).** The administrator overview
(2.3 s), bookings list (1.0 s) and report (1.6 s) at 30 000 bookings are
dominated by seat availability computed once per period (4 800 calls) and
whole-table aggregates. They are administrator pages opened occasionally; a
set-based availability function is the change to make when real volumes
approach this workload.

**Concurrency.** `concurrency_test.py` after migrations 22 to 25: 12 students
racing for 3 seats, 3 booked and 9 told there were no seats; the same request
sent 8 times at once, 1 booking; a registration submitted 6 times at once,
1 active.

**Discovery on the phone** (`test/performance/discovery_engine_benchmark_test.dart`,
run with `--tags benchmark`; debug test VM, so a release build is faster):
mapping 2 400 classes to the catalog 15.5 ms; teacher search without filters
7.3 ms, recommended for the student 5.7 ms, text search 13.8 ms, subject +
grade + area 5.0 ms; center search 3.3 ms; teacher and center pages under
1 ms.

**Start-up** (profile build, Android emulator Pixel 7a, API 37, software GPU,
measured with `am start -W` and `flutter run --profile --trace-startup`):
cold start 2.8 to 4.5 s once the emulator had settled (7 to 14 s while it was
still booting); warm (hot) start 0.29 to 0.47 s. Trace: framework ready at
1.52 s, first frame built at 1.69 s, first frame on screen at 3.55 s; the
app's own work after the framework is ready is 171 ms. The rest is engine
start and the emulator's first-frame rasterization; a real phone is needed for
representative figures (release checklist).

**Not measured here.** Session restore and offline recovery times on a real
phone, Realtime latency under load, and the dashboards' browser rendering at
this scale (their tests cover layout at 390, 820 and 1 400 px). Accessibility,
keyboard and text-scale checks are the existing automated suites (student
screens at 320 dp and 200 % text, keyboard traversal; dashboards at three
widths), which pass.

## Verification after migration 24 (29 Nov 2026)

The owner applied migration 24 by hand on the development project, after
migration 25 was already there.

* **Order.** Migrations 24 and 25 change disjoint policies (24: the eight
  own-row policies; 25: the nine center and teacher member policies). The
  hosted schema was compared kind by kind with a local database built from
  migrations 1 to 25 **in file order**: identical (315 columns, 208
  constraints, 158 functions, 117 function grants, 79 indexes, 40 policies, 36
  triggers, 51 table grants, RLS on 36 tables). Version 24 was then recorded
  in the migration history without executing it again.
* **Migration 25 intact.** On hosted, a student's own bookings are filtered by
  a hashed set computed once (members) and a one-time active-account check;
  the local workload rebuilt from migrations 1 to 25 gives the same orders of
  magnitude as 7F (a student's bookings 4.9 ms, the center console 32 ms).
* **Migration 26** fixes the one new performance advisor finding (the
  lecture-change policy, same access rules), applied and identical to 1 to 26.

## Maintenance jobs (migration 27)

| Job | What it does | Batch | Recommended schedule |
|---|---|---|---|
| `expire_holds` | Closes pending requests whose hold has ended (status, history, student signal). Seats and decisions already ignore them at read time. | 500 oldest first, skipping rows a decision has locked | every 5 minutes |
| `prune_signals` | Deletes live-update signals older than 14 days (nothing else). | 5 000 | daily, 01:30 UTC |

`run_maintenance(job)` (service role only) runs one batch, never two runs of a
job at once (the second records "skipped"), records every run in
`maintenance_runs`, and on failure rolls back its own changes and records the
error; the next run starts from the current state, so recovery needs no
action and a backlog after an outage is worked off by the following runs.
`admin_maintenance_status()` shows each job's last run, outcome, error, last
success, whether it is overdue (no success for three intervals) and the
backlog. Tested locally: `maintenance_jobs_test.sql` (expiry with history and
signals, idempotency, failure rollback and recovery, pruning, privileges,
status) and the two-connection cases in `concurrency_test.py` (an overlapping
run is skipped; a run does not wait for, nor change, a booking a center has
locked, and the next run closes it).

**Active on the development project only** (owner's approval, 30 Nov 2026):
migration 27 applied and identical to migrations 1 to 27; pg_cron enabled;
`thanawia-expire-holds` every 5 minutes and `thanawia-prune-signals` daily at
01:30 UTC. One change before applying: the cleanup no longer deletes the jobs'
own run records after 90 days, so the jobs change nothing beyond expired holds
and signals older than 14 days. Verification: checklist O. Operating
procedure (pause, resume, monitor, failures): `docs/operations/maintenance-jobs.md`.

