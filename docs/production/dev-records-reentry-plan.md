# Records on the development project: review and re-entry plan

Counted read-only on 2 Dec 2026 (no personal details read, nothing copied, relabelled or deleted):

| What | Fictional (`is_demo`) | Not flagged fictional |
|---|---|---|
| Centers | 7 | 1 |
| Branches | 17 | 1 |
| Teachers | 11 | 1 |
| Classes (offerings) | 27 | 1 |
| Registrations | 5 | 0 |
| Bookings | 26 | 0 |
| Accounts | 31 on test domains | 4 on ordinary addresses (yours) |
| Role grants | 23 active | 6 inactive |

## Rules

* The production project starts **empty** (reference data only). Development data is **never copied**: no dump, restore or script moves rows between projects. Accounts cannot move either (passwords, sessions and two-step secrets stay in the development project).
* Fictional and test records stay on development as test fixtures. They are not relabelled as real.
* The few "not flagged" records are your onboarding tests. Whether they describe a real center or teacher is only for you to say.

## Plan (you decide record by record)

1. In the **development** Admin Dashboard open Centers, Branches, Teachers and Classes and filter out the demo ones; note each remaining record (the list is one item each).
2. For each: *real and wanted in production*, or *a test* (stays on development).
3. For the wanted ones: re-enter them on production through the dashboards after onboarding is done properly for that business (`onboarding-guide.md`): the real business supplies the details and you confirm them. A CSV prepared with `docs/data-collection/templates/` and checked with `dart run tool/catalog_csv/validate.dart` can be used for a bulk import later; it is a separate reviewed step with your approval.
4. Your own accounts: create new ones on production (`authentication-guide.md`). The development administrator accounts were revoked on 30 Nov 2026; do not recreate them.
5. Keep the eight disposable test accounts and the draft `rh-*` fixture on development until you finish manual acceptance (standing instruction); decide their removal afterwards.
