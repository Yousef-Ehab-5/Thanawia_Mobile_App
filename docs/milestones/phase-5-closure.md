# Phase 5 closure: Discovery completion

| | |
|---|---|
| Phase | 5 (PRD §13; `docs/decisions/phase-5-plan.md`) |
| Branch | `phase-5-discovery-completion`; local only, not merged, not pushed |
| Step | 5.6, verification and Gate 2 evidence, 20 Nov 2026 |
| Status | **Verified on the emulator and by automated tests. The three defects reported at Step 5.6 (§6) were corrected on 21 Nov 2026 (§11). Awaiting the owner's final Gate 2 and Phase 5 approval. Phase 5 is NOT marked approved.** Physical Android and iOS checks are **PENDING**, deferred to Phase 11 and not waived (§8). |

Everything runs on the labelled demo data, except the student's own study details, which are stored on the device.

## 1. Completed features

| Step | Deliverable | Commits |
|---|---|---|
| 5.0 | Gate 1 documents (S03, F8, Contact/Directions addendum, plan) | `a712ae1` |
| 5.1 | Contact: verified-channel sheet, Call and WhatsApp (no prefilled message), `ExternalLauncher`, isolated launcher harness | `e9ff02b`, `71526f9`, `a8f2e6b` |
| 5.2 | Directions: route request to the verified branch address | `ece5354` |
| 5.3 | `shared_preferences` 2.5.6; bundled study catalog; one versioned record; three-situation recovery | `49c0f0b`, `546e3cf` |
| 5.4 | Onboarding (S03) and Study preferences (S03b); first-run gate; Profile row; no prefilled student | `45630b7` |
| 5.5 | Center profile: Available classes and optional verified opening information (F8, merged into S08 §16) | `12a7e33` |
| 5.6 | Journey tests, emulator verification, Gate 2 screenshots, this closure | this step's commit |

## 2. Automated verification (20 Nov 2026)

| Check | Result |
|---|---|
| `dart format --output=none --set-exit-if-changed .` | 192 files, 0 changed |
| `flutter analyze` | No issues found |
| `flutter test` (whole suite) | **1516 passed, 0 failed** (1483 before this step, plus 33 new journey tests) |
| `flutter build apk --debug` | Built |
| `flutter build apk --release` | Built (40.3 MB) |
| Release guard | The release APK installed on the emulator **does not start**; logcat: `Bad state: No production data source yet (Phase 7). Release builds never use demo data (DS-9).` |
| Owner documents and reference images | Unchanged (no diff under `docs/documents/`) |

### 2.1 Widget journey tests (automated)

`test/journeys/phase5_journeys_test.dart`: 33 tests (21 + 11 + 1 offline-catalog test). **These are widget tests, not device-level integration tests.** The whole app runs in one widget tree with the **real first-run gate**, the real device repository on a **fake storage** (standing in for `SharedPreferences`) and the demo listings. They involve no emulator, no platform channels, no real `SharedPreferences`, no Android back button or system gestures and no screen reader. "Restart" means a second app on the same fake storage. There is **no `integration_test`** in the project (adding it needs a dependency decision, planned for Phase 11).

At each of 393 dp / 100%, 360 dp / 130% and 320 dp / 200% text (7 journeys × 3 sizes = 21 tests):

| Journey | What it checks |
|---|---|
| **A** | Fresh install → onboarding (nothing selected, no back button) → Home → Explore → teacher → the selected location, schedule and price |
| **B** | Home → Centers → Horizon → switch branch → Available classes (count, content, prices replaced together) → class card → teacher on the same branch → back on the same branch |
| **C** | Profile → Study preferences → change grade, system, track and area → save → Profile row, Home and Explore update → **restart** → preferences restored, no onboarding, no extra write |
| **D** | Secondary 1 → "Not decided yet" → save → edit to Secondary 2 → the status is gone with a hint, **no system or track chosen for the student**, saving is refused until a valid system and then a valid track are chosen |
| Draft cancellation | Back discards the draft; reopening shows the saved values; nothing written |
| Failed save | Snackbar, draft kept, stored record unchanged, retry succeeds |
| Deep link | A center link with a branch survives onboarding and opens on that branch |

Once, at 393 dp (11 tests), **E: saved details that cannot be trusted**: a combination that is not allowed, a track that does not exist, a missing required field, text that is not JSON, an empty value, JSON that is not an object, wrong field types, an unsupported version, a missing version, a storage read failure, and a damaged record replaced only by a complete save. Each shows onboarding with the right notice (situation 2 or 3), keeps only individually valid selections, **writes nothing while reading**, leaves the stored value byte-for-byte unchanged, and never selects a track.

## 3. Emulator verification (manual, separate from the tests)

Android emulator, Pixel 8 class (1080 × 2400), Android 15, **debug build**, demo data. Display size and text scale were set with `wm density` (440 / 480 / 540) and `font_scale` (1.0 / 1.3 / 2.0), and reset afterwards. The release build was also installed once (guard check).

| Check | 393 dp / 100% | 360 dp / 130% | 320 dp / 200% |
|---|---|---|---|
| First run opens onboarding, nothing selected | ✅ | ✅ | ✅ (airplane mode **on**) |
| Validation errors, in screen order | ✅ | n/a | ✅ |
| Grade → system → track; track options follow the pair | ✅ | ✅ | ✅ |
| Long track names ("Medicine and Life Sciences", "Engineering and Computer Science") | ✅ wrap | ✅ wrap | ✅ wrap in the chip, never truncated |
| Secondary 1 and "Not decided yet" | ✅ | n/a | n/a |
| Continue saves, Home opens | ✅ | ✅ | ✅ (offline) |
| **Restart** (force-stop and relaunch, real `SharedPreferences`) | ✅ preferences restored | n/a | ✅ |
| Study preferences: pre-filled, hint after a grade change, Save | ✅ | ✅ | ✅ |
| Profile row summary | ✅ | n/a | ✅ |
| Center profile: three class cards, "See all (4)", expanded | ✅ | ✅ | ✅ |
| Branch switch replaces classes, teachers, schedule, prices | ✅ | ✅ | ✅ |
| Class card → teacher on the same branch → back | ✅ | ✅ | n/a |
| Action bar at the end of the content (T-3) | n/a | ✅ | ✅ |
| Contact and Directions disabled with the demo note | ✅ | ✅ | ✅ |

Scroll behavior, the floating navigation and the sticky bar were checked at each size; nothing overlapped except the snackbar (D-1). The floating navigation covers the bottom of a scrolling list until it is scrolled (expected).

**Accessibility, as far as an emulator without a screen reader allows:** the Android accessibility tree (`uiautomator`) was read at every step. Reading order is Grade, Education system, caption, Area, privacy line, Continue on onboarding; on the Center profile it is Teachers, Available classes, Weekly schedule, verified line, then the Contact and Directions bar. Each class card is one item with a full sentence ("Mariam Adel, English, Secondary 3, Revision group, Wednesday 6:00 to 8:00 PM, 250 Egyptian pounds per session, Schedule and price last verified 8 Nov 2026. Demo listing."). The disabled Contact and Directions buttons are announced as dimmed with the reason. **TalkBack was not run**, so announcements, focus movement and swipe order by a real screen reader are **not verified on the emulator** (they are covered by widget tests).

## 4. Gate 2 screenshots

Saved **outside the repository** in `D:\Thanawia_review\phase5\` (40 files, not staged, not committed). `INDEX.md` there maps each file to the requested items:

| # | Requested | Files |
|---|---|---|
| 1 | Onboarding, normal size | `01_onboarding_393dp_100pct.png` |
| 2 | Grade, system and track selections | `02a_…`, `02b_…`, `02c_…` |
| 3 | Secondary 1, "Not decided yet" | `03_secondary1_not_decided_yet_393dp_100pct.png` |
| 4 | Validation errors | `04_validation_errors_393dp_100pct.png`, `04b_…320dp_200pct.png` |
| 5 | Onboarding at 320 dp / 200% | `05a_…`, `05b_…`, `05c_long_track_names_…` |
| 6 | Study preferences, normal and large text | `06a_…393dp`, `06b_…`, `06c_…360dp_130pct`, `06d_…`, `06e_…320dp_200pct`, `06f_…` |
| 7 | Center profile with Available classes | `07a_…`, `07b_…`, `07c_…360dp` |
| 8 | After switching branches | `08a_branch_sheet…`, `08b_…`, `08c_…`, `08d_…360dp`, `10e_…`, `10f_…320dp` |
| 9 | Available classes expanded | `09a_…`, `09b_…`, `09c_…360dp`, `10c_…320dp` |
| 10 | Center profile at 320 dp / 200% | `10a_…`, `10b_…`, `10c_…`, `10d_…` |
| 11 | Contact and Directions disabled | `11_…393dp`, `11b_…360dp`, `10d_…320dp` |
| extra | Profile row; saved snackbar; offline onboarding; **defect D-1** | `12_…`, `12b_…`, `13_…`, `14_…`, `15_defect_snackbar_covers_save_button_393dp.png` |

## 5. Release and security checks

| Check | Result |
|---|---|
| Release builds reject demo data | ✅ (§2). `ensureDemoDataAllowed`, `DemoListingsRepository` and `DemoProfileRepository` also refuse in unit tests; the guard is unchanged |
| No synthetic contact information can reach production | ✅ No phone number, `wa.me` link or `tel:` value exists in `lib/`; a scan of every file in the release APK finds no phone-like number, the harness number `12025550100` or the harness marker; demo channels do not exist (`requireContactChannels` rejects them for demo records) |
| Launcher harness isolated | ✅ `test/policy/launcher_harness_isolation_test.dart` and `test/tool/…` (88 policy, tool and demo tests) pass; `check_apk.py` shows the marker, the fictional number and call/SMS permission strings **NOWHERE/NONE** in the release APK. The harness control build was **not re-run** in this step (it was accepted in Step 5.1) |
| No unintended Android permissions | ✅ Release manifest declares **no** permission except the app's own `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` (added by AndroidX). The debug manifest adds `INTERNET` (tooling only). **Note for Phase 7:** the release build has **no `INTERNET` permission**; it must be added deliberately with the Supabase backend, and recorded |
| No secrets committed | ✅ No tracked file matches `.env`, `key.properties`, keystore or service-account patterns; no tracked text contains a service-role key, a private key or a token pattern; `.gitignore` lists `.env*`, `/env/*.json` (except `example.json`), `key.properties`, `*.jks`, `*.keystore` |
| Bundled catalog works offline | ✅ Test with every listings request failing (Step 5.4), and by hand: onboarding completed on the emulator in **airplane mode** |
| Valid preferences survive restart | ✅ Widget journey C (fake storage) and **by hand on the emulator with the real `SharedPreferences`**, three times in this phase |

## 6. Confirmed defects (reported at Step 5.6, before any production change)

**No production code was changed in Step 5.6.** The owner authorized the three corrections on 21 Nov 2026; their results are in §11 (D-1, D-2 and D-3 are now fixed, with evidence). The table below is the report as it stood at `f0bd898`.

| ID | Severity | Defect | Evidence | Proposed fix (needs approval) |
|---|---|---|---|---|
| **D-1** | **Medium** (usability; blocks the retry for about 4 seconds) | The **snackbar covers the primary button of the sticky action bar.** Failed save on onboarding or Study preferences: the message "We couldn't save your choices. Try again." sits exactly over **Continue / Save changes**, so the student cannot retry until it goes. The "Study preferences updated" snackbar also stays over **Save changes** if Study preferences is reopened within its 4 seconds. The same applies to Contact and Directions failure messages over their bars. This is the known pending observation (snackbar overlapping the action bar) now **confirmed and measured** | Widget measurement: the snackbar rectangle overlaps the bar and the button at 393 dp and at 320 dp / 200% (e.g. snackbar 837–900, button 840–888 at 393 dp). Emulator screenshot `15_defect_snackbar_covers_save_button_393dp.png`. A journey test failed to tap Save until the snackbar ended | Make snackbars floating with a bottom margin above the action bar, in one shared helper used by all four screens; or hide the current snackbar when a page changes. Needs a small design-system decision |
| **D-2** | Low (visual; usability) | **A selected chip changes the layout.** The check mark widens the chip, so choosing a chip can move it, and the others, to another row, and everything below jumps (about 128 px at 393 dp when Secondary 3 is chosen; the system chips shift too). No overflow or truncation, and the layout is stable once chosen. It makes a thumb target move under the finger | Screenshots `02a_…`, `03_…`, `06a_…`, `06c_…` | Reserve the check mark's space on every chip, or show selection without widening (fill and weight only). A design-system change to `AppChoiceChip`, so it needs approval (G0 amendment) |
| **D-3** | Cosmetic | **Study preferences repeats the onboarding caption** "You can change this later in Study preferences." under Education system. On the screen named "Study preferences" it is redundant. S03 §6 lists the caption for the field and the form is shared, so the build follows the spec literally | `06a_…`, `06c_…` | Show the caption on onboarding only (spec clarification of S03 §6/S03b) |

### 6.1 UI review notes (not defects)

- **Teachers, Available classes and Weekly schedule.** Each section is clear on its own (who / what, for which grade, when and how much / what is on which day) and each has its own heading and screen-reader stop. They are **repetitive by design (F8-6)**: the first Teachers rows repeat the name, subject and price of the first class cards, and every slot appears in both Available classes and Weekly schedule. At 320 dp / 200% with the lists expanded the page is long. It works and nothing overlaps, but if the repetition proves heavy in use, the owner could consider showing Teachers without prices, or collapsing Weekly schedule by default. **Not changed.**
- Study preferences shows the "Demo content" caption in demo builds, as Home does (the spec is silent for S03b).
- After a failed Continue, inline errors stay until each field is fixed; "Choose your academic track." shows as soon as the track section appears. Consistent with S03 §6.3.

## 7. Known limitations

- Widget-level journeys only: no `integration_test`, no TalkBack run, no system gestures in automation (§2.1, §3).
- No offline cache: screens that need listings still show the offline state; the study catalog is bundled and works offline.
- Photos are neutral placeholders (D6); Arabic is out of V1.
- `kotlin.incremental=false` remains (approved Step 5.1, cross-drive failure).
- The study track mapping rests on tier-graded sources; no decree was read directly (S03 §3.3 to §3.4).
- System and track change no result: no filtering, matching or recommendation uses them (D8).

## 8. Pending items

| Item | Status |
|---|---|
| **Physical Android phone: Contact (Call, WhatsApp) and Directions hand-off** | **PENDING.** No physical device was available; nothing was run on one. The real hand-off to the dialer, WhatsApp and maps was **not tested on a device**. Only the emulator and the isolated harness (Step 5.1) were used. Not waived |
| WhatsApp hand-off on a real phone with WhatsApp installed | **PENDING** (same device) |
| Final maps destination behavior (Google Maps app versus browser fallback) | **PENDING** on a physical device |
| Physical-device pass of onboarding, Study preferences and the Center profile (touch, system gestures, TalkBack) | **PENDING** |
| **iOS** (any build, WhatsApp launch mode, maps link, `SharedPreferences`) | **NOT VERIFIED; pending decision D7** (cloud macOS service) |
| Snackbar overlap (D-1), chip layout shift (D-2), duplicate caption (D-3) | Reported; **awaiting owner decision** |

## 9. Deferred work

- **Phase 6:** Books and the Home Books section.
- **Phase 7:** Supabase backend, repositories and release data; the `INTERNET` permission; remove the demo-only paths from release.
- **Phase 8:** accounts, favorites, Saved and the bookmark.
- **Phase 11 and 12:** `integration_test`, crash monitoring, the device matrix, store identity (D2), iOS builds.
- Merging `phase-5-discovery-completion` and publishing to GitHub: owner decision (D9).

## 10. Proposed closure decision (as proposed at Step 5.6)

Approve Gate 2 and close Phase 5 **with these conditions**: (1) D-1 is fixed in a short follow-up before Phase 6 (a decision is needed on its design), D-2 and D-3 at the owner's choice; (2) the physical-device and iOS items stay **PENDING** and appear in the Phase 11 checklist, not waived; (3) the branch stays local until the owner decides on merging and D9. Alternatively, hold the closure until D-1 and a physical-device pass are done.

## 11. Corrections after Gate 2 review (21 Nov 2026)

The owner accepted the Step 5.6 verification and authorized fixing D-1, D-2 and D-3 in one cycle. **Branch `phase-5-discovery-completion`, local commits only.** No package, no native or Android configuration change, no change to the PRD, the owner documents or the reference images.

### 11.1 What changed

| ID | Before | After | How |
|---|---|---|---|
| **D-1** snackbar over the action bar | A failure message sat exactly over **Continue / Save changes** (and over Contact / Directions), so the student could not retry for about 4 s. "Study preferences updated" stayed over **Save changes** if the screen was reopened quickly. Evidence: `D:\Thanawia_review\phase5\15_defect_snackbar_covers_save_button_393dp.png` | The message floats **above the bar's real position** (fixed, or at the end of the content). Retry works at once. A new message replaces the old one, a message about the bar goes with its screen, and opening a screen with a bar clears a stale message. Still an ordinary snackbar for screen readers. Evidence: `final\F11`, `F12` (emulator, reopen scenario) and `final\R_test_render_failed_save_snackbar_above_Continue_*` (test renders) | `ActionBarAnchor` (owned by the screen's `State`) lets `showAppSnackBar` read the laid-out bar when a message is shown, so it follows text size, safe area, keyboard and the T-3 placement; no fixed margin. Used by onboarding, Study preferences, Teacher profile and Center profile |
| **D-2** chip layout shift | Choosing a chip added the check icon, widened the chip, re-wrapped rows and moved everything below (about 128 px at 393 dp). Evidence: `02a_…`, `03_…` | A chip has the **same width selected and unselected**; nothing moves. The check mark stays visible when selected. Evidence: `final\F01`–`F07` | `AppChoiceChip` keeps the check's room (18 + 4 dp) in both states: the check on the left when selected, the same room split on both sides of the label when not. Design system G0-18 |
| **D-3** repeated caption | Study preferences showed "You can change this later in Study preferences." | Only onboarding shows it. Evidence: `final\F10` (0 matches in the accessibility tree) | One condition in the shared form; S03 §5, §12 and a new §18 document the two contexts |

### 11.2 Verification (21 Nov 2026)

| Check | Result |
|---|---|
| `dart format --output=none --set-exit-if-changed .` | 195 files, 0 changed |
| `flutter analyze` | No issues found |
| `flutter test` (whole suite) | **1565 passed, 0 failed** (1516 before, plus 49 new) |
| `flutter build apk --debug` | Built |
| `flutter build apk --release` | Built (40.3 MB) |
| Release guard | The release APK installed on the emulator does not start; logcat: `Bad state: No production data source yet (Phase 7). Release builds never use demo data (DS-9).` Demo and release-guard tests pass |
| Launcher harness isolation | 88 policy, tool and demo tests pass; `check_apk.py` on the release APK: marker, fictional number and call/SMS permission strings **NOWHERE/NONE** |
| Permissions | Release manifest declares **no** permission except the app's own AndroidX `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` (no change; still no `INTERNET`, to be added deliberately in Phase 7). No phone-like string or harness marker in the release APK. No secret patterns in tracked files |
| Owner documents and reference images | Unchanged |

**New tests (49):**
- `test/design_system/action_bar_snackbar_test.dart` (15): the message above a fixed bar and above an end-of-content bar at 393/360/320 dp, scrolled in and out of view, with a bottom safe area, with the keyboard open, replacement, dismissal when the screen leaves, a message for the next screen kept, a stale message cleared, live-region semantics.
- `test/features/snackbar_clearance_test.dart` (18): failed save on onboarding (message above Continue, immediate retry succeeds), repeated failures (one message, always above the bar), failed save in Study preferences then back, **successful save then reopening Study preferences at once** (no stale message, Save changes free and working), and a Directions failure with an immediate retry on the Center and Teacher profiles; each at the three sizes. With the clearance switched off 24 of the 33 D-1 tests fail.
- `test/design_system/choice_chip_stability_test.dart` (14): equal width selected and unselected (short and long labels), choosing every chip of a group moves nothing at the three sizes, the study form's grade, system and track chips and sections stay put, the check mark only when selected, selection semantics, 48-dp tap size and keyboard selection. Eleven fail on the previous chip.
- `test/features/onboarding/study_form_screen_test.dart` (2 added): onboarding keeps the caption, Study preferences does not.

### 11.3 Emulator evidence (Pixel_8 AVD, 1080 × 2400, debug build, demo data)

Updated screenshots are in `D:\Thanawia_review\phase5\final\` (the earlier set and its index are untouched in `D:\Thanawia_review\phase5\`; `final\INDEX.md` lists the new files). Walked by hand at 393 dp / 100%, 360 dp / 130% and 320 dp / 200%: chips selected and unselected (grade, system, track, "Not decided yet"), validation errors, Study preferences without the caption, **save then reopen at once** (no snackbar over Save changes), Center profile with Available classes, branch switch, expanded classes, Contact and Directions disabled, long Baccalaureate track names.

**Not reproducible by hand:** a *failed save* or a *failed Directions hand-off* cannot be provoked on the emulator (storage does not fail, and every runtime listing is a demo with disabled actions). Those two states are shown by the widget-test renders `R_test_render_failed_save_snackbar_above_Continue_*` (real screens and Inter font; icons show as boxes there only because the test environment has no icon font) and proven by the geometry tests above.

### 11.4 Remaining known issues

- At 320 dp / 200% the reserved check room can make the longest label ("Egyptian Baccalaureate") wrap to two lines inside its chip where it fitted before. Nothing is truncated and the chip stays a 48-dp target. It is the cost of D-2's stable width.
- On a 393-dp phone the three grade chips now sit on two rows (Secondary 1 and 2, then Secondary 3) in every state, because three chips with the reserved room do not fit one row.
- A snackbar whose bar is very high on the screen (a tall end-of-content bar scrolled to the top) keeps its ordinary place at the bottom, where it cannot cover the bar.
- Teachers, Available classes and Weekly schedule are still repetitive by design (F8-6); not changed.
- Everything in §7 and §8 still applies. **Physical Android (Call, WhatsApp, maps hand-off, TalkBack) is deferred to Phase 11, not waived. iOS is not verified (decision D7).**

### 11.5 Proposed closure decision

D-1, D-2 and D-3 are fixed and verified. Approve Gate 2 and close Phase 5 with the conditions that (1) the physical-device and iOS items stay PENDING on the Phase 11 checklist, and (2) the branch stays local until the owner decides on merging and D9. The final decision is the owner's.
