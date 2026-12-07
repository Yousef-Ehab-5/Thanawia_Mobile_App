# S03 · Onboarding and study preferences (education system, grade, academic track, area): screen specification (Gate 1)

| | |
|---|---|
| Status | **Gate 1 APPROVED by the owner on 19 Nov 2026 (revision 6)**, after the S3-18 recovery clarification was applied and the consistency checks passed. This approves the specification for implementation in Steps 5.3 and 5.4 **only after separate step authorizations**; it does not approve any code. Items marked *owner decision* were decided by the owner on 19 Nov 2026. The source-record limitations (§3.3, §3.4) and the PRD area-scope discrepancy (§3.2) are preserved. |
| Phase | 5, Step 5.0 (documentation only). Built in Step 5.3 (local storage) and Step 5.4 (screens) only after Gate 1. |
| Based on | PRD F2, FR-10, FR-12, FR-13 · S04 §4.1, §6.4 · S05 E-1 · design system §7.1, §7.2, §7.6, §7.13, §7.17, §7.18 · ADR-001 |
| Reference images | **None exist for onboarding.** Only approved design-system components are used (no new component, color or size). This deviation is listed at Gate 2. |
| Data | A **bundled local catalog** (§3.2): education systems, grades, tracks and the pilot areas. It is real-world reference data, **not demo data**, and needs no network. |

---

## 1. Purpose

Onboarding asks what the student studies and where: **education system, grade, academic track (when it applies) and area.** Manual pickers, **no location permission and no GPS** (FR-10).

- **Grade and area** are the default scope of Home and Explore, as before (S04, S05 E-1).
- **Education system and track are saved with the student's study details and change no result in Phase 5** (§10).

**The same form is "Study preferences" (S03b)**, where every selection can be changed later (§6.4).

## 2. Owner decisions applied (19 Nov 2026)

1. Two education systems are supported: **Thanaweya Amma** and the **Egyptian Baccalaureate**.
2. **Grade and Area are required.** **Education system is required** (see 3). **Academic track is required when it applies** to the chosen system and grade.
3. **S3-13, Option 2: Secondary 1 students may choose "Not decided yet"** for their education system. It is an **explicit undecided status, not a third curriculum**. It is valid only for Secondary 1 and has no track. Moving to Secondary 2 or 3 requires a definite system and an applicable track. The app never chooses either.
4. **S3-14, Option 2:** the fourth Baccalaureate track is **"Arts and Literature"**, ID `eb-arts-literature`.
5. **S3-6:** the pilot areas are **Shoubra, Shoubra El Kheima and Ain Shams**.
6. **All preferences can be edited later.**
7. **No automatic track selection**, and **no system-based or track-based discovery filtering in Phase 5.**
8. Preferences are saved on the device and restored after a restart.
9. **S3-17: the order of the fields is Grade → Education system → Academic track → Area.** This supersedes the earlier order (system first), because the grade decides which system options exist ("Not decided yet" only in Secondary 1) and whether a track applies. The system is still chosen **before** the grade-dependent academic track.
10. **S3-3, S3-8 to S3-12, S3-15 and S3-16 are accepted as described** in the earlier S03 draft (§15). **S3-18 is not accepted until the owner has read its exact wording (§15.1).**
11. **D7 (iOS cloud build) is deferred; D9 (repository privacy) must be resolved before any push.** Neither affects this screen.

## 3. Systems, grades, tracks and areas

### 3.1 Mapping and stable identifiers

IDs are **permanent**. Systems and tracks are **prefixed by system**, so two tracks can never share an ID. **"Not decided yet" is a status, not a catalog system**: it has no catalog entry, no track list, and is stored as a status value (§9), so it can never be mistaken for a curriculum.

| Education system choice | Secondary 1 | Secondary 2 | Secondary 3 |
|---|---|---|---|
| **Thanaweya Amma** (`thanaweya-amma`) | No track | **Scientific** `ta-scientific` · **Literary** `ta-literary` | **Science** `ta-science` · **Mathematics** `ta-mathematics` · **Literary** `ta-literary` |
| **Egyptian Baccalaureate** (`egyptian-baccalaureate`) | No track | **Medicine and Life Sciences** `eb-medicine-life-sciences` · **Engineering and Computer Science** `eb-engineering-computer-science` · **Business** `eb-business` · **Arts and Literature** `eb-arts-literature` | the same four |
| **Not decided yet** (status `undecided`) | **Valid. No track.** | **Not valid** (a definite system is required) | **Not valid** (a definite system is required) |

Grade IDs: `secondary-1`, `secondary-2`, `secondary-3` (as in the catalog today).

Rules that follow:
- Track is required **only** when the (system, grade) pair has options: Secondary 2 and 3 with a definite system.
- `ta-literary` is valid in Secondary 2 and 3; the four Baccalaureate tracks are valid in both. Every other track is valid in one grade only (§7).
- Every pair that has tracks offers at least two, and **the app never preselects one**, even then.

### 3.2 The bundled catalog (works offline)

- **Contents (Phase 5):** the two systems, three grades, the §3.1 tracks and the **three pilot areas**:

| Area (label) | ID | Governorate |
|---|---|---|
| Shoubra, Cairo | `shoubra` | Cairo |
| Shoubra El Kheima, Qalyubia | `shoubra-el-kheima` | Qalyubia |
| Ain Shams, Cairo | `ain-shams` | Cairo |

- **Bundled in the app, read with no network call.** Onboarding and Study preferences therefore **work with no connection** and have no loading, offline or "could not load options" states from the catalog. A later remote catalog (Phase 7) may only refresh or extend it; **it must never be required to complete onboarding.**
- **It is reference data, not demo data:** it ships in every build, including release, and is not labelled "Demo" (the Demo labelling applies to demo listings only).
- **One area list everywhere:** onboarding, Study preferences, the Home area picker and Explore's area filter use the **same** list, so a student can never choose an area another screen does not know.
- The ID `eb-arts-literature` and every ID above are final once Step 5.3 ships.
- **Documented discrepancy with the PRD (the PRD is not edited):** PRD §3 (13 Nov 2026) names **two** launch areas, Shoubra (Cairo) and Shoubra El Kheima (Qalyubia). The owner's later decision S3-6 (19 Nov 2026) approves **three** pilot areas by adding **Ain Shams (Cairo)**. **This document follows the owner's later decision** (source priority: the owner's explicit decisions rank above the PRD). The PRD is a protected-scope document and is left unchanged here; a PRD version entry is for the owner to approve separately. The same discrepancy is recorded in `docs/decisions/phase-5-plan.md` §4.

### 3.3 Source record: what the mapping was checked against

**Plain statement of what was and was not inspected.** **No decree was inspected directly.** The Official Gazette (الوقائع المصرية) issues containing Decisions 213/2025 and 150/2026 were **not** opened or read, and the State Information Service (SIS) page for the August 2026 announcement failed its certificate check, so only its search-result text was seen. Everything said below about the decrees comes from **secondary reproductions** (news outlets and a legal-reference site), checked for agreement with each other. **The mapping is therefore "consistent with the decree text as those sources reproduce it". It has not been compared with the Gazette itself, and no document may say that it was.**

**Source tiers used in this record:**

| Tier | Sources | Opened? |
|---|---|---|
| **Official, primary** | The Official Gazette issues (Decisions 213/2025 and 150/2026) | **No** (not retrieved) |
| **Official, secondary to the decree** (government statements about the system) | Cabinet of Egypt, 8 Jan 2025 ([page](https://www.cabinet.gov.eg/News/Details/78262)); Ministry of Education English news page on the proposal ([moe.gov.eg](https://moe.gov.eg/en/what-s-on/news/baccalau/)); SIS report of the 17 Aug 2026 Supreme Council meeting | Cabinet and Ministry pages **yes**; SIS page **no** (search text only) |
| **Government portal, not about the decree** | Cairo Governorate portal, 29 Jul 2026 (exam results by stream) ([page](https://www.cairo.gov.eg/en/news/2026/july/29/education/)) | Yes |
| **Secondary: news outlets** | Al-Ahram Business, Al-Ahram Gate, Al-Ahram Weekly, Youm7, Cairo24, Kashqol, Cairo Mubasher, EgyptToday | Yes (some pages blocked; those are not relied on) |
| **Secondary: legal-reference site** | lawhub.info (reproduces the text of Decision 150/2026; third-party, not the Gazette) | Yes |

**Signing date versus Gazette publication date.** They are different events and are kept apart. **Every date below comes from a secondary source; none was read in the Gazette:**

| Decision | Signed / dated | Published in Al-Waqa'i Al-Misriyya | Notes and uncertainty |
|---|---|---|---|
| **213 of 2025** (Baccalaureate adopted as an alternative to Thanaweya Amma) | **3 Sep 2025** ([Cairo24](https://www.cairo24.com/2279094)) | **11 Sep 2025** ([Al-Ahram Business](https://business.ahram.org.eg/News/5719.aspx)); other outlets reported it on 12 Sep 2025 without a date | The decision's last article says it is published in the Gazette; it applies from the 2025/2026 academic year. Reports disagree on the earlier Supreme Council approval dates (22, 26 or 30 Aug 2025); that does not affect the mapping. **The Gazette issue number was not found.** |
| **150 of 2026** (study and assessment system, Baccalaureate) | **18 Aug 2026**, signed by the Minister (text on [lawhub.info](https://lawhub.info/eg/?p=19699)) | **Reported as Gazette issue No. 228 of 15 Oct 2026** ([Kashqol](https://www.kashqol.com/272865)); **I could not confirm the issue** | Its Article 11 says it takes effect the day after publication (lawhub text); if the reported publication date is right, that is **16 Oct 2026**. The Ministry reportedly sent directorates a letter to apply it in 2026/27. The dates are not needed by the app, but they are **not confirmed**. |

**What each says that the mapping uses:**
- **Decision 213/2025** (text reproduced by [Al-Ahram Business](https://business.ahram.org.eg/News/5719.aspx) and [Youm7, 12 Sep 2025](https://www.youm7.com/story/2025/9/12/الجريدة-الرسمية-تنشر-قرار-وزارة-التربية-والتعليم-بشأن-البكالوريا/7118893)): the system is optional and lasts three years; **first secondary has no tracks** ("أولاً - الصف الأول الثانوي": six counted core subjects plus non-counted subjects); the four tracks **"مسار الطب وعلوم الحياة"، "مسار الهندسة وعلوم الحاسب"، "مسار الأعمال"، "مسار الآداب والفنون"** appear under **second and third secondary** ("ثانياً - الصف الثاني الثانوي"، "ثالثاً - الصف الثالث الثانوي"). A later news report ([Kashqol, 15 Oct 2026](https://www.kashqol.com/272865)) cites its Article 2 for the tracks and for third-year track changes.
- **Decision 150/2026** (as reproduced by the third-party legal-reference site lawhub.info, **not** the Gazette): **Article 2** (second year): compulsory Arabic, first foreign language and Egyptian History, then **one specialization subject per track from a pair**; **Article 3** (third year): Religious Education (70% pass, not counted) and **two counted specialization subjects per track**. The same four Arabic track names.
- **Government announcement concerning Decision 150/2026:** the Supreme Council for Pre-University Education met on **17 Aug 2026** under the Minister and agreed the mechanisms; the Minister issued **two decisions** (Baccalaureate study, assessment and exams; and the General Secondary certificate). The announcement gives **no decision numbers**. It appears on [SIS](https://sis.gov.eg/ar/المركز-الإعلامي/الأخبار/المجلس-الأعلى-للتعليم-قبل-الجامعي-يستعرض-آليات-تطبيق-نظام-شهادة-البكالوريا-المصرية/) (the text was readable through search; the page did not open) and in [Al-Ahram Gate, 17 Aug 2026](https://gate.ahram.org.eg/News/5890198.aspx), which names the four tracks, ties them to second and third secondary and says Decision 213/2025 remains in force. So the link between "150" and the announcement is the content (study system), not a published number.
- **Context only:** [Cabinet of Egypt, 8 Jan 2025](https://www.cabinet.gov.eg/News/Details/78262): the Baccalaureate has a first-secondary preparatory phase, then second and third secondary with a track subject; a preliminary approval, not a decree.
- **Not the same decision:** a moe.gov.eg news item numbered "150" concerns school discipline and educational incentives. It is not used.
- **Thanaweya Amma:** **no decree text was found for its stream structure.** It rests on the Ministry-quoting press: [Al-Ahram Weekly, 22 Aug 2024](https://english.ahram.org.eg/NewsContentP/50/530475/AlAhram-Weekly/New-go-at-education.aspx) (first year common; Scientific and Literary streams from the second year; Scientific splits into Science and Mathematics in the third year) and [the July 2026 results by Science, Mathematics and Literary stream](https://www.cairo.gov.eg/en/news/2026/july/29/education/). **Lower confidence than the Baccalaureate.**

| Mapping item | Evidence | Result |
|---|---|---|
| Thanaweya Amma: Secondary 1 no track; Secondary 2 Scientific or Literary; Secondary 3 Science, Mathematics or Literary | Ahram Weekly 2024; the July 2026 results; Cairo Mubasher on first-year students choosing scientific or literary specializations | ✅ consistent (press only) |
| Baccalaureate: four tracks, Arabic names | Decision 213/2025 as reproduced (Al-Ahram Business, Youm7); Decision 150/2026 Articles 2 and 3 as reproduced (lawhub.info); the Aug 2026 announcement (Al-Ahram Gate, SIS text); the Cabinet statement of Jan 2025 | ✅ consistent across **separate secondary reproductions and government statements**; **not compared with the Gazette** |
| Baccalaureate: tracks in Secondary 2 and 3; none in Secondary 1 | Same sources | ✅ consistent (same limitation) |
| English track labels | Only the Ministry's English page says "Arts and **Literature**"; the others are translations ("humanities" appears in the Cabinet statement). **The owner chose "Arts and Literature" (S3-14).** | ✅ matches the Ministry's own English |
| Both systems run side by side | The first Baccalaureate cohort sits exams in 2027 alongside Thanaweya Amma ([EgyptToday](https://www.egypttoday.com/Article/1/148481/Al-Azhar-approves-shift-to-Egypt-s-new-secondary-education)) | ✅ consistent |

### 3.4 Remaining uncertainty (labelled)

1. **The Gazette issues have not been read, and no decree was inspected directly.** The decree text is taken from secondary reproductions. A comparison with the issues (213/2025, reported as published 11 Sep 2025; 150/2026, reported as issue 228) remains open and is the only way to turn "consistent with reproductions" into "verified". This is a verification gap, not a known error. **The owner has decided to retain the mapping (S3-1) with this limitation recorded.**
2. **The publication date and issue number of Decision 150/2026 are unconfirmed.**
3. **No decree was found for Thanaweya Amma's streams.** That mapping is press-based.
4. **Not modelled** (S3-3): Al-Azhar secondary, technical secondary, international certificates (IGCSE, IB, American Diploma), and the Baccalaureate's second-year specialization-subject choice (for example Physics or Mathematics). The app does not collect it.

## 4. Screen map

| Screen | When | Route (proposed) |
|---|---|---|
| **S03 Onboarding** | First launch, or whenever the saved study details are incomplete or invalid (§6.1) | `/welcome`, above the tabs, no bottom navigation, no back button |
| **S03b Study preferences** | The student edits their details later (§6.4) | `/study-preferences`, above the tabs, with a back button |
| **Area picker sheet** | Both screens, and the Home area pill (S04 §4.1) | a sheet (the existing choice sheet) |

## 5. Layout and components (393 dp, 100% text), in the order Grade → Education system → Academic track → Area (S3-17)

```
┌──────────────────────────────────────────┐
│  Demo content                            │ (builds that use demo listings only)
│  Welcome to Thanawia                     │ display
│  Tell us about your studies. Your grade  │ bodyLarge, secondary
│  and area choose the teachers and        │
│  centers you see first.                  │
│                                          │
│  Grade                                   │ titleMedium
│  ( Secondary 1 ) ( Secondary 2 ) ( … 3 ) │ choice chips, wrap
│                                          │
│  Education system                        │
│  ( Thanaweya Amma ) ( Egyptian Bacc… )   │ choice chips, wrap
│  ( Not decided yet )                     │ only when Secondary 1 is selected
│  You can change this later in Study      │ caption
│  preferences.                            │
│                                          │
│  Academic track                          │ only when it applies
│  ( Science ) ( Mathematics ) ( Literary )│ choice chips, wrap
│                                          │
│  Area                                    │
│  [ Area │ Choose area            ⌄ ]     │ selector (design system §7.13)
│                                          │
│  ⓘ Your choices stay on this device.     │ caption
│    No location permission is needed.     │
│ ────────────────────────────────────────  │
│  [            Continue                ]  │ sticky primary button (design system §7.17)
└──────────────────────────────────────────┘
```

| Part | Component | Notes |
|---|---|---|
| Title and intro | `display`, `bodyLarge` | First run only. S03b uses the detail bar titled "Study preferences", no intro. The intro mentions only grade and area (§10). |
| Grade | Choice chips, single select | Always present, first. |
| Education system | Choice chips (design system §7.6), single select | The **two real systems are always shown. The status chip "Not decided yet" is shown only when Secondary 1 is selected**, so it is **never offered for Secondary 2 or 3** and never appears before a grade is chosen (§7). Caption **on S03 (first run) only**: "You can change this later in Study preferences." **S03b does not show it** (correction D-3, 21 Nov 2026): on the screen named "Study preferences" it would repeat its own name |
| Academic track | Choice chips, single select | **Only when a definite system and a grade are chosen and that pair has tracks (§3.1).** Absent otherwise (not disabled). |
| Secondary 1 note | `caption` | When Secondary 1 is selected: "Secondary 1 has no track to choose." |
| Area | Selector with label "Area" (design system §7.13); "Choose area" while empty | Opens the existing choice sheet with the three pilot areas. |
| Privacy line | `caption`, info icon | "Your choices stay on this device. No location permission is needed." With a signed-in account (accounts came after this spec): "Your choices are saved with your account. No location permission is needed." |
| Action | Primary button (design system §7.1) in the sticky bar | "Continue" on first run, "Save changes" in S03b. Pending state: spinner, not tappable. |

The bar follows the shared placement rule (design system §7.17, T-3).

## 6. Behavior

### 6.1 First run and the gate
- On start the app reads the saved record (§9) and asks one question: **are the saved study details complete and valid?** (derived, not a stored flag). Complete means all of:
  - the grade exists in the catalog;
  - the system choice is valid **for that grade**: a catalog system, or `undecided` **only in Secondary 1**;
  - **if** the (system, grade) pair has tracks, the saved track is one of its options; **if** it has none, no track is saved;
  - the area exists in the catalog.
- If not, S03 opens, and **after Continue the student goes to the page they were heading for** (for example a teacher link), otherwise Home.
- **Three different starting situations are kept apart (S3-18, owner clarification):** (1) **no stored record** is a genuine first run: S03 with **nothing selected** and **no warning**; (2) a **recognizable version 1 record with some invalid fields**: S03 with the individually valid selections filled in, in dependency order, and a recovery notice; (3) a **corrupted, unreadable, wrong-type or unsupported-version record**: S03 **empty**, with a recovery notice, and **no field of it is interpreted or recovered**. **Reading never changes the stored record.** **A system, track, grade or area is never guessed or substituted.** Details in §9.
- No "Skip" and no preselected option.
- Android back on S03 leaves the app; iOS has no back control.

### 6.2 Choosing
- A chip selects (check icon, design system §7.6). Choosing the selected chip again keeps it selected.
- Choosing a grade or a system may change what is valid (§7). Because the grade comes first, "Not decided yet" can only be selected in Secondary 1; it is cleared only when the student later changes the grade.
- Choosing an area closes the sheet and fills the selector.
- Nothing is saved until **Continue** / **Save changes**: choices are a draft on the screen.

### 6.3 Continue and Save changes
- **Validation is inline (FR-12).** With something missing, nothing is saved; each missing item shows an error (icon + text): "Choose your grade." · "Choose your education system." · "Choose your academic track." · "Choose your area." (the screen order). Focus and the screen reader move to the **first missing item in screen order**, and the errors are announced.
- **"Not decided yet" counts as a complete system choice in Secondary 1 only.** In Secondary 2 or 3 it is not offered, and a record holding it with those grades is invalid and cannot be saved.
- With everything valid: **persist first, then publish** (ADR-001); the button shows its pending state. On success: S03 goes to the page they came for or Home; S03b goes back with the snackbar **"Study preferences updated"**.
- On failure the draft stays, nothing changes, and a snackbar says **"We couldn't save your choices. Try again."**
- **S03b back** leaves without saving. No dialog.

### 6.4 Editing later (all selections)
- **S03b "Study preferences"** edits **education system (including moving from "Not decided yet" to a definite system), grade, track and area**, with exactly the rules above. It opens from a "Study preferences" row on the **Profile tab** that shows the saved details: "Thanaweya Amma · Secondary 3 · Science · Shoubra, Cairo"; "Egyptian Baccalaureate · Secondary 2 · Business · Ain Shams, Cairo"; **"Education system not decided · Secondary 1 · Shoubra, Cairo"** (Secondary 1 with the status). Until Phase 8 this row is the only thing the Profile tab holds besides its placeholder text.
- **Home area pill** (S04 §4.1): a quick **area-only** change that saves immediately (persist first, then publish) with the snackbar "Showing results for {area}". It never touches system, grade or track.
- **Moving up a grade** (for example Secondary 1 → 2) is an ordinary edit in S03b; §7 shows what is cleared and what the student must choose.
- Explore's filter chips change only the current search (E-1).

## 7. Revalidation (the system, the grade or the status changes)

Details are checked in **dependency order: grade → system choice → track → area**. A value that is not valid for the new situation is **cleared, never substituted**, and its dependants are cleared with it.

| Change in the draft | Result |
|---|---|
| Grade **Secondary 1 → 2 or 3** while the choice is **"Not decided yet"** | The status is **cleared** (invalid in these grades); the "Not decided yet" chip disappears; the track section stays hidden until a definite system is chosen. Hint and announcement in §7.1. |
| Grade **Secondary 1 → 2 or 3** with a **definite system** | System kept. Track section appears, **empty**. |
| Grade **2 or 3 → Secondary 1** | System kept (valid in Secondary 1). Track **cleared** (no tracks in Secondary 1). The "Not decided yet" chip appears again, **not selected**. |
| **Definite system A → definite system B** | Track **cleared** (no track belongs to the other system), with the track hint. |
| System → "Not decided yet" (possible in Secondary 1 only) | Track cleared (none exists in Secondary 1). |
| Thanaweya Amma, Secondary 2 ↔ 3 | `ta-literary` **kept**. `ta-scientific` (Secondary 2 only), `ta-science` and `ta-mathematics` (Secondary 3 only) **cleared**. |
| Baccalaureate, Secondary 2 ↔ 3 | All four tracks valid in both: **kept**. |
| Grade or system chosen for the first time | Dependent sections appear **empty**. With no grade chosen, the system section shows the two real systems only. |

**Rules that never bend:**
- **The app never selects a system or a track for the student**, including when options shrink, when "Not decided yet" is cleared, or when only one choice could still apply. A selection comes only from the student's tap.
- **No mapping between systems or tracks** (Scientific ↔ Medicine and Life Sciences, Thanaweya Amma ↔ Baccalaureate): no equivalence is assumed.
- The same checks validate saved details at start (§6.1), so the screen, the gate and the tests agree. They are **pure functions** in the display layer.

### 7.1 Hints and announcements
- Track cleared: **"Your track options changed. Choose your academic track."** (hint under "Academic track", no error color); announcement **"Track options changed. Choose your academic track."**
- Status cleared by a grade change: **"“Not decided yet” is only for Secondary 1. Choose your education system."** (hint under "Education system"); announcement **"{grade} selected. “Not decided yet” is only for Secondary 1. Choose your education system."**
- A grade change that clears nothing announces only **"{grade} selected."**

## 8. States

| State | What the student sees |
|---|---|
| **Reading saved details at start** | A brief neutral splash (no network involved). The outcome is one of the three situations in §6.1 and §9. A read that throws is treated as **unreadable** (situation 3). Nothing is written while reading. |
| **Catalog** | Bundled: no loading, offline or error state. (A unit test guards that no list is empty.) |
| **Offline** | Fully usable. No screen of onboarding or Study preferences makes a network call. |
| **Saving** | Button pending; the form is not editable meanwhile. |
| **Save failed** | Snackbar (§6.3); draft kept. |
| **Recovery notice, situation 2** (recognizable version 1 record with some invalid fields) | A message banner under the intro (S03) or the detail bar (S03b): **"Some of your saved details are no longer available. Please check them."** The individually valid selections are filled in. |
| **Recovery notice, situation 3** (corrupted, unreadable, wrong-type or unsupported-version record, or a read that throws) | The same banner position: **"We couldn't read your saved details. Please choose them again."** The form is **empty**. |
| **Builds with demo listings** | "Demo content" caption at the top, as on Home. |

## 9. Persistence: one versioned record, safe recovery

**What is stored.** One record, on the device only, holding **one value under one key**, so the record is read and written as a unit. **Storage operations can fail, and a single-record write is not described as a guaranteed atomic or immediately durable disk transaction: nothing in this design depends on that.** A write that reports success is still **validated again after every restart**, and so is every other value. (What the storage package actually guarantees is checked when it is verified, Step 5.3; it can only make the design safer, never excuse skipping validation.)

```
{ "v": 1,
  "gradeId": "secondary-2",
  "systemStatus": "decided" | "undecided",
  "systemId": "egyptian-baccalaureate",     // present only when decided
  "trackId": "eb-business",                 // present only when the pair has tracks
  "areaId": "shoubra" }
```

- `systemStatus: undecided` is **an explicit status**, with no `systemId` and no `trackId`. It is never stored as a system ID.
- **Only complete, valid records are written** (§6.3). A draft is never persisted. The key name is chosen in Step 5.3 and then stays stable (Phase 8 migrates it). **Reading never writes**: no recovery step, notice or migration touches the stored value; only a successful save of a complete, valid record replaces it.
- **Same implementation in every build** (debug, profile, release): it holds the student's own choices, not demo data. Only listings are demo.

**Reading and recovery** (never a crash, never a guess, never a write):

**What "recognizable version 1" means:** the stored value parses as a JSON object, its `v` is the integer `1`, and every field that is present has the expected type (strings). Anything else is **not recognizable**.

| # | Situation | Result |
|---|---|---|
| 1 | **No stored record** | **Genuine first run.** S03 empty, **no warning**. |
| 2 | **Recognizable version 1 record containing some invalid fields** (an ID unknown to the catalog; an inconsistent combination such as a track with `undecided`, `undecided` with Secondary 2, or a track not valid for the pair; a missing required field) | **Recover individually valid selections only, in dependency order** (grade, then system choice for that grade, then track for that system and grade, then area). An invalid selection is empty, and **everything that depends on it is empty too**. **Show the situation-2 recovery notice.** **The stored record is not changed by reading.** |
| 3 | **Corrupted, unreadable, wrong-type or unsupported-version record**: not valid JSON, not an object, empty string, a field of the wrong type, `v` missing, not an integer, or **not 1** (for example written by a newer app); **and a read that throws** | **Interpret and recover no field at all.** Show **empty onboarding** with the situation-3 recovery notice. **Preserve the original stored value** (it is not deleted, rewritten or "repaired") **until the student successfully saves a complete, valid replacement**, which then overwrites it. |
| 4 | **A valid record** (including a **Secondary 1 record with `systemStatus: undecided`, no `systemId` and no `trackId`**) | **Complete and valid.** No notice. Nothing to recover. |
| 5 | **Storage write fails** (on Continue / Save changes) | The draft stays; the failure snackbar (§6.3); nothing is published; the previously stored value is unchanged. |
| 6 | **A write reports success** | The new value is **validated again like any other after the next start**; nothing assumes it reached the disk. |

- **Versioning:** `v` is an integer. A future change adds a version with an explicit migration function; there is nothing to migrate in version 1. Unknown versions are never guessed.
- No other data is stored: no name, no location, no device identifiers (minimal data for under-18 users, PRD §10). Values are **never logged**.
- In Phase 8 the same values are copied to the profile at sign-in (FR-10): not built now.

## 10. What these choices do, and what the app must not claim

- Home and Explore use **grade and area**, exactly as before.
- **Education system, "Not decided yet" and track change no result, order, count or filter chip in Phase 5.** Listings carry grade, subject and mode only.
- **No UI text may say or imply** that teachers, centers or results are matched or recommended for the student's system or track. The Profile row and Study preferences only show what was saved. The intro mentions only grade and area.
- Explore's "All grades" filter chip is unchanged: it only widens a search. The **saved** grade can no longer be "all grades".
- A later phase may add system and track eligibility to offerings; only then may the app filter by them, with its own approved spec.

## 11. Accessibility

- Headings: the title and "Education system", "Grade", "Academic track", "Area".
- Each chip group is one group of mutually exclusive options. Each chip is announced **"{label}, selected"** or **"{label}, not selected, {n} of {total}"**; "Not decided yet" is announced like any chip and appears (and is announced as a new option) only when Secondary 1 is selected. 48-dp hit areas.
- When a section appears, changes, or a chip appears or disappears, the change is announced (§7.1). Errors are announced and take the focus.
- Reading order (the S3-17 field order): title, intro, Grade, Education system (+caption on S03 only, and hint), Academic track (+note and hint), Area, privacy line, button. (The Secondary 1 note sits at the Academic track position, where the track would be.)
- The selector reads "Area: Choose area. Double-tap to choose." or "Area: Shoubra, Cairo. Double-tap to change."
- 320 dp wide and text up to 200%: chips wrap, the selector value wraps below its label (T-2), the sheet opens at full height at large text, the bar moves to the end of the content when taller than 35% of the screen (T-3). Long names ("Engineering and Computer Science") wrap and are never truncated. Contrast follows the design system (≥ 4.5:1); errors use icon + text.

## 12. Exact English text (new l10n keys)

| Key | English |
|---|---|
| `onboardingTitle` | Welcome to Thanawia |
| `onboardingIntro` | Tell us about your studies. Your grade and area choose the teachers and centers you see first. |
| `studyPreferencesTitle` | Study preferences |
| `systemHeading` / `gradeHeading` / `trackHeading` / `areaHeading` | Education system / Grade / Academic track / Area |
| `systemNotDecidedYet` | Not decided yet |
| `systemChangeLaterCaption` | You can change this later in Study preferences. (S03 only, not S03b) |
| `noTrackForGrade` | {grade} has no track to choose. |
| `trackOptionsChangedHint` / `trackOptionsChangedAnnouncement` | Your track options changed. Choose your academic track. / Track options changed. Choose your academic track. |
| `systemClearedHint` | “Not decided yet” is only for Secondary 1. Choose your education system. |
| `systemClearedAnnouncement` / `gradeSelectedAnnouncement` | {grade} selected. “Not decided yet” is only for Secondary 1. Choose your education system. / {grade} selected. |
| `privacyOnDevice` | Your choices stay on this device. No location permission is needed. |
| `continueAction` / `saveChangesAction` | Continue / Save changes |
| `errorChooseSystem` / `errorChooseGrade` / `errorChooseTrack` / `errorChooseArea` | Choose your education system. / Choose your grade. / Choose your academic track. / Choose your area. |
| `savedDetailsInvalidBanner` (situation 2) | Some of your saved details are no longer available. Please check them. |
| `savedDetailsUnreadableBanner` (situation 3) | We couldn't read your saved details. Please choose them again. |
| `studyPreferencesUpdated` / `studyPreferencesSaveFailed` | Study preferences updated / We couldn't save your choices. Try again. |
| `profileRowUndecided` | Education system not decided |
| Catalog names (data) | Thanaweya Amma · Egyptian Baccalaureate · Scientific · Literary · Science · Mathematics · Medicine and Life Sciences · Engineering and Computer Science · Business · Arts and Literature · Shoubra · Shoubra El Kheima · Ain Shams |

Reused: area picker title and sheet, "Choose area", "Showing results for {area}". The catalog-failed, offline and empty-catalog texts proposed in revision 2 are **removed** (the catalog is bundled).

## 13. Data contract (informational, Steps 5.3 and 5.4)

- **Catalog (bundled):** `EducationSystem` (ID, name; two entries), `Grade`, `AcademicTrack` (ID, name, system), the **(system, grade) → tracks table (§3.1)**, `Area` (ID, name, governorate; three entries). The catalog owns the table; a later remote catalog extends it without UI change.
- **Study details value:** grade, **system choice** (a sealed value: `Decided(systemId)` or `Undecided`), optional track, area. `Undecided` is **not a catalog system**.
- **Pure functions in `display/`:** validation and completeness (§6.1, §7), unit-tested over every combination.
- **Repository:** the existing `ProfileRepository` contract (load/save, persist first then publish) gets a device-storage implementation (Step 5.3), used in **all** builds.

### 13.1 Test-harness defaults versus genuine first run

These are different things and must not be confused:
- **Genuine first-run behavior** is an **empty store**: S03 with nothing selected and no notice. The running app (including debug builds with demo listings) must show it, so the owner can see onboarding. **The demo profile repository must therefore stop shipping a prefilled student** (Step 5.4).
- **A complete profile for tests** is an **explicit fixture in the test helpers** (for example Thanaweya Amma · Secondary 3 · Science · Shoubra), supplied by the harness only. **It is not an app default and not demo data.** Tests of the gate, onboarding and recovery run against an empty or deliberately corrupted store, never against the fixture.
- Existing tests that start on Home keep working by passing the fixture; the Milestone 1 journey tests gain one that starts from an empty store.

## 14. S3-17 · Order of the fields (owner decision, 19 Nov 2026)

**Decided order: Grade → Education system → Academic track → Area.** It replaces the earlier order (system first), which earlier drafts kept only until the owner decided.

Why it fits now that "Not decided yet" depends on the grade:
1. **The dependencies form one chain.** The grade decides which system options exist ("Not decided yet" only in Secondary 1) and whether a track exists; system and grade decide the track.
2. **No option changes under a student who already used it.** "Not decided yet" is simply not offered for Secondary 2 and 3, so it can only be cleared when the student later changes the grade (§7).
3. **Fewer special cases:** no caption about when "Not decided yet" applies, and a shorter revalidation table.
4. **The earlier constraint still holds:** the system is chosen **before the grade-dependent academic track**.

What this order changed in this document: the wireframe and field table (§5), the first-missing-item order (§6.3), the chip rules and revalidation rows (§7), the reading order (§11), the removal of one caption string (§12) and the acceptance criteria (§16). **Persistence, IDs, the catalog and the mapping are unchanged.**

## 15. Decisions

| ID | Decision | Status |
|---|---|---|
| **S3-1** | **Retain the documented track mapping (§3.1)**, with the sources identified by tier (§3.3) and the verification limitations recorded (§3.4): **no decree was inspected directly; the Gazette issues were not read.** | **Owner decision (19 Nov 2026, final review):** mapping retained with the limitation recorded. Approved at Gate 1 (19 Nov 2026) with the limitation preserved. |
| **S3-2** | Support both systems. | **Owner decision, 19 Nov 2026.** |
| **S3-3** | Not modelled: Al-Azhar, technical secondary, international certificates, the second-year specialization subject. | **Accepted by the owner** (19 Nov 2026, final review). |
| **S3-4** | System, status and track are stored and shown; they **do not filter or rank anything** in Phase 5. | **Owner decision.** |
| **S3-5** | Secondary 1 has no track in either system. | **Owner decision.** |
| **S3-6** | Pilot areas: Shoubra, Shoubra El Kheima, Ain Shams. | **Owner decision, 19 Nov 2026.** The PRD's older two-area scope is a documented discrepancy (§3.2); the PRD is not edited. |
| **S3-7** | The app never selects a system or track; no cross-system mapping; invalid values are cleared (§7). | **Owner decision** (no automatic selection). |
| **S3-8** | Study preferences opens from a Profile-tab row; Home area pill is area-only. | **Accepted by the owner** (final review). |
| **S3-9** | Completeness is derived; a saved "all grades" value counts as incomplete. | **Accepted by the owner** (final review). |
| **S3-10** | One form, not a wizard. | **Accepted by the owner** (final review). |
| **S3-11** | No "Skip", no preselected option; Android back on first run leaves the app. | **Accepted by the owner** (final review). |
| **S3-12** | No reference image exists; Gate 2 is reviewed against the design system. | **Accepted by the owner** (final review). |
| **S3-13** | **"Not decided yet", Option 2:** an explicit status for Secondary 1 only, no track; moving up requires a definite system and track. | **Owner decision, 19 Nov 2026.** Applied in §3.1, §5, §6, §7, §9, §11 and §16. |
| **S3-14** | Fourth Baccalaureate track: **"Arts and Literature"**, ID `eb-arts-literature`. | **Owner decision, 19 Nov 2026.** |
| **S3-15** | System, status and track appear in the Profile row and Study preferences only, never in a results line, chip or count. | **Accepted by the owner** (final review). |
| **S3-16** | "Thanaweya Amma" is the system name; no extra explanation text. | **Accepted by the owner** (final review). |
| **S3-17** | Field order **Grade → Education system → Academic track → Area** (§14). | **Owner decision, 19 Nov 2026 (final review).** Applied. |
| **S3-18** | Catalog and single-record storage architecture, with the **recovery rule clarified into three situations** (§9, §15.1). | **Approved by the owner at Gate 1 (19 Nov 2026), subject to the recovery clarification, which is applied in §6.1, §8, §9, §15.1 and §16.** |

### 15.1 S3-18 · exact wording (approved at Gate 1 with the item 4 clarification applied)

> **S3-18 · Catalog and storage design**
> 1. The study catalog (the two education systems, the three grades, the grade-to-track table in S03 §3.1 and the three pilot areas in §3.2) is **bundled in the app as reference data, not demo data**. It is read **without any network access** and ships in **every build, including release**.
> 2. **Onboarding, Study preferences, the Home area picker and Explore's area filter all use this one area list.**
> 3. The student's study details are stored on the device as **one versioned record (version 1) under one key**, holding: grade ID; system status ("decided" or "undecided"); system ID (only when decided); track ID (only when the system and grade have tracks); area ID. It is **written as one value, and only when complete and valid**. A draft is never written. **Storage operations can fail, and the write is not treated as a guaranteed atomic or immediately durable disk transaction; every value is validated again after each restart.**
> 4. **Reading never writes or substitutes anything, and never guesses a system, track, grade or area.** Three situations are kept apart:
>    - **No stored record:** a genuine first run. Show empty onboarding, with no warning.
>    - **A recognizable version 1 record containing some invalid fields:** recover the individually valid selections only, in dependency order (grade, system, track, area); show a recovery notice; **do not change the stored record while reading**.
>    - **A corrupted, unreadable, wrong-type or unsupported-version record (or a read that throws):** **interpret and recover no field**; show empty onboarding with a recovery notice; **preserve the original stored value until the student successfully saves a complete, valid replacement**.
>    A valid Secondary 1 record with `systemStatus: undecided`, no system ID and no track ID **remains valid**.
> 5. **The same storage implementation is used in every build.** The running app no longer starts with a prefilled demo student; tests use an explicit fixture.
> 6. **No stored value is logged.**
>
> *Not part of this decision:* the storage key name and the storage package, which are chosen and verified in Step 5.3 (the package needs the owner's approval then).
>
> *Consequences to be aware of:* (a) the Home area picker and Explore's area filter must read this list instead of the demo listings' area list, so the three areas are the same in every build; (b) a debug run of the app starts at onboarding, because the demo profile no longer supplies a student.

## 16. Acceptance criteria (checked at Gate 2 and by tests)

1. A genuine first launch (empty store) shows S03: nothing selected, no notice, no tab bar, no Skip. Continue is blocked with inline errors, shown in screen order, until grade, system, track (when it applies) and area are chosen.
2. Unit tests cover **every combination** of grade (3) × system choice (Thanaweya Amma, Egyptian Baccalaureate, Not decided yet) × track (each option and none): which are valid, complete and which track section appears match §3.1 exactly.
3. **"Not decided yet":** offered **only when Secondary 1 is selected** (never before a grade is chosen, never for Secondary 2 or 3); counts as a complete system choice only in Secondary 1; never stored with a track; a grade change to Secondary 2 or 3 clears it with the §7.1 hint and announcement, **leaving the system and track empty** (never chosen for the student).
4. Revalidation follows §7 in the draft and when saved details are validated at start: `ta-literary` kept across Secondary 2 ↔ 3; the four Baccalaureate tracks kept; others cleared; a system change always clears the track; **no code path sets a system or track the student did not tap.**
5. The catalog is bundled: onboarding and Study preferences complete **with every network-dependent repository failing** (a test with a listings repository that always errors); no screen shows a catalog loading, offline or error state; the area list is identical in onboarding, Home and Explore.
6. **Storage and recovery (§9, S3-18):** the record is versioned and written as one value; the **three situations are tested separately**, each with its own expected screen and notice: (1) **no record**: empty onboarding, **no warning**; (2) **recognizable version 1 with invalid fields** (unknown IDs, a track with `undecided`, `undecided` with Secondary 2, a track not valid for the pair, a missing required field): only individually valid selections recovered **in dependency order**, dependants of an invalid value empty, the situation-2 notice; (3) **not valid JSON, not an object, empty string, wrong field types, `v` missing / not an integer / unknown, and a throwing read**: **no field recovered**, empty onboarding, the situation-3 notice. **In every case the stored value is byte-for-byte unchanged after reading** (a storage fake records zero writes during reading), **and in situation 3 it stays unchanged until a complete, valid save replaces it**. Never a crash; never a guessed or substituted system, track, grade or area.
7. Only complete, valid records are written. After a simulated restart the saved record is **read and validated again** (a test where a "successful" write is followed by a corrupted or missing read ends in situation 3 or 1, with no assumption that the write was durable). **A valid Secondary 1 record with `systemStatus: undecided`, no system ID and no track ID reads back as complete and valid, with no notice.** A failing write leaves the previously stored value and the draft unchanged.
8. **Editing later:** S03b edits system (including leaving "Not decided yet"), grade, track and area; saves only on "Save changes"; back discards. Moving Secondary 1 → 2 with "Not decided yet" requires a definite system, then a track.
9. Writes persist first, then publish; a failed save keeps the draft and shows the snackbar.
10. The Home area pill saves the area only and keeps system status, grade and track.
11. A link opened before onboarding is completed continues to that link afterwards.
12. **Harness versus first run (§13.1):** a test starts the real app with an empty store and sees S03; no app default or demo repository supplies a prefilled student.
13. No screen, string or announcement claims system- or track-based filtering, matching or recommendations (a test scans the new strings).
14. All nine width and text-size combinations (393/360/320 dp at 100/130/200%) have no overflow or truncation, including the "Not decided yet" chip and the Secondary 1 note; the sheet and the bar follow §11.
15. Screen readers follow §11 (groups, selected state, announcements, error focus).
16. The View has no data access or formatting; the rules (§6.1, §7, §9) are pure functions (ADR-001).
17. **Field order (S3-17):** the form, the error focus order and the reading order are Grade, Education system, Academic track, Area, in that order, in S03 and S03b; a test asserts it.

## 17. Implementation notes (Step 5.4, 20 Nov 2026)

How the approved spec was built; nothing here changes it.

- **Gate:** `lib/routing/study_gate.dart` derives `loading / needsOnboarding / ready` from the saved details; the router's `redirect` and `refreshListenable` send every location to `/welcome?from=<location>` until the details are complete and valid, then on to `from` (an in-app path only, never `/welcome`, never an outside link) or Home. A storage read failure counts as "needs onboarding", never "ready". Saving in onboarding is what opens the app: nothing navigates by hand.
- **One form, two entry points:** `StudyFormScreen(mode: onboarding | edit)` with one ViewModel (`StudyFormNotifier`). The rules (what is offered, what is cleared, what is missing) are pure functions in `lib/data/profile/study_draft.dart`; the display values come from `buildStudyForm` in `lib/display/study_form.dart`. The View formats nothing and never picks a system or a track.
- **Profile row:** "Study preferences" with the summary from `studySummary`, shown only for complete, valid details. The licenses link stays.
- **Home and Explore** read the same bundled area list; the Home pill saves through the same repository.
- **Tests:** the shared harness holds the gate open (`StudyGate.ready`) so that screen tests can use partial fixtures; every test of the gate, onboarding and Study preferences passes `realGate: true` and runs the real device repository on a fake storage. No fixture is an app default: the running app starts empty.
- **Not yet verified on a physical device.** Emulator evidence is recorded in the Step 5.5 report.

## 18. Corrections after Gate 2 review (21 Nov 2026)

Owner-authorized corrections to the Step 5.4 build; the approved rules, catalog, persistence and routes are unchanged.

- **D-3, caption:** the Education system caption "You can change this later in Study preferences." shows on **S03 only**. S03b, which is itself the Study preferences screen, does not show it (§5, §12).
- **D-2, chips:** the choice chips keep the check icon's room in every state (design system G0-18), so choosing a grade, system or track no longer moves any chip or section. On a 393-dp phone the three grade chips now sit on two rows (Secondary 1 and 2, then Secondary 3) before and after a choice.
- **D-1, messages:** the save-failure message ("We couldn't save your choices. Try again.") floats above Continue and Save changes (G0-19), so the student can retry at once. "Study preferences updated" belongs to the Profile screen that follows, and is cleared if Study preferences is opened again.

## Amendment, 8 Dec 2026 (owner: targeted refinement 01)

The area field (sign-up, onboarding, Study preferences) opens the two-level location picker (S04 amendment of the same date). Saving here still sets the student's area; the Home picker no longer does (§6.4).
