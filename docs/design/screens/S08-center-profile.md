# S08 · Center profile: screen specification (Gate 1)

| | |
|---|---|
| Status | **Approved: Gate 1** (14 Nov 2026). C-1 to C-4, C-6 and C-7 approved; **C-5 approved with an owner modification** (applied in §4.4 and §7). |
| Phase B note (24 Nov 2026) | **Superseded in part by R1** (layout, tabs, group or class selection, registration and booking) once R1 passes Gate 1. Contact, Directions, verification, branch rules and demo safety stay in force. **The bookmark is removed from the product** (Saved and favorites are withdrawn); wherever this document mentions the bookmark or Saved, read "removed". |
| Milestone | M1 (Home → Explore → Teacher profile → **Center profile**) |
| Based on | Approved design system (Gate 0) · approved Home (S04), Explore (S05) and Teacher profile (S07) specs · reference image *Horizon Learning Center Profile* · PRD F7, F9, F10, FR-1…FR-4, FR-6, FR-7, FR-13 · demo safety DS-1…DS-9 |
| Preview | `docs/design/preview/S08-center-profile-preview.html`: switch branch, expand teachers, open the branch sheet, switch state, width and text size; `?switchtest=1` runs the branch-switch test |
| Data | Fictional demo content only (Horizon Learning Center; teachers Omar Nabil, Mariam Adel, Ahmed Hossam; "Demo address" lines; neutral placeholders, D6). It is consistent with Home, Explore and the Teacher profile |

---

## 1. Purpose

The center profile shows **what happens at each branch** of a center: who teaches there, what it costs, when classes run, where it is, and how to reach it.

Its core rule (PRD FR-1 and the reference's key interaction): **switching the branch updates the area, address, teachers, prices, weekly schedule, verification date, contact and directions together.** A center-wide schedule is never shown as if it applied to every branch.

**Primary user goal:** find a convenient branch and see its teachers and timetable; then contact the center, get directions or open a teacher.
**Business goal:** center profile → teacher profile / contact / directions (PRD §14).

## 2. Reference mapping and fidelity checklist

| Reference element | Specification | Must match |
|---|---|---|
| Back · **"Center profile"** title · bookmark | §4.1 | ✔ title kept (owner decision, G0-4 #3) |
| Wide cover photo, rounded | §4.2 | ✔ 3:1, neutral placeholder (D6) |
| "Horizon Learning Center" large · pin + "Shoubra, Cairo" · description | §4.3 | ✔ |
| Branch selector: "Branch" on pale blue · "Shoubra branch" ⌄ | §4.4 | ✔ Gate 0 §7.13 |
| "Teachers at this branch" + "See all"; row cards: photo, name, subject (blue), coin + price (blue), chevron | §4.5 | ✔ Gate 0 §7.8 row card |
| "Weekly schedule": tiles with calendar icon box, "**Sun** · 6:00–8:00 PM" / "Physics · Omar Nabil" | §4.6 | ✔ detailed tiles (full day names, G0-4 #2) |
| "Contact center" (filled) + "Directions" (outlined) | §4.7 | ✔ split action bar |

**Deliberate deviations:**
1. "Demo" chip after the center and teacher names, and the demo note above the actions (D5, DS-5).
2. The area under the name shows the **selected branch's** area and changes with the branch.
3. **New:** the address of the selected branch under the selector (PRD F8).
4. **New:** "See all ({n})" shows the count and **expands the list in place** (C-1).
5. **New:** "Branch information last verified {date}" (PRD FR-4).
6. Day names in full ("Sunday", not "Sun"); a group label is appended when a teacher runs more than one group at the branch.
7. Contact and Directions **disabled** for demo data (DS-1…DS-9).

## 3. Layout and hierarchy (393 dp, 100% text)

```
┌──────────────────────────────────────────┐
│ status bar                               │
├──────────────────────────────────────────┤ ─┐
│ [←] Center profile                 [🔖]  │  │ detail bar with title (22/28 ExtraBold)
│ ┌──────────────────────────────────────┐ │  │
│ │ cover 3:1 (radius 12)                │ │  │
│ └──────────────────────────────────────┘ │  │ 16
│ Horizon Learning Center [Demo]           │  │ display 28/36
│ 📍 Shoubra, Cairo          (selected branch)│  │ bodyLarge
│ Subject specialists and small-group …    │  │ bodyLarge · 8
│ [ Branch | Shoubra branch            ⌄ ] │  │ 16 · selector 48
│ 🗺 Demo address · Shoubra, Cairo          │  │ 12 · bodyMedium
│                                          │  │ 24
│ Teachers at this branch     See all (3)  │  │ titleLarge + link
│ [photo] Omar Nabil [Demo]           ›    │  │ row cards (88 × 64), gap 12
│         Physics · 🪙 EGP 200 / session    │  │
│ [photo] Mariam Adel [Demo]          ›    │  │
│         English · 🪙 From EGP 200 / session│  │ 24
│ Weekly schedule                          │  │
│ [📅] Sunday · 6:00–8:00 PM               │  │ detailed tiles (min 64), gap 12
│      Physics · Omar Nabil                │  │
│ [📅] Monday · 5:00–7:00 PM               │  │
│      English · Mariam Adel · Regular group│  │ … all current slots
│ ↻ Branch information last verified 9 Nov 2026 │ caption
├──────────────────────────────────────────┤ ─┘ scrolls
│ ⓘ Demo listing: contact and directions are disabled. │ sticky action bar (T-3)
│ [ 💬 Contact center ]  [ ➤ Directions ]  │
└──────────────────────────────────────────┘
```

Opens above the tab bar (no bottom navigation). Margin 16; section rhythm per Gate 0.

## 4. Components and content

### 4.1 Detail bar
- **Back** (48-dp target).
- **Title "Center profile"** (22/28 ExtraBold navy, same metrics as `brand`). It wraps at large text and is never truncated (G0-4 #3). It is a label; the page heading is the center name.
- **Bookmark: same rules as the Teacher profile (T-1).** Hidden in Milestone 1 and shown from Phase 8.
  - Guests get the prompt **"Sign in to save centers"**.
  - Signed-in users: save first, then **"Saved"** / **"Removed from saved"** + Undo.
  - Accessible name: "Save Horizon Learning Center".

### 4.2 Cover photo
- 3:1, full content width, radius 12, crop to fill.
- Missing: neutral placeholder with a building icon (D6).
- Screen reader: "Photo of {center}".

### 4.3 Name, location and description
- **Name:** `display`, wraps, page heading, + "Demo" chip on demo listings.
- **Location:** pin + **area of the selected branch** ("Shoubra, Cairo"); it changes with the branch.
- **Description:** `bodyLarge`, about 300 characters max, shown in full. **Missing: hidden.**

### 4.4 Branch selection
- **2 or more published branches:** the approved branch selector (Gate 0 §7.13).
  - Label "Branch"; value = selected branch name.
  - The value wraps below the label when needed (T-2).
  - Tapping opens the **branch sheet**: title **"Choose a branch"**, one radio row per branch (min 64 dp; building icon + branch name + area), with a check on the selected row.
  - Selecting closes the sheet and updates the whole screen (§5).
  - Screen readers then hear "Showing classes, teachers and schedule for {branch}".
- **1 published branch:** a static row (building icon + branch name), no chevron, no sheet.
- **Which branch is pre-selected:**
  1. the one passed in (from a teacher's location card, a Home/Explore card, or a deep link / QR code);
  2. otherwise the branch in the student's area;
  3. otherwise the first branch.
- **Requested branch no longer available (C-5 as modified by the owner):** if the branch passed in (from a link, a saved item or a teacher's location) is not published any more, **no branch is selected and none is chosen automatically**.
  - The selector reads **"Choose a branch"**.
  - A notice card shows the generic text **"This branch is no longer available. Please choose another branch."** · button **"Choose a branch"**, which opens the branch sheet with the remaining published branches (none pre-checked).
  - The notice **never names the unavailable branch**: the backend does not expose anything about unlisted branches, not even their names (owner decision 5, Step 6 review, 17 Nov 2026).
  - Until the student chooses, the screen shows **no area, address, teachers, prices, schedule, verification date, contact or directions**, so nothing from another branch can be mistaken for the requested one.
  - After the student chooses, the screen shows that branch normally and announces "Showing classes, teachers and schedule for {branch}".
  - If the center has no published branches left, the "center not listed" state is shown (§7).
- **Address** of the selected branch: map icon + address (`bodyMedium` `textSecondary`) under the selector. **Missing: hidden**, and Directions is hidden too.

### 4.5 Teachers at this branch
- **Header:** "Teachers at this branch" (`titleLarge`).
  - With more than **2** teachers, a link **"See all ({n})"** expands the list in place; it then reads **"Show fewer"** (C-1).
  - Screen reader: "See all 3 teachers at this branch" / "Show fewer teachers".
- **Row cards** (Gate 0 §7.8): photo 88 × 64 · name + "Demo" · subject (`primary`) · price · chevron.
- **Order:** most recently verified first, then by name (no ranking).
- **Price per teacher at this branch:**
  - "EGP X / session", or "From EGP X / session" when the teacher's offerings at this branch differ;
  - **only verified prices** are shown (T-4 rule). Without a verified price, the price line is omitted.
- **Tap:** **Teacher profile (S07)** with **this branch pre-selected** as the teaching location.
- **Screen reader** per card: "Omar Nabil, Physics, 200 Egyptian pounds per session. Demo listing."
- **Empty** (no published teachers at the branch): inline state card (H-7): `person_search` · **"No teachers listed at this branch yet"** · "We're adding verified teachers for this branch."

### 4.6 Weekly schedule
- **Header:** "Weekly schedule".
- **Tiles** (Gate 0 §7.11, detailed): calendar icon box ·
  - line 1 (`titleMedium`): **"{Day} · {start}–{end}"**;
  - line 2 (`bodyMedium` `textSecondary`): **"{Subject} · {Teacher}"**, plus " · {group}" when that teacher has more than one group at this branch.
- Contains **every current slot at the selected branch**, from all teachers there. Sorted **Saturday first**, then start time. Expired slots never appear.
- **Empty schedule** (no current slots at the branch): inline state card: `event_busy` · **"Schedule not available"** · "The schedule for this branch hasn't been confirmed yet." (T-4 wording). The verification line and teachers stay.

### 4.7 Contact and directions (sticky action bar)
- **"Contact center"** (primary) opens **"Contact {center} · {branch}"**, listing only that **branch's verified** channels: **"Call"** and/or **"WhatsApp"**.
  - If the branch has none, the center's main verified channel may be offered, clearly labelled with the center name (C-4).
  - **No verified channel at all:** no button; note ⓘ **"Contact details for this branch aren't available yet."**
- **"Directions"** (outlined) opens the phone's maps app at the **selected branch** (FR-7). Hidden when the branch has no address or coordinates.
- **Layout:** side by side at ≥ 380 dp with text < 130%, otherwise stacked. Sticky, unless taller than 35% of the screen (T-3).
- **Demo listings:**
  - both buttons are visible but **disabled**;
  - the note ⓘ **"Demo listing: contact and directions are disabled."** sits above them;
  - nothing opens;
  - screen reader: "Contact center, Shoubra branch, dimmed. Demo listing: contact is disabled."

### 4.8 Verification
- **"Branch information last verified {d MMM yyyy}"** (`caption`, `update` icon) after the schedule.
  - It is per branch and changes with the branch.
  - The date comes from verification records (derived, ADR-001).
- **Missing date:** hidden.
- Never shown: ratings, reviews, student counts, seat counts, "Verified" badges or similar claims (FR-4).

## 5. Branch switching

**Everything that changes together** (one step; nothing may describe another branch):

| Element | Changes |
|---|---|
| Selector value / static branch row | ✔ |
| Area under the name | ✔ |
| Address line | ✔ |
| Teachers list, their prices, "See all ({n})" count (list collapses again) | ✔ |
| Weekly schedule tiles | ✔ |
| "Branch information last verified" date | ✔ |
| Contact center target (branch channels) and availability | ✔ |
| Directions target and availability | ✔ |
| Cover, name, description | — (center-level) |

**Interaction example (demo data):**

| | **Shoubra branch** | → tap "Branch" → choose **Ain Shams branch** |
|---|---|---|
| Area under name | Shoubra, Cairo | Ain Shams, Cairo |
| Address | Demo address · Shoubra, Cairo | Demo address · Ain Shams, Cairo |
| Teachers | Omar Nabil (EGP 200 / session), Mariam Adel (From EGP 200 / session), Ahmed Hossam (EGP 250 / session); "See all (3)" | Ahmed Hossam (EGP 250 / session); no "See all" |
| Weekly schedule | Sunday 6:00–8:00 PM Physics · Omar Nabil · Monday 5:00–7:00 PM English · Mariam Adel · Regular group · Tuesday 4:00–6:00 PM Math · Ahmed Hossam · Tuesday 5:00–7:00 PM Physics · Omar Nabil · Wednesday 6:00–8:00 PM English · Mariam Adel · Revision group | Saturday 2:00–4:00 PM Math · Ahmed Hossam |
| Last verified | 9 Nov 2026 | 5 Nov 2026 |
| Contact / Directions | Shoubra branch (disabled in demo) | Ain Shams branch (disabled in demo) |
| Screen reader | — | "Showing classes, teachers and schedule for Ain Shams branch" |

**Other examples:**
- Opening **Ahmed Hossam** from the Ain Shams branch opens his Teacher profile with **Ain Shams branch** selected (Saturday 2:00–4:00 PM, EGP 250 / session).
- From the Teacher profile, the location card's chevron for Omar's Shoubra location opens this screen with **Shoubra branch** selected.

## 6. Navigation and interactions

| Trigger | Result |
|---|---|
| Back / system back | Previous screen at the same scroll position |
| Bookmark (Phase 8) | Guest: sign-in prompt · signed in: save/unsave + snackbar |
| Branch selector | Branch sheet → select → §5 update |
| See all ({n}) / Show fewer | Expand / collapse the teacher list in place |
| Teacher row | Teacher profile (S07) with this branch pre-selected |
| Contact center | Production: branch contact sheet · demo: disabled |
| Directions | Production: maps app at the branch · demo: disabled |
| Pull down at top | Refresh |
| Deep link `/centers/{id}?branch={id}` | Opens with that branch selected (center QR posters later) |

## 7. States

| State | What the student sees |
|---|---|
| **Loading** | Detail bar (back + title) + skeleton cover, name, area, description, selector, two row cards; screen reader "Loading center profile"; no action bar |
| **Loaded** | §3 |
| **Empty teacher list** | §4.5 inline state; schedule shows "Schedule not available" (a branch without teachers has no slots); contact and directions stay available |
| **Empty schedule** | §4.6 inline state; teachers, verification line, contact and directions stay |
| **Missing information** | Missing cover → placeholder; description → hidden; address → address line and Directions hidden; verification date → hidden; no verified contact → note "Contact details for this branch aren't available yet."; price not verified → price line omitted on that row. Nothing is invented |
| **Unpublished / unavailable branch** | §4.4: cover, name and description stay; selector reads "Choose a branch"; generic notice card **"This branch is no longer available. Please choose another branch."** with **"Choose a branch"**; **no branch-specific information and no action bar** until the student picks a branch. The app never switches branches by itself |
| **Center not listed** | Full-page state: `domain_disabled` · **"This center is no longer listed"** · "The listing may have been removed or is being updated." · **"Back to Explore"** |
| **Error** | Full-page error: **"Something went wrong"** · "We couldn't load this center. Please try again." · **"Try again"** |
| **Offline, saved details** | Banner **"You're offline. Showing details saved on this device."**; branch switching works on saved data |
| **Offline, nothing saved** | Full-page offline state: **"You're offline"** · "Check your connection and try again." · **"Try again"** |

## 8. Responsive behavior

| Condition | Behavior |
|---|---|
| 393 / 360 dp, 100–130% | Layout as in §3, action bar sticky |
| Title "Center profile" doesn't fit | It wraps; the bar grows |
| Branch value needs more room than is left beside the label (160 dp × text scale) | The value moves below the label (T-2) |
| Row card text column < 160 dp × text scale | The photo moves above the text (Gate 0 §7.8) |
| < 380 dp or text ≥ 130% | Contact and Directions stack |
| Action bar taller than 35% of the screen | It moves to the end of the content (T-3); observed at 320 dp / 200% |
| Text ≥ 130% | Branch sheet opens full height below the status bar |
| Always | No truncation of names, areas, addresses, prices or schedule lines; targets ≥ 48 dp; content scrolls fully above the sticky bar |

## 9. Accessibility

- **Reading order:**
  1. Back;
  2. "Center profile";
  3. bookmark;
  4. cover;
  5. "{center}, heading" + "Demo";
  6. area;
  7. description;
  8. branch selector;
  9. address;
  10. "Teachers at this branch, heading", See all, rows;
  11. "Weekly schedule, heading", tiles (list);
  12. verification line;
  13. demo note;
  14. Contact center;
  15. Directions.
- **Branch change** announces "Showing classes, teachers and schedule for {branch}". The sheet is a modal dialog, and focus returns to the selector on close.
- "See all" announces its count and expanded state.
- **Row cards:** one focusable element each, label ends with "Demo listing.". **Schedule tiles** are list items.
- Disabled demo actions are announced as dimmed, with the reason. Contrast per Gate 0; nothing relies on color alone.

## 10. Data contract (for Phase 4, informational)

```
CenterProfileState
  status: loading | loaded | error(Failure) | notFound | offlineNoCache
  offlineWithCache: bool
  isDemo: bool
  name, description?, coverUrl?, coverA11y
  bookmark: hidden | notSaved | saving | saved                // hidden in M1
  branches: List<BranchOption {id, name, areaLabel}>
  requestedBranchUnavailable: bool                            // the requested branch is not among the published ones (C-5); never named
  selectedBranchId?                                           // null until the student chooses when the requested branch is unavailable
  selected: SelectedBranchData?                               // null when no branch is selected; otherwise everything that changes together (FR-1)
    areaLabel, address?
    teachers: List<TeacherRowData {id, name, subject, priceLabel?, a11y}>, teachersExpanded
    slots: List<SlotTileData {dayTime, detail}>              // Saturday first
    lastVerifiedLabel?
    actions {contact: enabled|disabled|unavailable, directions: hidden|enabled|disabled, demoNote?}
Intents: load(id, preselectedBranchId?), selectBranch(id), toggleTeachers(), openTeacher(id), toggleSaved(), contact(), directions(), retry(), refresh()
```

`selected` is computed in one place in `CenterProfileNotifier` from `ListingsRepository.centerProfile(id)`. The View only renders.

## 11. Exact English UI text

| Key | Text |
|---|---|
| `centerProfileTitle` | Center profile |
| `saveCenterA11y` / `unsaveCenterA11y` | Save {center} / Remove {center} from saved |
| `signInToSaveCentersTitle` | Sign in to save centers |
| `centerPhotoA11y` | Photo of {center} |
| `branchLabel` | Branch |
| `branchA11y` | Branch: {branch}. Double-tap to change. |
| `chooseBranchTitle` / `closeBranchOptions` | Choose a branch / Close branch options |
| `branchChangedA11y` | Showing classes, teachers and schedule for {branch} |
| `teachersAtBranchTitle` | Teachers at this branch |
| `seeAllCount` / `seeAllTeachersAtBranchA11y` | See all ({count}) / See all {count} teachers at this branch |
| `showFewer` / `showFewerTeachersA11y` | Show fewer / Show fewer teachers |
| `noTeachersAtBranchTitle` / `noTeachersAtBranchBody` | No teachers listed at this branch yet / We're adding verified teachers for this branch. |
| `weeklyScheduleTitle` | Weekly schedule |
| `slotDetail` / `slotDetailGroup` | {subject} · {teacher} / {subject} · {teacher} · {group} |
| `branchScheduleUnavailableTitle` / `Body` | Schedule not available / The schedule for this branch hasn't been confirmed yet. |
| `branchLastVerified` | Branch information last verified {date} |
| `contactCenter` / `directions` | Contact center / Directions |
| `contactCenterSheetTitle` | Contact {center} · {branch} |
| `branchContactUnavailable` | Contact details for this branch aren't available yet. |
| `contactCenterDisabledA11y` | Contact center, {branch}, dimmed. Demo listing: contact is disabled. |
| `directionsDisabledA11y` | Directions to {branch}, dimmed. Demo listing: directions are disabled. |
| `branchUnavailableNotice` | This branch is no longer available. Please choose another branch. |
| `chooseBranchAction` / `chooseBranchPlaceholder` | Choose a branch / Choose a branch |
| `branchNoneSelectedA11y` | Branch: none selected. Double-tap to choose a branch. |
| `loadingCenterA11y` | Loading center profile |
| `centerErrorBody` | We couldn't load this center. Please try again. |
| `centerNotListedTitle` / `Body` | This center is no longer listed / The listing may have been removed or is being updated. |

Shared keys (prices, Demo chip and note, offline, Try again, Back to Explore, Call, WhatsApp) are reused from S04 / S05 / S07.

## 12. Verification results (14 Nov 2026)

**Method:** the in-browser automated check in headless Chrome. It checks:
- overflow, past-edge elements and clipped text;
- content or text sticking out of buttons;
- content scrolling fully above the sticky bar;
- the branch sheet fitting on screen;
- **every branch-dependent element showing the selected branch**;
- **demo safety:** Demo chip on the center and every teacher row, Contact/Directions disabled, demo note, no call/WhatsApp/maps link.

| Run set | Renders | Failures |
|---|---|---|
| Both branches × teacher list collapsed and expanded × 3 widths × 3 text sizes | 36 | **0** |
| Branch sheet open × 9 | 9 | **0** |
| Unavailable branch: sheet open with no branch selected × 9, and after the student chooses a branch × 9 | 18 | **0** |
| Shoubra × 10 states (loading, no teachers, empty schedule, missing info, price not verified, branch unavailable, error, offline saved, offline none, center not listed) × 9 | 90 | **0** |
| Ain Shams × 4 states (no teachers, empty schedule, missing info, price not verified) × 9 | 36 | **0** |
| Without bookmark (3 sizes) | 3 | **0** |
| **Total (re-run in full after the C-5 change)** | **192** | **0** |

**Branch-switch test (`?switchtest=1`):** it selects each branch, with the teacher list collapsed and expanded, and verifies:
- the area, displayed branch and address;
- **teachers and their prices**;
- **weekly schedule**;
- last-verified date;
- **contact and Directions availability, tied to the selected branch and disabled**.

Result at 393 dp / 100% and 320 dp / 200%: **4 of 4 checks, 0 failures**.

**Self-test (`?selftest=1`):** it removes the center's Demo chip and a teacher row's Demo chip, enables Contact, adds a phone link, tags the schedule with another branch, and pushes the bar over content. **All 6 were detected.**

**No-branch-selected check (C-5):** while the requested branch is unavailable and nothing is chosen, the check fails if any area, address, teacher list, schedule, verification date or contact/directions action is present. It passes in all 9 size combinations, and a second self-test (`?state=branchgone&selftest=branch`) that injects a schedule line is **detected**.

**Bar placement observed:** sticky at every size except 320 dp / 200%, where it moves to the end of the content (T-3).

## 13. Acceptance criteria (checked at Gate 2 and by tests)

1. Layout matches §3 and the reference at 393 dp / 100%, with deviations limited to §2.
2. Switching branches updates every element in §5 in one step; a unit test asserts `selected` contains only the selected branch's data; the §5 example reproduces exactly.
3. Pre-selection follows §4.4; an unavailable branch shows the notice, selects nothing, shows no branch-specific data, and only changes when the student chooses a branch (unit test on the ViewModel + widget test).
4. Teachers: order, "See all ({n})" expand/collapse, verified-only prices, and tapping opens S07 with this branch selected.
5. Schedule: all current slots at the branch, Saturday first, group label when needed; empty state wording per §4.6.
6. Contact uses only the selected branch's verified channels; Directions only with an address. Demo: both disabled with the note, nothing opens (DS-1…DS-9).
7. All §7 states render as specified, with nothing invented.
8. All 9 width/text combinations pass the automated check; bar placement follows T-3.
9. TalkBack and VoiceOver follow §9 and announce branch changes.
10. The View has no data access or formatting (ADR-001).

## 14. Decisions for this screen (owner decisions, 14 Nov 2026)

| ID | Decision | Outcome |
|---|---|---|
| **C-1** | Show **2 teachers** (as in the reference) and **"See all ({n})" expands the list in place**, rather than opening a new screen | ✅ Approved |
| **C-2** | Teachers ordered **most recently verified first**; the profile shows all grades taught at the branch (no grade filter here) | ✅ Approved |
| **C-3** | The area under the name follows the **selected branch** | ✅ Approved |
| **C-4** | "Contact center" uses the **selected branch's verified channels**, falling back to the center's main verified channel, clearly labelled; otherwise a note | ✅ Approved |
| **C-5** | **Unavailable branch:** clear notice; the student is **asked to choose** another available branch; **no silent switch**; no contact, directions, schedule or prices of another branch are shown until the student chooses | ✅ Approved **with owner modification** (applied). **Updated 17 Nov 2026 (Step 6 review):** the notice is generic ("This branch is no longer available. Please choose another branch.") and never names the branch, so no backend endpoint exposes unlisted branches |
| **C-6** | The weekly schedule shows **every current slot** at the branch (Saturday first), with the group label when a teacher has several groups | ✅ Approved |
| **C-7** | Empty teacher list and empty schedule use inline states, worded consistently with T-4 ("Schedule not available") | ✅ Approved |

## 15. Implementation notes (Phase 4, Step 4.5, 19 Nov 2026)

Where the build is narrower than, or adds a detail to, this spec. None changes an approved decision; items marked ◆ are for the owner's review.

1. **Contact center and Directions are built (Phase 5, Steps 5.1 and 5.2, 20 Nov 2026).** A real listing's enabled **Contact center** button opens the contact sheet (design system amendment G0-16): titled **"Contact {center} · {branch}"** for the selected branch's channels and **"Contact {center}"** for the center's main channels (C-4, never naming the branch), listing **Call** then **WhatsApp** with the verified number exactly as stored. It opens even for one channel and follows the selected branch (FR-1). Call only opens the dialer; WhatsApp opens a chat with no prefilled message and reports a failure if the application is unavailable; a failed hand-off shows "Couldn't open {phone / WhatsApp / maps}. Try another option." Demo branches keep both buttons disabled and have no sheet or destination. **Directions** (Step 5.2, 20 Nov 2026) is enabled for a real in-person listing whose branch has an address **and a verification record for its own information**; it asks the maps application for **directions to that address, exactly as recorded** (the documented Google Maps directions link with `dir_action=navigate`; the maps application plans the route, the Thanawia app never reads the student's location). Without the Google Maps app the link opens the maps web page in the browser (documented fallback); if nothing can handle it, "Couldn't open maps. Try another option." is shown. An address with no verification record has no Directions button; Online locations never have one; demo listings keep Directions disabled with no destination. No coordinates or addresses are invented. **Not verified:** iOS (Apple Maps is not used; the same link opens Google Maps or the browser there, untested). Not verified: iOS behavior of the WhatsApp launch mode.
2. **Offline:** there is no cache yet, so the offline state always says nothing is saved; it never claims saved details.
3. **Bookmark** is hidden (T-1: Saved arrives in Phase 8). The detail bar has the back button and the title "Center profile" only. The title wraps at large text and the bar grows.
4. **Cover photo** is always the neutral placeholder (D6), 3:1, radius 12, described to screen readers.
5. **Back** returns to the previous page; when the profile was opened by a link with nothing behind it, back goes to Home.
6. **T-3** is decided after the first frame, from the measured height of the bar, and the bar then either stays fixed or ends the content.
7. **Branch sheet** opens at full height at large text so no branch is clipped. A branch change is announced to screen readers and collapses the teacher list to two rows.
8. **Unavailable branch (C-5):** a branch link that names a missing or unpublished branch shows the generic notice, the "Choose a branch" selector and a "Choose a branch" action. No teacher, price, schedule, address or action bar of another branch appears. Pull-to-refresh keeps the requested branch and never falls back to another one.
9. **Screen-reader order (§9):** the content is wrapped so every item is its own stop; this also required the same wrapper on the Teacher profile content (a small change to an approved screen, behavior-only).
10. **Teacher rows** show only prices from offerings at the selected branch; a group label appears only when the teacher has more than one offering at that branch.
11. **Branch information (F8) was built in Phase 5, Step 5.5 (20 Nov 2026):** see §16. The Teachers and Weekly schedule sections are unchanged. The branch change announcement is now "Showing classes, teachers and schedule for {branch}", and a branch change also folds the Available classes list.

## 16. Amendment: Available classes and opening information (F8, approved 19 Nov 2026; built in Step 5.5)

The full approved text is `F8-center-profile-extension.md`. Merged here as the amendment it describes; **there is no S09 screen.** Nothing in §1 to §15 is removed.

**Layout (§3, §4 order):** header information (name, area, description, branch selector, address, **opening information**) → Teachers at this branch (unchanged) → **Available classes** (new) → Weekly schedule (unchanged) → Branch information last verified → action bar (unchanged).

- **Opening information (F8 §3):** one information row (clock icon) beneath the address, **the text exactly as recorded**, shown **only when the branch has opening text and a verification record**; otherwise the row is absent (no placeholder). It changes with the branch. Screen reader: "Opening information: {text}". `Branch.openingInformation` is optional (blank text counts as none). **No runtime demo branch has any (F8-7)**; the row is verified with `test/` fixtures only, and the running demo correctly shows no such row on either branch.
- **Available classes (F8 §4):** one card per offering at the selected branch: teacher with "Demo", chevron, the offering's subject, grades, group (when present), every current slot (Saturday first), the verified price or "Price not available", and "Schedule and price last verified {d MMM yyyy}" (or "Last verified {date}" when the price is not verified; no line when there is no current schedule). An offering with no current slot shows "Schedule not available" and no price. Order: most recently verified teacher, then name, then group. **Three cards are shown, then "See all ({n})" / "Show fewer"** (expands in place; folds again on a branch change). Tapping a card opens the teacher on this branch. Empty state: "No classes listed at this branch yet" / "We're adding verified classes for this branch."
- **Three sections, three purposes (F8-6, §5):** Teachers = who; Available classes = what, for which grade, when and how much; Weekly schedule = what is on which day. The teacher rows and schedule tiles carry no grades, groups or prices.
- **Switching branches (F8 §6):** the opening row, the classes, the teachers, the schedule and the verified line are all built from the one selected branch. The unavailable-branch rule (C-5) shows none of them.
- **Component:** `AppOfferingCard` (design system amendment G0-17). **Strings:** `availableClassesTitle`, `seeAllClassesA11y`, `showFewerClassesA11y`, `noClassesAtBranchTitle`, `noClassesAtBranchBody`, `openingInformationA11y`, and the new wording of `branchChangedA11y`.
- **Verified by tests (Step 5.5):** the approved example (F8 §4.4) for both demo branches, nothing from the other branch after a switch in both directions, group/price/date per offering, "Price not available" and "Schedule not available", the fixture-only opening row (shown, hidden unverified, hidden blank, follows the branch), the empty state, C-5, the three-card fold and reset, the card route, the spoken labels, and the nine width and text-size combinations with both lists expanded.
