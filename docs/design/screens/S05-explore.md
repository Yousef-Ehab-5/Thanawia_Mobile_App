# S05 · Explore (with S06 Filter sheet and Sort sheet): screen specification (Gate 1)

| | |
|---|---|
| Status | **Approved: Gate 1** (13 Nov 2026). Decisions E-1 to E-8 approved as recommended; refinements R-1 to R-4 in §4.10. |
| Milestone | M1 (Home → **Explore** → Teacher profile → Center profile) |
| Based on | Approved design system (Gate 0) · approved Home spec (S04) · reference image *Thanawia teacher discovery mobile screens*, phone 3 (Explore) · PRD F4, F5, FR-2, FR-5, FR-12, FR-13 |
| Covers | S05 Explore (Teachers and Centers) **and** S06 Filter sheet + Sort sheet (they only exist inside Explore) |
| Preview | `docs/design/preview/S05-explore-preview.html`. Interactive: real search, filter sheet, sort sheet, removable chips, tab switch, all states |
| Data | Fictional demo content only (approved names; neutral image placeholders, D6) |

---

## 1. Purpose

Explore is where students **find and compare** options. It answers "Which teachers or centers match what I need?" through:
- a Teachers / Centers switch;
- search;
- filters (subject, grade, area, teaching mode, price, day);
- sorting.

Every result opens a profile: **Explore → Teacher profile / Center profile**.

**Primary user goal:** narrow the list to a few suitable options and open one.
**Business goal:** search → profile view, the first step of the discovery funnel (PRD §14). Searches with zero results are measured later to find coverage gaps.

## 2. Reference mapping and fidelity checklist

| Reference element (phone 3) | Specification | Must match |
|---|---|---|
| Large title "Explore" | §4.1 | ✔ display style, top-left |
| Teachers / Centers segmented control | §4.2 | ✔ selected segment filled blue, pale-blue track |
| Search field | §4.3 | ✔ full width, white with subtle border (G0-4 #12) |
| "Filter" (pale blue, sliders icon) left · "Sort: Most relevant ⌄" right | §4.4 | ✔ |
| Teacher cards: square photo left; name, subject (blue), pin + area, laptop + mode, coin + price (blue) | §4.6 | ✔ list card (Gate 0 §7.8) |
| Bottom navigation, Explore active | §4.9 | ✔ |

**Deliberate deviations** (approved in Gate 0 unless marked):
1. "Demo" chip **inline after the name** on list cards (D5, Gate 0 §7.8), plus the "Demo content" caption.
2. **New:** a results line under the controls, e.g. "3 teachers in Shoubra · Secondary 3". It shows the active scope and is announced to screen readers *(E-1)*.
3. **New:** removable active-filter chips and "Reset" (PRD FR-5).
4. Ahmed Hossam shows "Shoubra, Cairo · +1 more" instead of the reference's "Ain Shams, Cairo". This follows the area rule: the card shows the branch inside the active area first *(see §4.6)*.
5. Mariam Adel shows "From EGP 200 / session", consistent with Home (her prices differ by branch in the demo data).

## 3. Layout and hierarchy (393 dp, 100% text)

```
┌──────────────────────────────────────────┐
│ status bar                               │
├──────────────────────────────────────────┤ ─┐
│ Explore                                  │  │ display 28/36 · 8 below status bar
│ Demo content                (demo builds) │  │ caption
│                                          │  │ 16
│ [   Teachers   |    Centers    ]         │  │ Segmented 40 (hit 48)
│                                          │  │ 12
│ [🔍 Teacher, subject, or center      ✕ ] │  │ Search 44 (hit 48)
│                                          │  │ 12
│ [⚟ Filter · 3]        [Sort: Most relevant ⌄]│  │ 40 (hit 48), wraps if needed
│ (Physics ✕) (Math ✕) (Online ✕)  Reset   │  │ chips only when filters are active
│ 2 teachers in Shoubra · Secondary 3      │  │ results line (bodyMedium, textSecondary)
│ ┌──────────────────────────────────────┐ │  │ 12
│ │ [photo 112] Omar Nabil  [Demo]       │ │  │ List cards, gap 12
│ │             Physics                  │ │  │
│ │             📍 Shoubra, Cairo         │ │  │
│ │             💻 In-person & Online     │ │  │
│ │             🪙 EGP 200 / session      │ │  │
│ └──────────────────────────────────────┘ │  │
│ … more cards (20 per page, infinite)     │  │ 24 bottom padding
├──────────────────────────────────────────┤ ─┘ scrolls
│  Home   [Explore]   Saved   Profile       │ bottom navigation (fixed)
└──────────────────────────────────────────┘
```

- **Page margin:** 16 dp. Gaps follow the 8-point grid as marked.
- **Scrolling (E-8):** title, controls and results scroll together, as on Home (H-6). Tapping the Explore tab again scrolls back to the top, where the controls are. The bottom navigation stays fixed.

## 4. Components and content

### 4.1 Title
"Explore" (`display`, navy), marked as the page heading. In demo builds, "Demo content" (`caption` `textSecondary`) sits directly below it.

### 4.2 Teachers / Centers segmented control
- Gate 0 §7.4.
- Default: **Teachers**. The last chosen tab is remembered while the app is open.
- **Switching tabs keeps** the search text and the shared filters (subject, grade, area, day). It **hides** the teacher-only filters (teaching mode, max price). They stay stored and come back when switching back to Teachers.
- **Sort when switching:** a sort option that doesn't exist on the new tab resets to "Most relevant".
- Screen reader: "Teachers, tab, 1 of 2, selected".

### 4.3 Search field (live)
- Gate 0 §7.3: white, 1-dp `borderStrong`, 2-dp `primary` when focused, search icon, clear (×) button when text is present.
- **Placeholder:**
  - Teachers: **"Teacher, subject, or center"** (reference).
  - Centers: **"Center, area, or subject"**.
  - When the hint doesn't fit (large text or small screens), it becomes **"Search"**. The full meaning stays in the screen-reader label: "Search teachers, subjects, or centers" / "Search centers, areas, or subjects".
- **Matching:**
  - Teachers tab: teacher name, subjects, and names of the centers where they teach.
  - Centers tab: center name, branch areas, subjects offered.
  - Case-insensitive; starts after **2 characters**; updates **300 ms** after typing pauses (E-5).
  - The keyboard "Search" key closes the keyboard; results are already shown.
- **Arriving from Home:** the search field is focused and the keyboard is open.
- **Clear (×):** empties the search and keeps the keyboard open. Screen-reader name: "Clear search".

### 4.4 Filter and Sort controls
- **Filter** (tonal, Gate 0 §7.5):
  - label "Filter", or **"Filter · {n}"** when n non-default filters are active;
  - screen reader: "Filter, 3 active";
  - opens the Filter sheet (§4.7).
- **Sort** (outlined):
  - label **"Sort: {option}"**; screen reader: "Sort: Most relevant. Change sort order";
  - opens the Sort sheet (§4.8).
- The row wraps (Sort below Filter) when both don't fit (Gate 0 safety net).

### 4.5 Active-filter chips and results line
- **Chips** (Gate 0 §7.6) appear only when non-default filters are active.
  - One chip per value: "Physics", "Online", "Up to EGP 250", "Sunday", "All areas", "Secondary 2".
  - Each chip has × (screen reader: "Remove filter: Physics"). **"Reset"** at the end clears all filters back to the defaults.
  - Chips wrap onto more lines.
- **Defaults are not chips (E-1).** Area and grade start from the student's profile (e.g. Shoubra, Secondary 3). They show in the **results line**, not as chips, and don't count in "Filter · n". Changing them in the sheet *does* create a chip, e.g. "All areas". Removing that chip returns to the profile default.
- **Results line:** `bodyMedium` `textSecondary`, announced politely when it changes.
  - Format: **"{n} teacher(s) in {area} · {grade}"**, e.g. "3 teachers in Shoubra · Secondary 3" or "1 center in all areas · all grades".
  - With a search: **"… matching “{query}”"**.

### 4.6 Result cards
List cards from Gate 0 §7.8, one per result, gap 12. The whole card is one tap target. The "Demo" chip sits inline after the name.

**Teacher card**

| Field | Rule | Demo example |
|---|---|---|
| Photo | 112 × 112 (88 × 88 at text ≥ 130%), radius 12; neutral placeholder if missing | placeholder |
| Name | `titleMedium`, wraps, never truncated | Omar Nabil |
| Subject | Matching subject if a subject filter or search matched one, else the main subject (`bodyLarge` `primary`) | Physics |
| Area | Area of a **matching in-person offering inside the active area** first, then "· +{n} more" for the teacher's other branch areas. If only online offerings match: a single row **"Online"** (laptop icon) replaces both the area and mode rows | Shoubra, Cairo · +1 more |
| Mode | Modes of the **matching** offerings: "In-person", "Online" or "In-person & Online" (laptop icon) | In-person & Online |
| Price | Coin icon + lowest price among the **matching** offerings. Per-session prices are preferred; if only monthly offerings match, the monthly price is shown with "/ month". "From …" when the matching prices differ (FR-2) | EGP 250 / session · EGP 900 / month |

**Center card**

| Field | Rule | Demo example |
|---|---|---|
| Photo | Center cover/logo crop 112 × 112 | placeholder |
| Name | `titleMedium` + Demo chip | Horizon Learning Center |
| Area | Branch area inside the active area first, "· +{n} more" | Shoubra, Cairo · +1 more |
| Branches | building icon + "{n} branches" (or "1 branch") | 2 branches |
| Subjects | Subjects of the **matching** offerings at branches in scope, in curriculum order; up to 3 joined by " · ", then "· +{n} more" (`bodyMedium` `textSecondary`) | Physics · Math · English |

**Tap:** Teacher profile (S07) or Center profile (S08), with the **branch inside the active area pre-selected**. If the area filter is "All areas", the first listed branch is pre-selected.

**Screen-reader label** (one per card), e.g. "Ahmed Hossam, Math, Shoubra, Cairo and 1 more, In-person and Online, 250 Egyptian pounds per session. Demo listing."

**No contact actions on Explore** (demo safety §9.1 applies on profiles).

### 4.7 Filter sheet (S06)
A modal bottom sheet (Gate 0: radius 16 top corners, `scrim`):
- drag handle;
- title **"Filters"** (`titleLarge`) + close (×, "Close filters");
- scrollable body;
- fixed footer.

**Sizing:** max height = screen − 56 dp. At text ≥ 130% it opens to full height, just below the status bar. The footer is always visible; the body scrolls.

**Behavior:**
- Changes are a **draft** until **"Show {n} teachers"** is pressed.
- The button shows the live count for the draft. If n = 0, it is disabled and reads **"No matching teachers"**.
- Close, a tap on the scrim, Android back or a swipe down **discard** the draft.
- **"Reset"** returns the draft to the defaults (profile area and grade, nothing else).
- Footer at < 380 dp or text ≥ 130%: buttons stack, with the primary button on top.

**Groups** (chip anatomy from Gate 0 §7.6, multi-select = toggle chips, single-select = radio chips):

| Group | Tabs | Type | Options (demo) | Default |
|---|---|---|---|---|
| Subject | both | multi | Physics, Chemistry, Math, English (real list per grade, D8) | none |
| Grade | both | single | All grades, Secondary 1, Secondary 2, Secondary 3 (D8) | profile grade |
| Area | both | single | All areas, Shoubra, Shoubra El Kheima, Ain Shams (D8) | profile area |
| Teaching mode | Teachers | multi | In-person, Online | none |
| Max price per session | Teachers | single | Any, EGP 150, EGP 250, EGP 350 (E-2) | Any |
| Day | both | multi | Saturday … Friday (Saturday first, P2-d) | none |

**Matching rules:**
- Values within a group are combined with **OR** (Physics or Math).
- Groups are combined with **AND**.
- A teacher matches "Day" if any current schedule slot falls on a selected day.
- Max price compares the lowest per-session price in scope.

**Accessibility:**
- The sheet is a modal dialog: focus moves to it and is kept inside it, and returns to the Filter button on close.
- Groups are labelled; chips announce "selected" / "not selected".
- Single-select groups behave as radio groups.

### 4.8 Sort sheet
- Modal bottom sheet, title **"Sort by"**, a list of options (min 52 dp each, divider between).
- The selected option shows a check icon in `primary` and is announced as checked.
- Tapping an option applies it and closes the sheet.

| Teachers | Centers |
|---|---|
| **Most relevant** (default) | **Most relevant** (default) |
| Price: low to high | Recently verified |
| Price: high to low | Name (A–Z) |
| Recently verified | |
| Name (A–Z) | |

- **"Most relevant":** with a search, names that start with the query come first; then **most recently verified first**; then by name. Without a search: recently verified, then name.
- **No ranking options (E-3):** no "Top rated", "Popular" or "Nearest". There are no ratings, and no location permission in V1.

### 4.9 Bottom navigation
Gate 0 §7.16, Explore selected, adaptive (G0-8). Tapping Explore while on Explore scrolls to the top.

### 4.10 Refinements made at finalization (R-1 to R-4)

These rules make the approved price filter (E-2), center filters (E-4) and search (E-5) precise. Data model reference: offerings (ADR-001, PRD §11).

**Matching is done per offering.** A teacher or center matches only if **at least one of its offerings in scope satisfies every active filter group at the same time**. Example: "Physics" + "Saturday" finds a Physics class on Saturday, never a Physics class on Monday plus a Math class on Saturday.

| ID | Area | Rule |
|---|---|---|
| **R-1** | **Price filtering** | "Max price per session" compares **per-session** offering prices only (≤ the chosen amount). Offerings priced **per month are excluded** while a max price is set. The sheet says so under the group: *"Applies to per-session prices. Classes priced per month are hidden while a max price is set."* Card prices are computed from the **matching** offerings only, so a filtered card never shows a price the filter excluded. Sorting by price uses the same matching price. |
| **R-2** | **Center filters on branch offerings** | On the Centers tab, Subject, Grade and Day are evaluated on the **offerings at the center's branches inside the active area**, never center-wide. A center appears for "Physics · Saturday · Shoubra" only if its **Shoubra branch** runs a Physics class on Saturday (PRD FR-1). The card's subject line lists only the subjects matching in scope. |
| **R-3** | **Search** | Text is trimmed, repeated spaces collapse, and matching ignores case. Search starts at 2 characters, 300 ms after typing pauses. **Teachers tab** matches teacher name, offering subjects, the names of centers where they teach, and branch areas. **Centers tab** matches center name, branch areas and offering subjects. Search combines with filters (AND), keeps its text when switching tabs, and never matches ratings or other data the app doesn't have. |
| **R-4** | **Online offerings and area** | Online offerings are not tied to a place, so they **count in every area** (the area filter applies to in-person offerings). A teacher matching only through online offerings shows **"Online"** instead of an area. Choosing teaching mode "In-person" excludes them. The "empty area" state appears only when neither in-person nor online offerings exist for the area and grade. |

## 5. Navigation and interactions

| Trigger | Result |
|---|---|
| Arrive from Home search | Teachers tab, search focused, keyboard open |
| Arrive from a Home subject tile | Teachers tab, chip "{Subject}" active, area = profile area |
| Arrive from Home "See all" | Teachers or Centers tab, area = profile area, no extra filters |
| Arrive from the Explore tab | Last state of Explore is kept (tab, search, filters, sort, scroll position) |
| Tap segment | Switch tab (rules in §4.2) |
| Type in search | Live results (§4.3) |
| Tap Filter / Sort | Open the sheet |
| Tap × on a chip / "Reset" | Remove that filter / restore defaults; results update immediately |
| Tap a card | Teacher profile (S07) / Center profile (S08) with branch pre-selected; back returns to the same scroll position |
| Scroll near the end | Next page (20 results) loads automatically (E-6) |
| Pull down at top | Refresh results |
| Tap Explore tab while on Explore | Scroll to top |

## 6. States

| State | Trigger | What the student sees |
|---|---|---|
| **Loading** | First load, or after changing tab, search, filters or sort | Controls stay usable; results line becomes a skeleton bar; **4 skeleton list cards**. Screen reader: "Loading teachers" |
| **Results** | ≥ 1 result | Results line + cards |
| **Loading more** | Scrolled to the end and more exist | 1 skeleton card at the end of the list |
| **Load-more error** | Next page failed | Row at the end: "Couldn't load more results." + **"Try again"** (text button); earlier results stay |
| **No results (search)** | Search ≥ 2 characters, 0 matches, listings exist in scope | Inline state card: `search_off` · **"No results for “{query}”"** · "Check the spelling or try a different subject." · **"Clear search"** |
| **No results (filters)** | 0 matches because of filters | `filter_alt_off` · **"No teachers match your filters"** · "Try removing a filter." · **"Clear filters"** |
| **Empty area** | No listings at all for the area and grade | `person_search` / `apartment` · **"No teachers listed in {area} yet"** · "We're adding verified listings. Try another area." · **"Show all areas"** (sets area = All) |
| **Error** | Request failed, online | Error inline card: **"Couldn't load teachers"** · "Something went wrong. Please try again." · **"Try again"**; results line hidden |
| **Offline, saved results** | No connection, cached results exist | Info banner under the controls: **"You're offline. Showing results saved on this device."** Search and filters apply to saved results only |
| **Offline, nothing saved** | No connection, no cache | Inline state: `wifi_off` · **"You're offline"** · "Check your connection and try again." · **"Try again"** |
| **Refreshing** | Pull to refresh | Results stay visible under the refresh indicator; on failure, snackbar **"Couldn't refresh. Showing earlier results."** |

Centers use the same states with "center(s)" wording. All state cards use the approved inline state card (H-7).

## 7. Responsive behavior

| Condition | Behavior |
|---|---|
| 393 / 360 dp, 100% | Layout as in §3 |
| Text column of a list card < 160 dp × text scale | Photo moves above the text (Gate 0 §7.8) |
| Text ≥ 130% | List photos 88 × 88; filter sheet opens full height; sheet footer buttons stack |
| < 380 dp | Sheet footer buttons stack |
| Filter and Sort don't fit on one row | Sort wraps below Filter |
| Segments don't fit | Segments wrap onto two lines (Gate 0 safety net) |
| Search hint doesn't fit | Hint becomes "Search" (accessible name unchanged) |
| Bottom-navigation labels don't fit (360 / 320 dp at 200%) | Icon-only navigation (G0-8) |
| Always | No horizontal page scroll, no clipped or truncated names, areas or prices, targets ≥ 48 dp, content scrolls fully above the bottom navigation |

## 8. Accessibility

- **Reading order:**
  1. "Explore, heading";
  2. "Demo content";
  3. tabs;
  4. search;
  5. Filter;
  6. Sort;
  7. active chips and "Reset";
  8. results line;
  9. cards;
  10. bottom navigation.
- The **results line is a polite live region**, so each change in search or filters announces "2 teachers in Shoubra · Secondary 3".
- **Sheets are modal dialogs** with labelled groups. Escape, Android back and close all dismiss them, and focus returns to the button that opened the sheet.
- **Cards:** one focusable element each, with a combined label ending in "Demo listing." for demo data.
- **Focus ring:** 2-dp `primary` (Gate 0 §8). Contrast as in Gate 0 §1.3; no information is conveyed by color alone (selected chips also show a check icon).

## 9. Data contract (for Phase 4, informational)

Per ADR-001, `ExploreNotifier` gives the View display-ready values:

```
ExploreState
  tab: teachers | centers
  query: String
  filters: ExploreFilters {subjects, grade, area, modes, maxPricePiasters?, days}
  defaults: {area, grade}                       // from ProfileRepository
  sort: SortOption
  placeholder / searchA11yLabel: String
  filterButtonLabel: "Filter" | "Filter · 3"
  chips: List<ChipData {label, a11yLabel, removeIntent}>
  resultsLine: String
  results: PagedState<List<TeacherListCardData | CenterListCardData>>
           // loading | empty(kind: noResultsSearch | noResultsFilters | emptyArea) | error(Failure) | data(items, hasMore, loadingMore, moreError)
  offline: online | offlineWithCache | offlineNoCache
Intents: setTab, setQuery, openFilters, applyFilters(draft), removeChip, resetFilters, setSort, loadMore, retry, refresh
Filter sheet draft: FilterDraftNotifier (autoDispose) with live count → "Show {n} teachers"
```

`ListingsRepository.searchTeachers` / `searchCenters` take query, filters, sort and page (20). In Phase 7 this becomes one Supabase search query/RPC. The View never formats prices or reads repositories.

## 10. Exact English UI text

| Key | Text |
|---|---|
| `exploreTitle` | Explore |
| `tabTeachers` / `tabCenters` | Teachers / Centers |
| `searchPlaceholderTeachers` | Teacher, subject, or center |
| `searchPlaceholderCenters` | Center, area, or subject |
| `searchPlaceholderShort` | Search |
| `searchA11yTeachers` | Search teachers, subjects, or centers |
| `searchA11yCenters` | Search centers, areas, or subjects |
| `clearSearch` | Clear search |
| `filter` | Filter |
| `filterCount` | Filter · {count} |
| `filterCountA11y` | Filter, {count} active |
| `sortLabel` | Sort: {option} |
| `sortA11y` | Sort: {option}. Change sort order |
| `removeFilterA11y` | Remove filter: {label} |
| `reset` | Reset |
| `resultsTeachers` | {count, plural, =1{1 teacher} other{{count} teachers}} in {area} · {grade} |
| `resultsCenters` | {count, plural, =1{1 center} other{{count} centers}} in {area} · {grade} |
| `resultsMatching` | {results} matching “{query}” |
| `allAreas` / `allAreasLower` | All areas / all areas |
| `allGrades` / `allGradesLower` | All grades / all grades |
| `maxPriceChip` | Up to EGP {amount} |
| `modeInPerson` / `modeOnline` / `modeBoth` | In-person / Online / In-person & Online |
| `branchCount` | {count, plural, =1{1 branch} other{{count} branches}} |
| `moreAreas` | {area} · +{count} more |
| `moreSubjects` | {subjects} · +{count} more |
| `filtersTitle` | Filters |
| `closeFilters` | Close filters |
| `filterGroupSubject` / `Grade` / `Area` / `Mode` / `MaxPrice` / `Day` | Subject / Grade / Area / Teaching mode / Max price per session / Day |
| `priceAny` | Any |
| `showResultsTeachers` | Show {count, plural, =1{1 teacher} other{{count} teachers}} |
| `showResultsCenters` | Show {count, plural, =1{1 center} other{{count} centers}} |
| `noMatchingTeachers` / `noMatchingCenters` | No matching teachers / No matching centers |
| `sortTitle` | Sort by |
| `closeSort` | Close sort options |
| `sortRelevant` / `sortPriceAsc` / `sortPriceDesc` / `sortVerified` / `sortName` | Most relevant / Price: low to high / Price: high to low / Recently verified / Name (A–Z) |
| `loadingTeachersA11y` / `loadingCentersA11y` | Loading teachers / Loading centers |
| `noResultsSearchTitle` | No results for “{query}” |
| `noResultsSearchBody` | Check the spelling or try a different subject. |
| `noResultsFiltersTitleTeachers` / `Centers` | No teachers match your filters / No centers match your filters |
| `noResultsFiltersBody` | Try removing a filter. |
| `clearFilters` | Clear filters |
| `emptyAreaTitleTeachers` / `Centers` | No teachers listed in {area} yet / No centers listed in {area} yet |
| `emptyAreaBody` | We're adding verified listings. Try another area. |
| `showAllAreas` | Show all areas |
| `errorLoadTeachers` / `errorLoadCenters` | Couldn't load teachers / Couldn't load centers |
| `errorBodyGeneric` | Something went wrong. Please try again. |
| `loadMoreError` | Couldn't load more results. |
| `tryAgain` | Try again |
| `offlineBanner` / `offlineTitle` / `offlineBody` | (same as Home) |
| `refreshFailed` | Couldn't refresh. Showing earlier results. |

Shared keys (prices, Demo chip, navigation) are reused from Home §10.

## 11. Acceptance criteria (checked at Gate 2 and by tests)

1. Layout matches §3 and the reference at 393 dp / 100%, with deviations limited to §2.
2. Typing ≥ 2 characters updates results after 300 ms; clear (×) restores the full list; searching works on both tabs with the right placeholder.
3. Filter sheet: draft count updates live; "Show {n}" applies; close and scrim discard; "Reset" restores the profile defaults; teacher-only groups are hidden on Centers.
4. Chips show exactly the non-default filters. Removing one updates results, the count and "Filter · n". Defaults appear only in the results line.
5. Sort options per tab match §4.8; no rating, popularity or distance sort exists.
6. Cards follow §4.6, including the area-first rule, "From" prices and the "Demo" chip. Each card opens the right profile with the right branch pre-selected.
7. Every state in §6 renders as specified for both tabs.
8. All 9 width/text combinations pass: no overflow, clipping or truncation; content scrolls above the navigation; sheets fit and scroll.
9. Screen readers announce the results line on change; sheets are modal; focus returns to the opening button.
10. The View contains no data access or formatting (ADR-001). Unit tests cover filter matching (OR within group, AND across groups), sorting, results-line text and chip derivation. Widget tests cover every state and both sheets.

## 12. Decisions for this screen (approved by the owner, 13 Nov 2026)

| ID | Decision | Approved as |
|---|---|---|
| **E-1** | Profile area and grade are the **default scope**, shown in the results line (not as chips, not counted in "Filter · n"); changing them creates a removable chip | Approve |
| **E-2** | Price filter as **max price per session** chips (Any / 150 / 250 / 350) instead of a range slider (no new component) | Approve |
| **E-3** | Sort options as in §4.8, with **no ratings, popularity or distance** | Approve |
| **E-4** | Centers tab uses Subject, Grade, Area and Day filters (no mode or price) | Approve |
| **E-5** | Live search from 2 characters with a 300 ms pause; Centers placeholder "Center, area, or subject"; short hint "Search" when the full hint doesn't fit | Approve |
| **E-6** | Infinite scroll, 20 results per page | Approve |
| **E-7** | Filter sheet (S06) and Sort sheet are specified here as part of Explore | Approve |
| **E-8** | Title and controls scroll away with results (consistent with Home); re-tap the Explore tab to return to the top | Approve |

All eight are ✅ approved. The finalization refinements R-1 to R-4 (§4.10) make E-2, E-4 and E-5 precise.

## 13. Verification results (13 Nov 2026)

**Method:** the same in-browser automated check as Home, run in headless Chrome. It checks:
- horizontal overflow, past-edge elements and clipped text;
- content or text sticking out of any button;
- content scrolling fully above the fixed bottom navigation;
- sheets fitting on screen;
- search hint fitting its field;
- every visible listing card having a "Demo" chip and "Demo listing." in its label;
- no call, WhatsApp or maps link anywhere.

| Run set | Renders | Failures |
|---|---|---|
| Teachers and Centers tabs × 10 states (default, filtered, loading, no results, empty area, error, loading more, load-more error, offline saved, offline none) × 3 widths × 3 text sizes, **re-run after R-1 to R-4** | 180 | **0** |
| Filter sheet and Sort sheet × both tabs × 3 widths × 3 text sizes | 36 | **0** |
| Re-check after the single-"Online"-row card change (default + filtered × 9 combinations) | 18 | **0** |
| **Total** | **234** | **0** |
| Self-test (`?selftest=1`): Demo chip removed, phone link added, navigation pushed over content, Sort button squeezed | 1 | **all 4 detected** (as intended) |

**Problems found and fixed during verification:**
- At 320 dp / 200% the search hint was cut off. It now switches to "Search", and the check verifies the hint fits.
- The filter sheet was cramped at large text. It now opens full height, below the status bar.
- Close buttons showed the browser's default focus ring. They now use the design system's 2-dp blue ring.

**Behaviour samples (393 dp, 100%):**
- Default: "3 teachers in Shoubra · Secondary 3".
- Filtered (Physics + Math, Online): "2 teachers …"; the cards read "Omar Nabil, Physics, Online, 200 Egyptian pounds per session" and "Ahmed Hossam, Math, Online, 900 Egyptian pounds per month" (R-1, R-4).
- Centers: "1 center in Shoubra · Secondary 3", subjects "Physics · Math · English" (R-2).

**Known limit at the extreme (320 dp, 200%):** the filter sheet's scrollable area is small (about two groups visible at once). It works and nothing is clipped. I recommend accepting it; the alternative would be a full-screen filter page for large text.

## 14. Implementation notes (Phase 4, Step 4.3, 18 Nov 2026)

How the approved specification was built, and the few places where it needed an interpretation. Nothing here adds a feature; items marked **owner** are for the owner to confirm at the visual review.

| # | Note |
|---|---|
| 1 | **Offline with saved results is not built** (§6). Nothing is cached on the device yet, so the screen never says "Showing results saved on this device". Offline always shows "You're offline · Check your connection and try again." (the "nothing saved" state). The saved-results banner waits for a real cache. **Owner** |
| 2 | **Links start a fresh search** (§5). A link from Home resets filters, search text and sort to the student's defaults, then applies what it names (`tab`, `subject`, `area=all`, `focus=search`). Explore then clears the link from its address, so the same link can be opened again later and the Explore tab keeps its last state. Unknown subjects and unknown values are ignored. **Owner** |
| 3 | The defaults follow the student: if the area or grade on Home changes while Explore still uses the old one, Explore follows. An area or grade the student chose in Explore is kept. |
| 4 | Active-filter chips and the Area group of the filter sheet use the area's name ("Ain Shams"); the Home picker keeps "Ain Shams, Cairo". |
| 5 | The filter sheet's primary button reads **"Counting…"** (disabled) while the live count loads and **"Show results"** if the count could not be loaded; otherwise "Show {n} teachers", or "No matching teachers" (disabled) at 0, as specified. |
| 6 | The clear (×) button applies after the same 300 ms pause as typing; "Clear search" in the no-results state applies at once. |
| 7 | The results line is shown only while results are showing; the empty, error and offline cards explain themselves (§6 "results line hidden"). |
| 8 | After a failed "load more", nothing loads by itself again; only "Try again" asks once more. |
| 9 | Teachers with online classes count in every area (R-4), so with the demo data the "No teachers listed in {area} yet" state only appears when no online listing exists either; it is visible on the Centers tab (e.g. Shoubra El Kheima). |
| 10 | The search field's screen-reader name is the specified label followed by the field's hint. |

## Amendment, 8 Dec 2026 (owner: targeted refinement 01)

The Area filter is one field that opens the two-level location picker with "All areas" above the governorates; the chips for eight areas or fewer are gone. A filter choice never changes the saved area.

The Subject filter lists the student's subjects while the grade filter is the student's own (same rule as Home), with "Show all subjects" for the rest; a chosen subject is always listed. With exactly one subject and no other narrowing, an empty result says whether nobody teaches it yet ("No {subject} teachers yet") or it is only taught in other areas ("Show all areas").
