# Milestone 1 closure: Home → Explore → Teacher profile → Center profile

| | |
|---|---|
| Phase | 4 (PRD §10) |
| Branch | `phase-4-milestone-1` (from `7d4d899`); not merged, not pushed |
| Step | 4.6, closure, 19 Nov 2026 |
| Status | **Verified; awaiting the owner's final Milestone 1 approval** |

Everything runs on the labelled demo data. No backend, accounts, `url_launcher`, or other new package was added.

## 1. Completed deliverables

| Step | Deliverable | Commits |
|---|---|---|
| 4.1 | Shared screen foundation (display layer, cards, selectors, sheets) | `79fbd54`, `44eccb0` |
| 4.2 | Home (S04), with the Arabic/Biology and one-teacher revisions | `534d8f1`, `08bed88` |
| 4.3 | Explore (S05, S06): teachers and centers, search, filters, sort, paging | `db989e9` |
| 4.4 | Teacher profile (S07), with the review corrections | `45de03e`, `e045b94` |
| 4.5 | Center profile (S08), and amendment G0-15 | `883bda4`, `316aa32` |
| 4.6 | Milestone journey tests and this closure | this commit |

Journeys covered (PRD §6): **A** discover a teacher (open the app, Home, Explore, filter, teacher, location, that location's schedule and price) and **B** explore a center (Home or Explore, center, branch, that branch's teachers and schedule, a teacher). The Contact, Directions and Save steps of both journeys are Phase 5 and Phase 8 work (§5).

## 2. Test evidence

| Check | Result |
|---|---|
| `dart format --set-exit-if-changed lib test` | 0 files changed |
| `flutter analyze` | No issues found |
| `flutter test` (whole suite) | **1087 passed**, 0 failed (1064 before Step 4.6, plus 23 new) |
| Owner documents (SHA-256 prefixes in PRD §16) and `docs/design/references` (21 images) | Unchanged |

### 2.1 Widget journey tests (automated)

`test/journeys/milestone1_journeys_test.dart`: 23 tests. These are **widget tests**: the whole app in the Flutter test binding, on the demo data, driven by taps and links. They are **not device-level end-to-end tests**: no emulator, platform channels, system back gesture or real rendering are involved.

At each of 393 dp / 100%, 360 dp / 130% and 320 dp / 200% text (18 tests):
- **A1** Home, Physics, Omar, his Shoubra schedule and price.
- **A2** Home, Math, filter to Ain Shams, Ahmed, Ain Shams schedule and price. Then Shoubra and Online each replace the schedule, price, address and actions together. Back returns to Explore with the filter kept.
- **B1** Home, Explore (Centers), Horizon, Shoubra's three teachers, Ain Shams shows only Ahmed and no Shoubra data, Ahmed opens on Ain Shams, back returns to the center on Ain Shams.
- **B2** A teacher's location card opens the center on the same branch, and back returns.
- The student's area decides the branch a center opens on.
- **FR-1 and C-5:** Omar at the Ain Shams branch (a real branch where he does not teach), an unknown location, and an unknown center branch each show the generic notice and a chooser, and no schedule, price, address, verified date, teacher list or action bar of any branch. Only an explicit choice shows a branch.

Once, at 393 dp (5 tests):
- A teacher link and a center link into the app open the named branch; back goes Home.
- Unknown teacher and center show "not listed" and "Back to Explore".
- Back from a profile restores Explore as it was, and Home still works.
- Every profile reached (five links) is labelled Demo, and every action button is disabled.

Behavior details are also covered by the unit and widget tests of each screen (S04 to S08).

### 2.2 Manual emulator smoke checks (separate from the tests)

Android emulator (1080 × 2400), debug build, demo data, 19 Nov 2026. Display size and text scale were set with `wm density` (440 / 480 / 540) and `font_scale` (1.0 / 1.3 / 2.0), and reset afterwards. Screenshots were given to the owner with the Step 4.6 report (not stored in the repository).

| Size | Journey A (Home, Math, filter Ain Shams, Ahmed, schedule and price, other locations, center link, back) | Journey B (Home, See all centers, Horizon, branches, Ahmed, back) |
|---|---|---|
| 393 dp / normal | ✅ Saturday 2:00–4:00 PM and EGP 250 on Ain Shams; Tuesday and EGP 250 on Shoubra; Saturday 8:00–9:30 PM and EGP 900 / month Online; center link opens Ain Shams; back keeps the filter | ✅ Shoubra: Omar and Mariam, See all (3); Ain Shams: only Ahmed, Saturday slot; teacher opens on Ain Shams; back keeps Ain Shams |
| 360 dp / 130% | ✅ Ain Shams schedule, price and verified date; actions disabled | ✅ Ain Shams shows only Ahmed; teacher opens on Ain Shams; back keeps Ain Shams |
| 320 dp / 200% | ✅ Stacked layout, price on two lines, action bar at the end of the content (T-3), disabled | ✅ Branch sheet, Ain Shams only Ahmed, bar at the end of the content, teacher opens on Ain Shams |

Not reproducible from the emulator UI (covered by the widget tests only): an unavailable branch or location, because the demo data has no way to create one from the screens.

## 3. Release guard (DS-9)

- Unit tests: `ensureDemoDataAllowed(releaseBuild: true)` and `DemoProfileRepository(releaseBuild: true)` refuse (`test/data/demo/demo_data_set_test.dart`, `test/data/profile_repository_test.dart`); both pass.
- Real build: `flutter build apk --release` installed on the emulator **does not start**; logcat shows `Bad state: No production data source yet (Phase 7). Release builds never use demo data (DS-9).` from `bootstrap.dart`. The debug build was reinstalled afterwards.
- Demo actions: Contact and Directions are disabled on every profile reached by the journeys, in the widget tests and on the emulator at all three sizes. No button is ever enabled while its action does not exist.
- `pubspec.yaml` has no `url_launcher`; release policy is unchanged.

## 4. Documentation changes in Step 4.6

- This document, and the status line in `CLAUDE.md`.
- No `lib/` change was needed: no defect was found by the journey tests or the smoke checks.

## 5. Known limitations and deferred work

Known limitations of Milestone 1:
- Widget-level journeys only. There is no `integration_test` and no real-device or iOS run (the `integration_test` package and the cloud macOS check, decision D7, need the owner's approval).
- Android system back and gesture navigation were exercised by hand on the emulator only for the on-screen back button and the system back key; they have no automated test.
- Contact center, Contact teacher and Directions are always disabled (no `url_launcher`).
- No saved data: offline always says nothing is saved; the bookmark is hidden.
- Photos are neutral placeholders (decision D6); Arabic and Biology have no demo teachers.
- The demo data holds one center, three teachers and three areas; branch and location links that cannot be shown are tested but cannot be reached from the screens.

Deferred to later phases (per the approved plan):
- **Phase 5:** Contact and Directions (`url_launcher`, after verification and approval), Branch details, onboarding (grade and area), the Home area pill.
- **Phase 6:** Books and the Home Books section.
- **Phase 7:** Supabase backend and repositories; real release builds.
- **Phase 8:** accounts, favorites, Saved and the bookmark.
- Phase 11 and 12: crash monitoring, device matrix, store identity (D2), iOS.
- Merging `phase-4-milestone-1` into `v1-rebuild` and publishing to GitHub: owner decision.
