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
