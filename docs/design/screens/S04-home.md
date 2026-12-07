# S04 · Home: screen specification (Gate 1)

| | |
|---|---|
| Status | **Approved: Gate 1** (13 Nov 2026), after the verification in §13. H-1 to H-7 approved as recommended. |
| Milestone | M1 (Home → Explore → Teacher profile → Center profile). The Books section is specified here but built in Phase 6 (decision H-3). |
| Based on | Approved design system (`docs/design/design-system.md`, Gate 0) · reference image *Thanawia teacher discovery mobile screens*, phone 2 (Home) · PRD F3, FR-1…FR-13 |
| Preview | `docs/design/preview/S04-home-preview.html` (open in a browser; width, text-size and state switches at the top) |
| Data | Fictional demo content only (approved names; neutral image placeholders, D6) |

---

## 1. Purpose

Home is the first screen after onboarding and the Home tab of the bottom navigation. It answers **"What can I find near me?"** in a few seconds:
- confirms the student's area;
- offers search and one-tap subject shortcuts;
- shows a small set of teachers and centers in that area;
- offers books and materials.

Every element leads into the discovery flow: **Home → Explore → Teacher profile → Center profile**.

**Primary user goal:** start a search or open a teacher or center in their area.
**Business goal (PRD §14):** move users into the discovery funnel (search → profile view → contact).

## 2. Reference mapping and fidelity checklist

| Reference element (phone 2) | Specification | Must match |
|---|---|---|
| Brand mark + "Thanawia" top-left | §4.1 Brand bar | ✔ position, weight, blue book mark |
| "Shoubra, Cairo" + pin + chevron top-right | §4.1 Location selector | ✔ no background, pin in blue |
| Search field "Teacher, subject, or center" | §4.3 | ✔ full width, white with subtle border (owner decision) |
| Subject tiles (Physics, Chemistry, Math, English; **plus Arabic and Biology**, decision H-8) | §4.4 | ✔ pale-blue tiles, blue outline icons, labels below |
| "Explore teachers" + "See all" | §4.5 | ✔ two photo-top cards side by side |
| "Explore centers" + "See all" | §4.6 | ✔ full-width cover card with name + branch |
| Bottom navigation Home · Explore · Saved · Profile | §4.8 | ✔ Home active (filled blue icon + blue label) |

**Deliberate deviations from the reference** (all approved in Gate 0 unless marked):
1. "Demo" chips on demo cards and a "Demo content" caption under the brand bar (D5).
2. Teacher-card prices in blue, bottom-aligned (G0-4 #1).
3. Search field white with a subtle border (G0-4 #12).
4. **New: "Books & materials" section** below centers (PRD F12; not in the reference). *Needs approval (H-3).*
5. Adaptive bottom navigation at extreme sizes (G0-8).

## 3. Layout and hierarchy (393 dp × 852 dp, 100% text)

```
┌──────────────────────────────────────────┐
│ status bar (system)                      │
├──────────────────────────────────────────┤ ─┐
│ [📖 Thanawia]          [📍 Shoubra, Cairo ⌄] │  │ Brand bar · min 56
│ Demo content                    (demo builds) │  │ caption · 4 below bar
│                                          │  │ 12
│ [🔍 Teacher, subject, or center        ] │  │ Search · 44 (hit 48)
│                                          │  │ 16
│ [⚛ Physics][⚗ Chemistry][▦ Math][📖 English] │  │ Subject tiles · 80 tall, gap 8
│                                          │  │ 24
│ Explore teachers                 See all │  │ Section header (titleLarge)
│                                          │  │ 12
│ ┌──────────────┐ ┌──────────────┐        │  │ Teacher grid · 2 cards, gap 16
│ │ photo 4:3    │ │ photo 4:3    │        │  │ equal heights, price at bottom
│ │ Omar Nabil   │ │ Mariam Adel  │        │  │
│ │ Physics      │ │ English      │        │  │
│ │ 📍 Shoubra…  │ │ 📍 Shoubra…  │        │  │
│ │ EGP 200 / s… │ │ From EGP 200 │        │  │
│ └──────────────┘ └──────────────┘        │  │ 24
│ Explore centers                  See all │  │
│ ┌──────────────────────────────────────┐ │  │ Center cover card · cover 3:1
│ │ cover 3:1                            │ │  │
│ │ Horizon Learning Center              │ │  │
│ │ 📍 Shoubra branch · 2 branches       │ │  │ 24
│ └──────────────────────────────────────┘ │  │
│ Books & materials                See all │  │ (Phase 6)
│ [book][book][bo…  → horizontal scroll    │  │ Book cards · 152 wide, gap 12
│                                          │  │ 24 bottom padding
├──────────────────────────────────────────┤ ─┘ scrolls
│  ⌂ Home   🔍 Explore   🔖 Saved   👤 Profile │ Bottom navigation (fixed) · 64 + safe area
└──────────────────────────────────────────┘
```

- **Page margin:** 16 dp left and right. Sections are separated by 24 dp; section header to content is 12 dp.
- **Scrolling:** the whole page scrolls vertically, including the brand bar and search (as in the reference). The bottom navigation stays fixed. The status-bar area stays white.
- **Visual hierarchy:**
  1. location and search (orientation);
  2. subject tiles (fastest path);
  3. teachers (main value);
  4. centers;
  5. books.

## 4. Components and content

### 4.1 Brand bar and location selector
- **Brand mark:** `Icons.menu_book_outlined` 28 dp `primary` + "Thanawia" (`brand` 22/28 ExtraBold navy). Provisional until the final logo (D2). Not tappable.
- **Location selector** (right-aligned):
  - Content: pin 20 `primary` + area label (`labelLarge` navy) + `expand_more` 20 navy. No background; hit area ≥ 48.
  - Label format: "{area}, {governorate}", e.g. "Shoubra, Cairo" or "Shoubra El Kheima, Qalyubia".
  - No area selected: label reads **"Choose area"**.
  - Tap: opens the **area picker** (bottom sheet; specified with Onboarding S03b, not in this spec). After a change:
    - all Home sections reload for the new area;
    - snackbar: **"Showing results for {area}"**.
  - Wrapping: if brand and selector don't fit on one line (small phones, large text), the selector wraps below the brand mark, left-aligned. The area name is never truncated.
- **"Demo content" caption:** demo builds only. `caption` `textSecondary`, directly under the brand bar.

### 4.2 Status bar
Dark icons on white on both platforms. Content starts below the status bar and any notch (safe area).

### 4.3 Search field (entry point, not a text box)
- Appearance per design system §7.3: white, 1-dp `borderStrong`, radius 12, 44 visible (48 hit), search icon, placeholder **"Teacher, subject, or center"**.
- **Behavior (H-4):** tapping opens the **Explore** tab with the search field focused and the keyboard open (Teachers tab selected). Home has no live text input, so search state lives in one place.
- Screen reader: "Search teachers, subjects, or centers, button".

### 4.4 Subject tiles
- Tiles per design system §7.7: 80 tall, pale blue, icon 28 `primary` above `labelMedium` navy label; Physics uses the custom atom icon.
- **Content:** one tile per subject the repository returns, in fixed curriculum order. Demo: **Physics, Chemistry, Math, English, Arabic, Biology** (Arabic and Biology added by decision H-8). This is **not** the final catalog: more Egyptian secondary-school subjects can be added as data (a subject record with an English name, curriculum order and an icon key) without changing Home. Showing only the subjects eligible for the student's grade or educational track stays deferred to D8 until the curriculum rules are confirmed.
- **Icons:** chosen by the subject's icon key (design system §5): Physics atom, Chemistry flask, Math calculator, English open book, **Arabic quill and scroll** (`history_edu`), **Biology microscope** (`biotech`). A missing or unknown key shows the neutral school icon.
- **Layout:**
  - Equal tiles (gap 8) only when every label fits on one line in an equal-width tile (≥ 84 dp); with the 8-dp side padding this is a few subjects at the widest phones.
  - Otherwise (six subjects, screens < 360 dp, or text ≥ 130%) the row **scrolls horizontally**. Tiles are min 84 dp, grow to fit their label, and keep 8-dp side padding; labels never break mid-word. A thin **scroll bar under the row** shows that more subjects are available and how far the row has scrolled; the next tile also peeks when it fits.
- **Tap:** opens **Explore → Teachers** with that subject preselected (`/explore?subject=<id>`; filter chip shown, area filter = selected area). A subject with no listings leads to Explore's empty state; **no listings are invented** to fill a subject.
- Screen reader: "Physics, button". Icons are hidden from screen readers.

### 4.5 "Explore teachers" section
- **Header:** "Explore teachers" (`titleLarge`) + **"See all"** link (accessible name "See all teachers").
- **One or two cards (H-9):** two teachers: two grid cards in one row (equal heights). **Exactly one** teacher: one **full-width list card** (the Explore list card, design system §7.8) instead of a half-empty row.
  - "See all" opens **Explore → Teachers** with the area filter = selected area.
- **Content:** grid cards per design system §7.8. **2 cards in one row** (H-1), photo 4:3, equal heights, price anchored to the bottom.
- **Which teachers (H-2):**
  - Teachers with at least one published, current offering at a branch in the selected area, for the student's grade.
  - Ordered by **most recently verified first**, then by name.
  - No ranking words ("Top", "Best", "Popular") are ever used.
- **Card content (display-ready values from the ViewModel, per ADR-001):**

| Field | Rule | Demo example |
|---|---|---|
| Photo | Teacher photo 4:3; neutral placeholder + person icon if missing | placeholder |
| Name | Full name, wraps, never truncated | Omar Nabil |
| Subject | Teacher's main subject for the student's grade (`bodyLarge` `primary`) | Physics |
| Area | Area of the matching branch, plus "· +{n} more" if the teacher also teaches in other areas | Shoubra, Cairo |
| Price | Lowest current per-session price in the selected area. "From EGP X / session" if prices differ, "EGP X / session" if all equal. "/ month" only if there are no per-session offerings | EGP 200 / session · From EGP 200 / session |
| Demo | "Demo" chip on the photo (demo listings only) | Demo |

- **Tap card:** opens **Teacher profile** (S07) with the branch in the selected area pre-selected.
- **Fewer than 2 teachers:** 1 card keeps its half width (left column); 0 teachers shows the empty state (§6.3).

### 4.6 "Explore centers" section
- **Header:** "Explore centers" + "See all" (accessible name "See all centers"). Opens **Explore → Centers** with the area filter.
- **Content:** up to **2 center cover cards** stacked, gap 12 (design system §7.9): cover 3:1 · name (`titleMedium`) · pin + branch name in the selected area · " · {n} branches" when the center has more than one branch.
- **Which centers:** centers with a published branch in the selected area; most recently verified first, then by name.
- **Tap card:** opens **Center profile** (S08) with the branch in the selected area pre-selected.
- Demo: **Horizon Learning Center**, "Shoubra branch · 2 branches", Demo chip on the cover.

### 4.7 "Books & materials" section (new component, H-3)
- **Header:** "Books & materials" + "See all" (accessible name "See all books and materials"). Opens the **Books catalog** (S11).
- **Content:** a horizontally scrolling row of up to **6 book cards**, gap 12. Cards in the row have equal heights. The next card peeks.
- **Book card (new component, built only from approved tokens):**
  - White, 1-dp `border`, radius 12, width **152 dp**. At larger text the card widens with the text size, up to the content width minus 48, so a peek always remains.
  - Cover 3:4 on top (neutral placeholder + book icon if missing), with the "Demo" chip on demo items.
  - Body padding 12:
    - title (`titleMedium`, wraps, never truncated);
    - "{subject} · {grade}" (`bodyMedium` `textSecondary`);
    - price (`price` `primary`, bottom-anchored);
    - availability: **"In stock"** (`caption`, `success`, check icon 16) or **"Out of stock"** (`caption`, `textSecondary`, no icon).
- **Which books:** published books matching the student's grade; in stock first, then most recently added.
- **Tap card:** opens **Book details** (S12).
- **If there are no books:** the whole section is **hidden** (books don't depend on area, so an empty books section adds no information).
- **Milestone 1 (H-3):** Home ships **without** this section; it is added in Phase 6 together with the catalog, so it never links to an unbuilt screen.
- Demo books (fictional titles):

| Title | Subject · grade | Price | Availability |
|---|---|---|---|
| Physics Revision Notes | Physics · Secondary 3 | EGP 120 | In stock |
| Chemistry Practice Workbook | Chemistry · Secondary 3 | EGP 95 | In stock |
| Math Exam Question Bank | Math · Secondary 2 | EGP 150 | Out of stock |

### 4.8 Bottom navigation
- Per design system §7.16: Home (selected) · Explore · Saved · Profile, a **floating** rounded bar over the content (amendment G0-11, 17 Nov 2026; the page's bottom padding lets the last item scroll above it), **adaptive** (labelled, or icon-only when labels don't fit; G0-8).
- Tapping **Home** while on Home scrolls to the top (animated; instant with reduced motion).

## 5. Navigation and interactions

| Trigger | Result |
|---|---|
| Tap location selector | Area picker sheet → on change: reload sections + snackbar "Showing results for {area}" |
| Tap search field | Explore tab, Teachers, search focused, keyboard open |
| Tap subject tile | Explore → Teachers, subject filter applied, area filter = selected area |
| Tap "See all" (teachers) | Explore → Teachers, area filter = selected area |
| Tap teacher card | Teacher profile (S07), branch in selected area pre-selected |
| Tap "See all" (centers) | Explore → Centers, area filter = selected area |
| Tap center card | Center profile (S08), branch in selected area pre-selected |
| Tap "See all" (books) / book card | Books catalog (S11) / Book details (S12), Phase 6 |
| Pull down at top | Refresh all sections (platform refresh indicator); content stays visible while refreshing |
| Tap Home tab while on Home | Scroll to top |
| System back (Android) on Home | Leaves the app (Home is the root) |

- Navigation uses route IDs (ADR-001). Opening a profile pushes it above the tab bar; back returns to Home at the same scroll position.
- **No contact actions on Home.** Demo-safety rules (§9.1) apply on profiles.

## 6. States

Sections load independently. One failed section never blanks the whole page unless everything fails.

### 6.1 Loading (first load, nothing cached)
- Brand bar, area and search render immediately; the area comes from saved preferences.
- **Subject tiles:** render immediately if subjects are cached; otherwise 4 tile skeletons.
- **Skeletons:** teachers = 2 grid-card skeletons; centers = 1 cover-card skeleton; books = 2 book-card skeletons.
  - Skeletons are `neutral` blocks shaped like the final content.
  - They pulse gently, with no pulse when reduce-motion is on.
- No full-screen spinner. Screen reader: "Loading teachers", "Loading centers".

### 6.2 Refreshing (pull to refresh)
- Content stays visible under the platform refresh indicator.
- On failure, content stays visible and a snackbar shows **"Couldn't refresh. Showing earlier results."**

### 6.3 Empty (no listings in the selected area)
Inline empty card in place of the section content: white, 1-dp `border`, radius 12, padding 20/16, centered.
- Content: a **64-dp** `neutral` circle with a 32-dp icon, title (`titleMedium`), text (`bodyMedium` `textSecondary`), action.
- This is a compact variant of the Gate 0 state view (whose circle is 96 dp), so it fits inside a section. *Design-system addition, approve with H-7.*
- The section header stays; "See all" is hidden.

| Section | Title | Text | Action |
|---|---|---|---|
| Teachers | **No teachers listed in {area} yet** | We're adding verified teachers. Try another area or explore all teachers. | **Explore all teachers** (text button) → Explore Teachers with no area filter |
| Centers | **No centers listed in {area} yet** | Try another area or explore all centers. | **Explore all centers** → Explore Centers with no area filter |
| Books | Section hidden | — | — |

If both teachers and centers are empty, one extra **"Change area"** tonal button appears under the centers card (opens the area picker).

### 6.4 No area selected
This is rare, because onboarding asks for an area.
- Location selector reads **"Choose area"**.
- Teachers and centers are replaced by one prompt card:
  - title: **"Choose your area"**;
  - text: **"Pick your area to see teachers and centers near you."**;
  - action: **"Choose area"** (primary).

### 6.5 Section error (online, request failed)
Inline error card in place of the section content: `error_outline` in an `errorSoft` circle, then a title, then **"Try again"** (tonal). Other sections are unaffected.

| Section | Title |
|---|---|
| Teachers | **Couldn't load teachers** |
| Centers | **Couldn't load centers** |
| Books | **Couldn't load books** |

### 6.6 Full-page error (every section failed)
Below the brand bar and search, the Gate 0 error state:
- title: **"Something went wrong"**;
- text: **"We couldn't load your home page. Please try again."**;
- action: **"Try again"** (primary). Subject tiles stay visible if cached.

### 6.7 Offline
- **With saved results:** content shows normally, plus an info banner under the search field:
  - ⓘ **"You're offline. Showing results saved on this device."** (navy text, `textSecondary` icon, `neutral` fill, radius 12);
  - the banner disappears when the connection returns, and the page refreshes silently.
- **Without saved results:** Gate 0 offline state below the search field:
  - title: **"You're offline"**;
  - text: **"Check your connection and try again."**;
  - action: **"Try again"**.
- Demo builds run on local data and are never offline. These states are specified for production.

## 7. Responsive behavior

Rules come from the design system (§11), applied to Home:

| Condition | Behavior |
|---|---|
| 393 dp / 360 dp, text 100% | Layout as in §3. Teacher grid: 2 columns (one teacher: one full-width list card). Subject tiles: scrolling row with scroll bar (equal tiles only when every label fits). |
| < 360 dp (e.g. 320) **or** text ≥ 130% | Teacher grid: **1 column** (cards full width, photo 4:3). Subject tiles: horizontal scroll. Book cards widen with text size. |
| Brand and area don't fit on one line | Location selector wraps below the brand mark. |
| Section title and "See all" don't fit on one line (e.g. "Books & materials" at 320 dp, 200%) | "See all" wraps below the title, left-aligned; the title wraps by word (design-system addition, H-7). |
| Bottom-navigation labels don't fit (e.g. 360 or 320 dp at 200%) | Icon-only bottom navigation with pill indicator (G0-8). |
| Any size | No horizontal page scroll, no clipped or truncated names/areas/prices, touch targets ≥ 48 dp. |
| Screens ≥ 600 dp | Content centered, max width 600. |

All 9 combinations (393 / 360 / 320 dp × 100 / 130 / 200%) are checked in the preview with the automated overflow check.

## 8. Accessibility

- **Reading order:**
  1. "Thanawia";
  2. location selector ("Area: Shoubra, Cairo. Change area, button");
  3. "Demo content";
  4. search ("Search teachers, subjects, or centers, button");
  5. subject tiles;
  6. "Explore teachers, heading", "See all teachers, button", teacher cards;
  7. "Explore centers, heading" …;
  8. "Books & materials, heading" …;
  9. bottom navigation.
- **Headings:** section titles are marked as headings so screen-reader users can jump between sections.
- **Cards:** each card is one focusable button with a combined label. Example teacher: "Omar Nabil, Physics, Shoubra, Cairo, EGP 200 per session. Demo listing." Example book: "Physics Revision Notes, Physics, Secondary 3, EGP 120, in stock. Demo item." "Per session" is spoken instead of "/ session".
- **Horizontal rows** (subjects, books) are reachable by swipe and keyboard; the peeking item signals more content.
- **Contrast** per design system §1.3. "In stock" uses `success` (5.02:1).
- **Motion:** pulse and scroll-to-top animation are disabled with reduce-motion.
- **Live regions:** "Showing results for {area}", offline banner and refresh failure are announced.

## 9. Data contract (for Phase 4, informational)

Per ADR-001, `HomeNotifier` gives the View **display-ready** values only:

```
HomeState
  areaLabel: String?                 // "Shoubra, Cairo" or null → "Choose area"
  showDemoCaption: bool
  subjects: SectionState<List<SubjectTileData>>    // label, subjectId, iconKey
  teachers: SectionState<List<TeacherCardData>>    // id, name, subject, areaLabel, priceLabel, photoUrl?, isDemo, a11yLabel
  centers:  SectionState<List<CenterCardData>>     // id, branchId, name, branchLabel, coverUrl?, isDemo, a11yLabel
  books:    SectionState<List<BookCardData>>       // hidden in M1
  offline: OfflineStatus  (online | offlineWithCache | offlineNoCache)
SectionState<T> = loading | empty | error(Failure) | data(T)
Intents: load(), refresh(), changeArea(areaId), retry(section)
```

The repositories used are `ListingsRepository` (teachers, centers), `CatalogRepository` (books) and `ProfileRepository` (area, grade). The View never formats prices or reads repositories.

## 10. Exact English UI text

All strings go through l10n (English ARB). `{…}` = placeholder.

| Key | Text |
|---|---|
| `brandName` | Thanawia |
| `homeAreaChoose` | Choose area |
| `homeAreaA11y` | Area: {area}. Change area |
| `homeAreaChanged` | Showing results for {area} |
| `demoContentCaption` | Demo content |
| `demoChip` | Demo |
| `demoListingA11y` | Demo listing. |
| `demoItemA11y` | Demo item. |
| `searchPlaceholder` | Teacher, subject, or center |
| `searchA11y` | Search teachers, subjects, or centers |
| `subjectPhysics` / `subjectChemistry` / `subjectMath` / `subjectEnglish` / `subjectArabic` / `subjectBiology` | Physics / Chemistry / Math / English / Arabic / Biology. *Implementation note:* subject names are English data from the subject repository (the Supabase table later), not ARB strings, so a new subject needs no ARB change; the `subject…` keys are not used. |
| `homeTeachersTitle` | Explore teachers |
| `homeCentersTitle` | Explore centers |
| `homeBooksTitle` | Books & materials |
| `seeAll` | See all |
| `seeAllTeachersA11y` | See all teachers |
| `seeAllCentersA11y` | See all centers |
| `seeAllBooksA11y` | See all books and materials |
| `priceSession` | EGP {amount} / session |
| `priceFromSession` | From EGP {amount} / session |
| `priceMonth` | EGP {amount} / month |
| `priceFromMonth` | From EGP {amount} / month |
| `priceBook` | EGP {amount} |
| `pricePerSessionA11y` | {amount} Egyptian pounds per session |
| `areaMore` | {area} · +{count} more |
| `centerBranchCount` | {branch} · {count} branches |
| `stockIn` | In stock |
| `stockOut` | Out of stock |
| `homeLoadingTeachersA11y` | Loading teachers |
| `homeLoadingCentersA11y` | Loading centers |
| `homeEmptyTeachersTitle` | No teachers listed in {area} yet |
| `homeEmptyTeachersBody` | We're adding verified teachers. Try another area or explore all teachers. |
| `homeEmptyTeachersAction` | Explore all teachers |
| `homeEmptyCentersTitle` | No centers listed in {area} yet |
| `homeEmptyCentersBody` | Try another area or explore all centers. |
| `homeEmptyCentersAction` | Explore all centers |
| `homeChangeArea` | Change area |
| `homeNoAreaTitle` | Choose your area |
| `homeNoAreaBody` | Pick your area to see teachers and centers near you. |
| `homeErrorTeachers` | Couldn't load teachers |
| `homeErrorCenters` | Couldn't load centers |
| `homeErrorBooks` | Couldn't load books |
| `tryAgain` | Try again |
| `errorTitle` | Something went wrong |
| `homeErrorBody` | We couldn't load your home page. Please try again. |
| `offlineBanner` | You're offline. Showing results saved on this device. |
| `offlineTitle` | You're offline |
| `offlineBody` | Check your connection and try again. |
| `refreshFailed` | Couldn't refresh. Showing earlier results. |
| `navHome` / `navExplore` / `navSaved` / `navProfile` | Home / Explore / Saved / Profile |

Numbers use Western digits and a comma for thousands ("EGP 1,250"). Prices have no decimals unless non-zero.

## 11. Acceptance criteria (checked at Gate 2 and by tests)

1. Layout, spacing and order match §3 at 393 dp / 100%, side by side with the reference; deviations are limited to §2.
2. The location selector shows the saved area; changing it reloads teachers and centers for the new area and announces "Showing results for {area}".
3. Search, subject tiles, "See all", teacher cards and center cards navigate exactly as in §5, with the correct filters and pre-selected branch.
4. Teacher cards in a row have equal heights and bottom-aligned prices; "From" appears only when prices differ.
5. No ranking or trust claims appear; every demo card shows "Demo" and the demo caption is visible in demo builds only.
6. Each section independently shows loading, empty, error and data states; the full-page error and both offline states match §6.
7. All 9 size/text combinations show no horizontal overflow, clipping or truncation of names, areas or prices; bottom navigation switches to icon-only only when labels don't fit.
8. TalkBack and VoiceOver read the order in §8, with headings and combined card labels; all targets are ≥ 48 dp.
9. All UI text matches §10 and comes from l10n.
10. The View contains no data access or formatting (ADR-001); widget tests cover each section state; a unit test covers the price-label rule.

## 12. Decisions for this screen (approved by the owner, 13 Nov 2026)

| ID | Decision | Approved as |
|---|---|---|
| **H-1** | Teachers on Home: **2 cards (one row)** as in the reference, vs 4 (two rows) | 2. Home stays short; "See all" leads to Explore |
| **H-2** | Selection and order: listings in the selected area (and grade), **most recently verified first**; no ranking words | Approve |
| **H-3** | Books section: approve the **new Book card** component; hide the section when there are no books; **add it in Phase 6** (Home in M1 ships without it) | Approve |
| **H-4** | Home search is an **entry point** that opens Explore with the keyboard up, not a separate search box | Approve |
| **H-5** | Up to **2 center cards** on Home | Approve |
| **H-6** | Brand bar and search **scroll away** with the content (as in the reference) rather than staying pinned | Approve |
| **H-7** | Two small design-system additions found while building this preview: (a) a **compact inline state card** (64-dp circle) for section-level empty and error states; (b) **section headers wrap** "See all" below the title when they don't fit | Approve. I'll add both to `design-system.md` §7.14 and §7.18 when Home is approved |
| **H-8** | **Add Arabic and Biology** to the subject tiles (owner, Step 4.2 revision, 18 Nov 2026). Not the final catalog: the data and UI take more subjects without rewriting Home. Grade- and track-specific eligibility stays deferred to D8. No demo teachers, centers, schedules or prices are added for the new subjects. Scrolling row with the original 8-dp tile padding and a visible scroll bar | ✅ Approved |
| **H-9** | **One teacher on Home** uses a full-width list card instead of half a row; two teachers keep the two-column grid (owner, Step 4.2 revision, 18 Nov 2026) | ✅ Approved |

## 13. Verification results (13 Nov 2026)

**Method:** the preview contains an automated check that runs in the browser after every layout change. I ran it in headless Chrome for every combination below. A built-in self-test (`?selftest=1`) deliberately breaks the rules to prove the check catches them.

| # | Owner requirement | What the check verifies | Result |
|---|---|---|---|
| 1 | Layout at 393, 360 and 320 dp | All rules below, at each width | ✅ Pass |
| 2 | Text at 100%, 130% and 200% | All rules below, at each text size | ✅ Pass |
| 3 | Content scrolls above the fixed bottom navigation | After scrolling to the end, the last content element's bottom edge is above the navigation's top edge | ✅ Pass |
| 4 | No text overflow or clipped buttons | No element wider than its box or past the screen edge (except the intended horizontal scrollers); no clipped text; no button whose text or icon extends outside the button; equal heights and aligned prices in teacher rows; equal book-card heights | ✅ Pass |
| 5 | Loading, empty, error and offline states | Every state was rendered and checked: default, loading, empty area, section error, full error, offline with saved results, offline without, no area | ✅ Pass |
| 6 | Demo-data restrictions | Every visible listing card has a "Demo" chip and "Demo listing." / "Demo item." in its screen-reader label; no call, WhatsApp or maps link exists anywhere on the screen | ✅ Pass |

| Run set | Renders | Failures |
|---|---|---|
| 8 states × 3 widths × 3 text sizes | 72 | **0** |
| Milestone 1 variant without Books (393@100%, 360@130%, 320@200%) | 3 | **0** |
| **Total** | **75** | **0** |
| Self-test (`?selftest=1`): Demo chip removed, phone link added, navigation pushed over content, button squeezed | 1 | **all 4 detected** (as intended) |

**Problems found and fixed during verification:**
- The "Books & materials" header and "See all" overflowed at 320 dp / 200%. "See all" now wraps below the title (H-7b).
- The first version of the button check missed text placed directly inside a button. The check now measures text too, and the self-test confirms it.

**Adaptive navigation:** labelled everywhere except 360 dp and 320 dp at 200%, where it switches to icon-only with the pill indicator, as specified (G0-8).

**Re-run:** open the preview and read the badge, or add `?w=320&ts=2&state=empty` (etc.) to the address. `?selftest=1` shows the check failing on purpose.

## Amendment, 8 Dec 2026 (owner: targeted refinement 01)

- **Location picker.** The area selector opens the two-level picker: governorates, then the areas of one, with one search over both levels in English and Arabic. It replaces the single flat list. Places, their order and their on/off state come from the database.
- **Browsing, not moving.** Choosing an area on Home changes what Home, Explore and the profiles show for the running session only. It **no longer rewrites the student's saved (residential) area**, which only sign-up, onboarding and Study preferences change. This replaces §5's "shows the saved area" and S03 §6.4's Home area picker. The picker offers "Back to your saved area" while another is shown.
- **Subjects.** The row has a "Subjects" heading with **View all** (a searchable grid, English and Arabic names: the student's subjects first, then "Other subjects"). Names, order, on/off state, icons and track lists come from the database. Which subjects are the student's follows the server's class rule: a track with a subject list takes the listed ones; a track without a list, or no track, takes all. The row is read again on pull to refresh, on opening "View all" and with the periodic reference refresh. An unknown or missing icon key shows a neutral school icon.
