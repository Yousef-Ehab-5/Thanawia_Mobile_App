# Reference analysis: UI mock-ups

| | |
|---|---|
| Status | Approved with Gate 0 (13 Nov 2026) |
| Sources | `docs/documents/Thanawia teacher discovery mobile screens (1).png` (Sign in, Home, Explore, Teacher profile) · `docs/documents/Horizon Learning Center Profile.png` (Center profile) |
| Purpose | Break the references down into measurable decisions, so the design system (`design-system.md`) reproduces them closely and consistently. |

## 1. Method

- **Units.** Values are in **dp** (Flutter logical pixels; same as iOS points).
  - In the four-phone image, each screen is 392 px wide, so **1 px ≈ 1 dp** (393-dp-wide phone).
  - In the center-profile image, the screen is 668 px wide, so **1.70 px ≈ 1 dp**.
- **How measured.** I decoded the PNGs and sampled pixel colors along rows and columns, fitted circles to corner curves, and checked zoomed crops by eye. Source files were only read, never modified.
- **Accuracy.** The mock-ups are concept renders: edges are soft and the same element varies by ±2 dp between screens. Every measurement is **snapped to the 8-point grid** (4-dp half-steps for small details) and recorded below as *measured → proposed*.
- **Content.** All names, photos and prices in the references are fictional demo content (the images say "Concept • Demo content").

## 2. Global observations

| Aspect | Observation | Proposed rule |
|---|---|---|
| Overall style | Flat, airy, white surfaces; thin light borders; very little shadow; strong navy headings; one blue accent. | Flat surfaces with 1-dp borders; no card shadows. |
| Side margins | Home, Explore, Profile ≈ 16–17 dp. Sign in ≈ 24–26 dp. Center cover photo ≈ 11 dp. | **16 dp** on content screens; **24 dp** on auth screens; covers follow the 16-dp margin too. |
| Corner radii | Fitted radii cluster at **10–13 dp**: buttons 11–13, inputs/search 11, card photos 13, hero photo 13, center cover 14, branch selector 10, schedule tiles 10, center buttons 11. | **12 dp** standard radius everywhere. 8 dp for inner/small elements; 16 dp only for sheets/dialogs. |
| Section rhythm | ≈ 24 dp between sections; ≈ 12 dp from a section title to its content; ≈ 8 dp between subject tiles; ≈ 12 dp between list cards; ≈ 16 dp between the two Home teacher cards. | Spacing tokens 8 / 12 / 16 / 24. |
| Typeface | Heavy geometric sans for headings (very bold), regular weight for body. | **Inter**: ExtraBold 800 for display, Bold 700 for titles and names, Regular 400 for body. |
| Icons | Thin outline icons (≈ 1.5–2 dp stroke), mostly navy/gray, blue for price and subject tiles. | Flutter's built-in outlined Material icons (approved P2-c); mapping in design-system §7. |
| Platform frame | Drawn on an iPhone (status bar, Dynamic Island, home indicator). | Android and iOS keep their native status bar, safe areas and back behavior; everything inside follows the references. |

## 3. Colors: measured vs approved

Measured colors are slightly shifted by image compression and anti-aliasing. They are consistent with the approved palette, so **the approved hex values are used as-is**.

| Element | Measured (approx.) | Approved token |
|---|---|---|
| Primary button, active toggle, links, prices | #1C66F6 / #075CE9 | `primary` #2563EB |
| Headings, names, body | very dark navy (#142B4A-like, darkened by anti-aliasing) | `navy` #142B4A |
| Subject tiles, Filter button, price banner, branch label, schedule icon boxes | #EEF4FD / #F1F7FE | `primarySoft` #EFF6FF |
| Search-bar fill | #F8FAFC | `surface` #FFFFFF with `borderStrong` border (owner decision, §6 #12) |
| Text-field fill (Sign in) | #F9FAFB–#FFFFFF | `surface` #FFFFFF |
| Borders (cards, inputs, dividers) | #D4D9E3–#DDE4EA (anti-aliased) | `border` #E2E8F0 |
| Secondary text (meta rows, placeholders) | gray-blue | `textSecondary` #64748B |

## 4. Screen-by-screen breakdown

### 4.1 Sign in (image 1, phone 1)
| Element | Measured | Proposed |
|---|---|---|
| Brand row | Book-outline icon (blue) + "Thanawia" wordmark, ≈ 22 dp ExtraBold navy | Brand mark component; 22/28 ExtraBold |
| Hero illustration | Full-bleed-width blue/navy illustration of a student and school, ≈ 180 dp tall | Illustration asset (to be provided/approved later); placeholder until then |
| Headline | "Find your next great teacher." ≈ 28 dp ExtraBold, 2 lines | `display` 28/36 w800 |
| Supporting line | ≈ 16 dp regular, secondary-ish navy | `bodyLarge` |
| "Welcome back" | ≈ 20 dp Bold | `titleLarge` 20/28 w700 |
| Field label ("Email") | ≈ 16 dp SemiBold, above field | Field label 16/24 w600 |
| Text field | Height **44–46**, radius **11**, 1-dp light border, leading outline icon, placeholder secondary | Height **48**, radius 12; see §5 for border contrast |
| Password field | Trailing eye icon | Visibility toggle (48-dp tap target) |
| "Forgot password?" | Blue, right-aligned, ≈ 16 dp Medium | Text button |
| Primary button | Height **≈ 47–48**, radius **13**, full width, "Log in" ≈ 18 dp Bold white | Height **48**, radius 12, label 18/24 w700 |
| Footer | "New to Thanawia? **Create an account**" (link blue) | Body + text link |

### 4.2 Home (image 1, phone 2)
| Element | Measured | Proposed |
|---|---|---|
| Top bar | Brand mark left. **Location selector** right: pin icon + "Shoubra, Cairo" + chevron, no background (text control, not a filled pill). | Location selector: 16/24 w500 navy, 48-dp tap area |
| Search bar | Height **≈ 40**, radius **11**, fill #F8FAFC, 1-dp border, search icon, placeholder "Teacher, subject, or center" | Visible height **44** (hit area 48), radius 12, white fill + subtle `borderStrong` border, 2-dp focus border |
| Subject tiles | 4 across, **≈ 84 × 75**, gap **8**, radius ≈ 12, pale-blue fill, blue outline icon ≈ 28, label ≈ 14 SemiBold navy | Tile 80 tall, flexible width, gap 8, radius 12, icon 28, `labelMedium` |
| Section header | "Explore teachers" ≈ 20 Bold navy + "See all" ≈ 16 Medium blue | `titleLarge` + text link `labelLarge` |
| Teacher grid card | 2 across, **≈ 172 × 245**, gap ≈ 16; photo on top **4:3** with rounded top corners (≈ 13); body: name 18 Bold, subject 16 blue, pin + area 14 secondary, price "EGP 200 / session" 16 Bold **navy (no icon)** | Grid card, photo 4:3, padding 12, radius 12 |
| Center card | Full width; cover photo with rounded top; name ≈ 17 Bold; pin + "Shoubra branch" 14 | Center cover card, photo 3:1 (only ~91 dp visible above the tab bar in the mock), name `titleMedium` |
| Bottom navigation | 4 items; active = **filled** blue icon + blue label; inactive = outline icon + navy/gray label; ≈ 12 dp labels | Tab bar 64 dp + system inset; `caption` labels |

### 4.3 Explore (image 1, phone 3)
| Element | Measured | Proposed |
|---|---|---|
| Screen title | "Explore" ≈ 26–28 ExtraBold | `display` |
| Teachers / Centers toggle | Height **≈ 38–40**, track pale blue, selected segment filled blue with white SemiBold label, radius ≈ 10–12 | Segmented toggle 40 tall (48 hit), radius 12 (inner 10) |
| Search bar | Same as Home (≈ 40, radius 11) | Same component |
| Filter button | Height **≈ 36**, pale-blue fill, tune icon + "Filter" ≈ 16 SemiBold navy, radius ≈ 12 | Height 40 (48 hit), radius 12 |
| Sort control | Height ≈ 36, white with border, "Sort: Most relevant" + chevron | Same height; outlined |
| Teacher list card | Card ≈ 138 tall, radius ≈ 16 visually, border; **photo left ≈ 110 × 116**, radius ≈ 12; name 18 Bold; subject 16 blue; rows with icons: pin + area, laptop + mode (14 secondary); **price row: blue coin icon + "EGP 200 / session" 16 Bold blue** | Photo 112 × 112, card padding 12, radius 12, gap between cards 12 |

### 4.4 Teacher profile (image 1, phone 4)
| Element | Measured | Proposed |
|---|---|---|
| Top bar | Back arrow left, bookmark right, **no title** | Transparent top bar, two 48-dp icon buttons |
| Hero photo | ≈ 365 × 177 (≈ **2:1**), radius ≈ 13, within margins | Hero 2:1, radius 12 |
| Name | "Omar Nabil" ≈ 28 ExtraBold | `display` |
| Subtitle | "**Physics** • Secondary school": subject in blue, grade text in navy | Subject (blue) • grades (navy); exact grade wording in Gate 1 |
| Section headings | "About", "Teaching locations", "Schedule" ≈ 18–20 Bold | `titleLarge` (20) for consistency with Home and Center |
| About text | ≈ 16 regular navy, ~3 lines | `bodyLarge` |
| Teaching location card | ≈ 62 tall, radius ≈ 12, border; institution icon; center name 17 Bold; pin + branch 14; chevron | Location card 64 tall min |
| Schedule | Grouped bordered list, rows ≈ 36 tall with divider; calendar icon + "Sunday · 6:00–8:00 PM" ≈ 15 | Compact schedule rows 44 tall |
| Price banner | ≈ 45 tall, pale-blue fill, radius 12; coin icon + "EGP 200 / session" ≈ 18 Bold blue | Banner 48 tall, `price` large |
| Primary CTA | Full width, fixed at bottom, ≈ 47 tall, radius 11, chat icon + "Contact teacher" 18 Bold | Sticky action bar, button 48 |

### 4.5 Center profile (image 2)
| Element | Measured | Proposed |
|---|---|---|
| Top bar | Back arrow, **title "Center profile"** ≈ 22–24 ExtraBold, bookmark | Title kept (owner decision): "Center profile", 22/28 ExtraBold navy, wraps at large text (inconsistency #3) |
| Cover photo | ≈ 372 × 121 (≈ **3:1**), radius ≈ 14, margin ≈ 11 | Cover 3:1, radius 12, margin 16 |
| Name | ≈ 26 ExtraBold | `display` |
| Area | pin + "Shoubra, Cairo" ≈ 16 | Info row `bodyLarge` |
| Description | ≈ 16 regular, 2 lines | `bodyLarge` |
| Branch selector | ≈ 34 tall; left segment "Branch" (pale-blue fill, SemiBold) ≈ 110 wide; right "Shoubra branch" + chevron; 1-dp border; radius ≈ 10 | Height 48, radius 12, label segment `primarySoft` |
| "Teachers at this branch" + "See all" | ≈ 20 Bold + link | Section header |
| Teacher row card | ≈ 80 tall; photo ≈ 93 × 69 (≈ 4:3) radius 8; name 18 Bold; subject 16 blue; coin + price 16 Bold blue; chevron | Row card: thumb 88 × 64, padding 8, height 80 |
| "Weekly schedule" | Section header | — |
| Schedule tile | ≈ 51 tall, border, radius 10; **pale-blue icon box ≈ 47 × 38** with calendar icon; line 1 "**Sun** · 6:00–8:00 PM" ≈ 18 Bold; line 2 "Physics · Omar Nabil" ≈ 15 secondary | Detailed schedule tile: icon box 40 × 40 radius 8, min height 64 |
| Actions | Side by side: "Contact center" (filled, chat icon) ≈ 216 wide and "Directions" (outlined blue, navigation arrow) ≈ 140 wide; height ≈ 42; gap ≈ 8–10 | Sticky action bar: primary (flex 3) + outlined (flex 2), height 48, gap 12 |

## 5. Accessibility findings

| Check | Result | Consequence |
|---|---|---|
| Navy #142B4A on white / #F8FAFC / #EFF6FF | 14.25 / 13.62 / 13.09 | ✅ All text uses |
| Secondary #64748B on white / #F8FAFC | 4.76 / 4.55 | ✅ Body and meta text |
| Secondary #64748B on pale blue #EFF6FF | **4.37** | ❌ Rule: no secondary-gray text on pale blue (use navy) |
| Primary #2563EB on white / #F8FAFC / #EFF6FF | 5.17 / 4.94 / 4.75 | ✅ Links, subject labels, prices, price banner |
| White on primary #2563EB | 5.17 | ✅ Button labels |
| Error #DC2626 / Success #15803D / Warning #B45309 on white | 4.83 / 5.02 / 5.02 | ✅ |
| Error #DC2626 on light red #FEF2F2 | **4.41** | ❌ Rule: message banners use navy text plus a colored icon and border |
| Border #E2E8F0 on white | **1.23** | ⚠️ Fine for decorative card borders and dividers. Text inputs need extra identification (see design-system §3, decision G0-1). |
| Touch targets | Search 40, Filter/Sort 36, toggle 38, center buttons 42 | ⚠️ Visual sizes kept close to the reference, but **every tap area is ≥ 48 dp** |
| Small phones (320 dp) | 4 subject tiles would be ≈ 66 dp wide, so "Chemistry" (14 SemiBold) would overflow | Rule: subject tiles switch to a horizontally scrolling row (fixed 84-dp tiles) when they don't fit |

## 6. Inconsistencies between references and proposed resolutions

| # | Inconsistency | Proposed resolution |
|---|---|---|
| 1 | **Price style:** Home grid card shows navy price with no icon; Explore, Center and Teacher profile show **blue price with coin icon**. | **Blue price everywhere.** Coin icon on list cards, row cards and profiles. **No icon on the narrow Home grid cards**, as in the reference. *Refined (owner feedback):* grid cards in a row have equal heights, the price sits at the bottom of each card so prices line up, and long prices may break only before the unit ("From EGP 1,250" / "/ month"). Prices are never cut off or shrunk. |
| 2 | **Day names:** "Sunday" (teacher profile) vs "Sun" (center profile). | Full day names everywhere ("Sunday · 6:00–8:00 PM"); abbreviations only if a layout can't fit them at large text sizes. |
| 3 | **Top bar title:** Center profile has "Center profile" title; Teacher profile has none. | *Owner decision:* **follow each reference.** Center profile keeps the "Center profile" title in the top bar; Teacher profile has no title (its photo and name lead). |
| 4 | **Section header size:** ≈ 18 on teacher profile vs ≈ 20 on Home and Center. | One size: `titleLarge` 20/28 Bold. |
| 5 | **Schedule pattern:** compact grouped list (teacher) vs tiles with icon box and two lines (center). | Keep both, but as **two variants of one component**: compact (one line, teacher profile) and detailed (icon box + subject · teacher, center profile). Same tokens. |
| 6 | **Button height:** 47–48 (sign in, teacher) vs ≈ 42 (center). | 48 everywhere. |
| 7 | **Margins:** 24 on sign in, 16 elsewhere, ≈ 11 for the center cover. | 24 auth / 16 content; covers align to 16. |
| 8 | **Card corner radius** varies 10–14 and looks ≈ 16 on the Explore card. | 12 everywhere. |
| 9 | **Single price / single area per teacher on cards**, but real teachers can have several branches and prices. | "From EGP X / session" when prices differ (PRD FR-2), and area shows the first branch + "+N more". |
| 10 | **Teacher subtitle** "Secondary school" is vague. | Show actual grades, e.g. "Physics • Secondary 3". Final wording in Gate 1 (needs grade list D8; demo values until then). |
| 11 | **No demo labelling** in the references. | Add "Demo" chips per approved D5 (design-system §9) without changing layout. |
| 12 | **Search fill** (#F8FAFC measured) differs from **form field fill** (white). | *Owner decision:* **white search fields with a subtle border** (`borderStrong` #CBD5E1), matching the overall look of the references; 2-dp `primary` border when focused. |

## 7. Elements that need assets later

- **Brand mark:** open-book outline + "Thanawia" wordmark. A final logo asset is part of the identity decision (D2). Until then: built-in book icon + Inter wordmark.
- **Sign-in illustration:** placeholder until an approved illustration is provided.
- **Teacher portraits and center photos:** neutral placeholders (approved D6) until authorized synthetic images are provided.
