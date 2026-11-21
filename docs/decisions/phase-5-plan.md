# Phase 5 plan record: Discovery completion

| | |
|---|---|
| Status | **Revision 4 (19 Nov 2026). Gate 1 for Step 5.0 is APPROVED by the owner** (decision of 19 Nov 2026), after the S3-18 recovery clarification and the consistency checks. This approves the four Step 5.0 documents and **one local documentation-only commit containing exactly those four files**. **It does not approve Step 5.1 or any code, dependency or harness: each step needs its own authorization.** |
| Why this file exists | The phase-numbered plan (rev. 2) lived only in a local planning file outside the repository, and `Thanawia_Full_Development_Plan.pdf` has no phase numbers (it is a 12-week blueprint). Phase 5 is defined by **PRD §13** ("Discovery completion: filters, sort, branch details, contact, directions, onboarding") and by rev. 2 §6. This file records both, so the repository is self-contained. |
| Branch | `phase-5-discovery-completion`, local, created from `7c7c5bb` on 19 Nov 2026 (owner instruction). Not pushed. |
| The four Step 5.0 documents | `docs/design/screens/S03-onboarding.md` · `docs/design/screens/F8-center-profile-extension.md` · `docs/design/screens/S07-S08-contact-directions-addendum.md` · this file |

## 1. Scope (PRD F2, F8, F9, F10; FR-6, FR-7, FR-10)

Onboarding and persisted study preferences · Contact (call, WhatsApp) · Directions · **Branch information, delivered as an extension of the existing Center profile (there is no separate Branch Details page and no S09 screen).**
**Already delivered in Milestone 1:** filters, sort and search (Step 4.3) and the Home area picker (Step 4.2).
**Not in Phase 5:** Books (Phase 6), backend (7), accounts, favorites and the bookmark (8), an offline cache, `integration_test` (Phase 11), system- or track-based filtering of any kind.

## 2. Steps (the sequence is fixed)

| Step | Content | Specification | Needs |
|---|---|---|---|
| **5.0** | **Documentation and Gate 1 approval.** Approved 19 Nov 2026; one documentation-only commit. | The four documents above | Done once that commit exists |
| **5.1** | **Contact** for real listings: the always-open verified-channel sheet with the number under each action, WhatsApp with no prefilled message, the failure message, the `ExternalLauncher`, and the isolated test-only launcher harness (accepted only if the three safety checks in the addendum §7.1 pass). | Addendum §2, §3, §5, §7 | **A separate owner authorization**; `url_launcher` verified and approved first, in its own commit |
| **5.2** | **Directions:** a route request to the verified branch address (verification required), the fallback recorded; Directions eligibility tightened in the builders. | Addendum §3 | 5.1; native configuration verified |
| **5.3** | **Local preference storage:** the bundled catalog (systems, grades, tracks, the three pilot areas), the single versioned record with the **three-situation recovery rule** (S03 §9), the device-storage `ProfileRepository` for all builds, one area list for all screens. | S03 §3.2, §9, §13, §15.1 | `shared_preferences` verified and approved first |
| **5.4** | **Onboarding:** S03 and S03b (Study preferences) in the order **Grade → Education system → Academic track → Area**, the first-run gate, the Profile-tab row, the Home area pill saving through the repository, the "Not decided yet" status and revalidation, removal of the prefilled demo student from the running app, test fixtures for complete profiles. | S03 | 5.3; Gate 2 screenshots at three sizes |
| **5.5** | **Center profile F8 extension:** optional verified opening information (verified with test fixtures only), and **Available classes** (each offering as one card) **beside the unchanged Teachers and Weekly schedule sections**, amended into S08. | F8 extension | 5.1, 5.2 |
| **5.6** | **Verification and closure:** extended journey tests, emulator checks at 393/360/320 dp, the launcher harness on the emulator, release-guard recheck, closure document. **Physical Android-device verification is an explicitly PENDING acceptance item (below); it is never silently waived.** | Addendum §7 | The device decision (A-4) |

### 2.0 Progress (20 Nov 2026)

| Step | State | Commits |
|---|---|---|
| 5.0 | Done, Gate 1 approved | `a712ae1` |
| 5.1 Contact | **Done** (dependency, Contact with sheet and G0-16, isolated harness) | `e9ff02b`, `71526f9`, `a8f2e6b` |
| 5.2 Directions | **Done** (verified-address route request, tests, harness button) | `ece5354` |
| 5.3 Local preference storage | **Done** (`shared_preferences` 2.5.6 approved and recorded; bundled catalog, versioned record, recovery rule) | `49c0f0b`, `546e3cf` |
| 5.4 Onboarding and Study preferences | **Done** (S03, S03b, first-run gate, Profile row; emulator checks follow Step 5.5) | Step 5.4 commit |
| 5.5 Center profile F8 extension | **Done** (Available classes, optional verified opening information, S08 amended as §16) | Step 5.5 commit |
| 5.6 Verification and Gate 2 evidence | **Done; awaiting the owner's final Gate 2 and Phase 5 approval.** Three defects reported at `f0bd898` (`docs/milestones/phase-5-closure.md` §6) and **corrected on 21 Nov 2026** (D-1 snackbar above the action bar, D-2 stable choice chips, D-3 caption on onboarding only; §11). Physical Android (deferred to Phase 11, not waived) and iOS (D7) items PENDING | `f0bd898`; corrections `53a2025`, `b21f230`, `e1d1a4d`; closure update (next commit) |

The owner authorized completing 5.1 and 5.2 consecutively on 20 Nov 2026. The Kotlin setting `kotlin.incremental=false` was approved on the same day after a reproduced cross-drive failure (`docs/decisions/dependencies.md`). **Physical-device verification of Contact and Directions remains PENDING (§2.1):** everything so far ran on an Android emulator, and nothing was run on iOS.

Order rationale: Contact has an approved base spec (S07 §4.9, S08 §4.7), so it can start while the S03 and F8 work is reviewed.

Every step follows the Milestone 1 workflow: plan, approval, one step, `dart format`, `flutter analyze` (0 issues), full tests, emulator check, screenshots for UI steps, owner documents and references unchanged, **one local commit**, report, wait. Dependency additions are separate commits.

### 2.1 Step 5.6 acceptance: physical Android device (A-4)

- **Today there is an Android emulator only.** A physical Android phone may be obtained later. **No document, report or closure may claim that a physical device was tested** unless one was.
- **Phase 5 uses the emulator** for development, automated checks, manual UI verification and the supported launcher-harness checks.
- **Pending acceptance item in Step 5.6:** *"Contact (Call, WhatsApp) and Directions verified on a physical Android device"*, with the harness run on that device. It is recorded as **PENDING** until done.
- **If no physical device is available at Step 5.6**, the closure report **states the limitation plainly** (the real hand-off to the dialer, WhatsApp and maps was not tested on a device) and **asks the owner for a separate closure decision**. The item is **not waived by default**, and Phase 5 is not reported as fully verified.
- **No real calls, no messages sent, no fictional contacts in runtime demo data**, on the emulator or on any device.

## 3. Decisions log

### 3.1 Decided by the owner (19 Nov 2026, Gate 1 decision)

| ID | Decision |
|---|---|
| D8 | **Two education systems:** Thanaweya Amma and the Egyptian Baccalaureate. Grade and area required; **academic track required when applicable**; all preferences editable later; **no automatic track selection**; revalidation when the system or grade changes; stored locally and restored after a restart. |
| D8 | **No system-based or track-based discovery filtering in Phase 5.** |
| S03 | **Approved:** both systems, grade-dependent tracks, **Grade → Education system → Academic track → Area**, and "Not decided yet" for Secondary 1 only. |
| S3-13 | **"Not decided yet":** an explicit status, not a third curriculum; Secondary 1 only; no track; moving up requires a definite system and track. A valid Secondary 1 record with `systemStatus: undecided`, no system ID and no track ID stays valid. |
| S3-14 | Fourth Baccalaureate track: **"Arts and Literature"**, ID `eb-arts-literature`. |
| S3-6 | **Pilot areas:** Shoubra, Shoubra El Kheima, Ain Shams. (See §4 for the PRD discrepancy.) |
| S3-17 | Field order **Grade → Education system → Academic track → Area.** |
| S3-1 | **The track mapping is retained**, with sources identified by tier and the limitation recorded: **no decree was inspected directly; the Gazette issues were not read** (S03 §3.3–§3.4). |
| S3-3, S3-8 to S3-12, S3-15, S3-16 | Accepted as described in the S03 draft. |
| **S3-18** | **Approved** (catalog and single-record storage architecture), **with the recovery rule clarified into three situations**: no record = genuine first run with no warning; a recognizable version 1 record with invalid fields = recover individually valid selections in dependency order, with a notice, without mutating the record while reading; a corrupted, unreadable, wrong-type or unsupported-version record = interpret and recover nothing, show empty onboarding with a notice, and preserve the stored value until a complete, valid save replaces it. **Storage operations can fail and values are validated after every restart; a single-record write is not described as an atomic or immediately durable transaction.** Never guess a system, track, grade or area. |
| F8 | **Approved as an extension of the existing Center profile.** Teachers and Weekly schedule stay alongside Available classes. **No S09 page.** |
| F8-7 | **Optional opening information is verified with test fixtures only**; no opening hours are invented in runtime demo data. |
| A-1, A-2 | Contact always opens the verified-channel sheet; it shows the phone number beneath each action. |
| A-3 | The temporary runtime demo-data override is **rejected**; no fictional channel in runtime demo data. |
| A-5, A-6, A-7 | WhatsApp with no prefilled message; Directions use a **verified** branch address and request directions to the destination; privacy wording acknowledges that the selected number or address is passed to the external app. |
| **A-8** | **Approved:** the isolated `tool/` launcher harness **and its three safety checks** (production code cannot import it; it never places calls or sends messages; it adds no unrelated dependency). The checks are acceptance conditions for Step 5.1. |
| **A-4** | **Decided for now: emulator only.** A physical phone may come later. The physical-device item stays **pending** in Step 5.6 (§2.1) and is not waived. |
| **D7** | **The iOS cloud-build decision remains deferred.** |
| **D9** | **No push until repository privacy is resolved.** |
| Sequence | 5.0 → 5.1 → 5.2 → 5.3 → 5.4 → 5.5 → 5.6. |

### 3.2 Open

| ID | Item | Where |
|---|---|---|
| **A-4 (device)** | **Physical Android device verification: PENDING.** Obtaining a phone is the owner's call. If none exists at Step 5.6, the owner decides separately how Phase 5 closes. | §2.1 · Addendum §7 |
| **D9** | Make the GitHub repository private (the condition for any push). | Owner |
| **Gazette comparison** | The Gazette issues of Decisions 213/2025 and 150/2026 remain unread; the 150/2026 publication date and issue are unconfirmed. The limitation is recorded, not closed. | S03 §3.4 |
| **Step 5.1** | Needs its own authorization, including the `url_launcher` verification and approval. | Owner |

(D7 is deferred, not open.)

## 4. Documented discrepancies

| # | Discrepancy | Handling |
|---|---|---|
| 1 | **PRD §3 names two launch areas** (Shoubra, Cairo, and Shoubra El Kheima, Qalyubia) and §15 D8 leaves the area list to the owner. The owner's decision **S3-6 (19 Nov 2026) approves three pilot areas, adding Ain Shams, Cairo.** | **The PRD is not edited.** Phase 5 documents follow the owner's later decision (source priority: the owner's explicit decisions rank first). A PRD version entry for §3 is for the owner to approve separately. |
| 2 | **Education system, track and "Not decided yet" are not in the PRD** (F2 mentions grade and "track if applicable" only). | Recorded as the owner's D8 decisions; no PRD edit. |
| 3 | **The Gazette-based mapping has not been checked against the Gazette itself** (S03 §3.4). | Limitation recorded; mapping retained by the owner's decision. |

## 5. Constraints that apply to every step

No packages without verification and approval · no fabricated real-world data (demo has no contact channels; **no fictional channel and no fictional opening hours are ever put into runtime demo data**; test fixtures stay inside tests; the harness uses fictional inputs outside `lib/`) · **no real calls and no messages sent** · demo actions stay disabled · release builds refuse demo data · no secrets · Android and iOS only · English only · design system unchanged except by owner-approved amendments · previous commits and the protected owner documents and reference images are never modified · no push, merge, rebase or amend without the owner's approval.
