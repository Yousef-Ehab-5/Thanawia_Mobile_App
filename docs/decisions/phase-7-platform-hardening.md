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
