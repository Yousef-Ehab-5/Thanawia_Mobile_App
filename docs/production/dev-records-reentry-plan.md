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

## Reviewed procedure (Phase 9, 3 Dec 2026)

The four non-fictional records and what is stored for each are listed, field by field, in the **private worksheet `private/reentry_worksheet.md`** (git-ignored: it contains real business details; it is a read-only snapshot of the development project, not a source to import from). It contains: one center with one branch, one teacher, one class with a Tuesday time slot, the center's registration policy, one active and one revoked test agreement, an affiliation, and two role grants on test accounts.

1. **Decide per record** in the worksheet: RE-ENTER (the real business confirms every value) or TEST ONLY. Agreements and role grants are **never copied**: an agreement exists only when a real signed document does; accounts are new invitations to the real people.
2. **Order on production**, all through the dashboards, nothing by SQL: center (Admin) -> owner invitation -> branch, profile, photos (Center Dashboard) -> teacher (Admin) -> teacher invitation -> assignment request and the teacher's acceptance -> class (Center Dashboard) -> verification (Admin) -> agreement (platform owner, only with the signed document in hand).
3. **Photos:** re-upload the originals from the business; do not export files from the development storage.
4. **Compare** each entered record with the worksheet **only to spot omissions**, never to copy a value the business has not confirmed (the stored values came from your testing: for example the address "shoubra street" and a 100 EGP price are test entries).
5. **Check as a student** (`onboarding-guide.md` §E) and record it in the checklist.
6. Nothing is deleted on development (standing instruction). Tell me when you want any test record retired.

## Plan (you decide record by record)

1. In the **development** Admin Dashboard open Centers, Branches, Teachers and Classes and filter out the demo ones; note each remaining record (the list is one item each).
2. For each: *real and wanted in production*, or *a test* (stays on development).
3. For the wanted ones: re-enter them on production through the dashboards after onboarding is done properly for that business (`onboarding-guide.md`): the real business supplies the details and you confirm them. A CSV prepared with `docs/data-collection/templates/` and checked with `dart run tool/catalog_csv/validate.dart` can be used for a bulk import later; it is a separate reviewed step with your approval.
4. Your own accounts: create new ones on production (`authentication-guide.md`). The development administrator accounts were revoked on 30 Nov 2026; do not recreate them.
5. Keep the eight disposable test accounts and the draft `rh-*` fixture on development until you finish manual acceptance (standing instruction); decide their removal afterwards.
