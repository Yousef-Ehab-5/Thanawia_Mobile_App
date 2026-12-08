# Thanawia Design System (V1)

> **Superseded in part (8 Dec 2026): [Brand Identity V1.0](../brand/README.md) is the authoritative visual standard.** Its [design tokens](../brand/design-tokens.md) replace §1 (color) and §2 (typography, Inter) below, and it governs the logo, icons, splash, themes and the dashboard sidebar. Layout, spacing, shape, components, states, writing style and accessibility (§3 onwards) still apply where they do not conflict with it.

| | |
|---|---|
| Status | **Approved: Gate 0** (13 Nov 2026). Decisions G0-1 to G0-8 recorded in §14. **Amended 17 Nov 2026** (Phase 3 Step 7, owner-approved): G0-9 shared subtle shadow on cards, G0-10 pill-shaped chips, selectors and search bars, G0-11 floating bottom navigation. Changes from here on need owner approval. |
| Visual references | The original two images in `docs/documents/`, plus the owner's later screens in `docs/design/references/` (17 Nov 2026), which are the visual source for the G0-9 to G0-11 amendments. |
| Based on | `docs/design/reference-analysis.md` (measurements of the two reference images) and the approved palette, Inter and the 8-point grid |
| Preview | `docs/design/preview/design-system-preview.html`, a local review tool only (open it in a browser) |
| Scope | Light theme, English, phones (Android + iOS). Tablet/desktop layouts are out of V1. |

**Principles:** follow the references closely · one accent color (blue) · flat surfaces with thin borders · navy for content, blue for actions/prices/links · generous white space · every tap target ≥ 48 dp · every state designed (loading, empty, error, offline, success).

---

## 1. Color

### 1.1 Approved palette
| Token | Hex | Use |
|---|---|---|
| `surface` | #FFFFFF | Screen background, cards, text fields, sheets |
| `navy` | #142B4A | Headings, names, body text, icons, inactive tab labels |
| `primary` | #2563EB | Primary buttons, selected toggle, links ("See all"), subject labels, prices, active tab, focus ring |
| `primarySoft` | #EFF6FF | Subject tiles, Filter button, price banner, branch label segment, icon boxes, toggle track |
| `neutral` | #F8FAFC | Photo placeholders, skeleton base, subtle section backgrounds |
| `textSecondary` | #64748B | Meta rows (area, mode, branch), placeholders, helper text, captions |
| `border` | #E2E8F0 | Card borders, dividers, outlined controls |
| `error` | #DC2626 | Error text, error borders, destructive actions (approved D10) |
| `success` | #15803D | Success icons/text (approved D10) |
| `warning` | #B45309 | Warnings, e.g. "Schedule may be outdated" (approved D10) |

### 1.2 Derived tokens (proposed, decision G0-2)
The approved palette matches the Tailwind slate/blue scales (#2563EB = blue-600, #EFF6FF = blue-50, #F8FAFC = slate-50, #64748B = slate-500, #E2E8F0 = slate-200). Derived tones are taken from the same scales so they stay in family.

| Token | Hex | Use |
|---|---|---|
| `primaryPressed` | #1D4ED8 | Pressed state of primary button (white on it: 6.70:1) |
| `borderStrong` | #CBD5E1 | Text-field border (see §1.4) |
| `surfaceMuted` | #F1F5F9 | Disabled control fill, pressed overlay on white surfaces |
| `textDisabled` | #94A3B8 | Disabled labels (exempt from contrast rules) |
| `errorSoft` / `successSoft` / `warningSoft` | #FEF2F2 / #F0FDF4 / #FFFBEB | Message-banner backgrounds (with navy text) |
| `scrim` | navy at 40% opacity | Behind bottom sheets and dialogs |
| `primaryOnDark` | #93C5FD | Action text on navy surfaces (snackbar), 7.9:1 |

### 1.3 Contrast rules (WCAG 2.1 AA, measured)
- Normal text needs ≥ 4.5:1; large text (≥ 24 dp regular or ≥ 18.7 dp bold) and icons need ≥ 3:1.
- ✅ Navy on any light surface: ≥ 13:1. ✅ Secondary on white 4.76, on neutral 4.55. ✅ Primary on white 5.17, on neutral 4.94, on primarySoft 4.75. ✅ White on primary 5.17.
- ❌ **Never** put `textSecondary` on `primarySoft` (4.37). Use navy.
- ❌ **Never** put `error` text on `errorSoft` (4.41). Banners use navy text + colored icon + colored left border.
- Color is never the only signal. Selected states also change fill/weight, errors also show an icon and message.

### 1.4 Border visibility (decision G0-1)
`border` #E2E8F0 is 1.23:1 on white. That is fine for decorative card edges, but too faint to identify a text field on its own.
- **Proposal:** text fields use `borderStrong` #CBD5E1, **always have a visible label above them** (as in the Sign-in reference) and a leading icon, and get a **2-dp `primary` border when focused**.
- The search bar is identified by its fill, search icon and placeholder.
- This keeps the light reference look while giving users reliable cues.

---

## 2. Typography

**Typeface: Inter** (SIL Open Font License), bundled with the app as static font files for weights 400, 500, 600, 700, 800 (no runtime download). Line heights sit on a 4-dp baseline.

| Token | Size / line height | Weight | Letter spacing | Used for |
|---|---|---|---|---|
| `display` | 28 / 36 | 800 ExtraBold | −0.4 | Screen titles ("Explore"), profile names, sign-in headline |
| `brand` | 22 / 28 | 800 | −0.3 | "Thanawia" wordmark |
| `titleLarge` | 20 / 28 | 700 Bold | −0.2 | Section headers ("Explore teachers", "Weekly schedule"), "Welcome back" |
| `titleMedium` | 18 / 24 | 700 | −0.1 | Card names, location-card titles, schedule tile time |
| `bodyLarge` | 16 / 24 | 400 | 0 | About text, descriptions, input text, subject labels on cards |
| `bodyMedium` | 14 / 20 | 400 | 0 | Meta rows (area, mode, branch), schedule subtitle, helper text |
| `labelLarge` | 16 / 24 | 600 SemiBold | 0 | Field labels, toggle, Filter/Sort, "See all", text links |
| `labelMedium` | 14 / 20 | 600 | 0 | Subject-tile labels, chips |
| `caption` | 12 / 16 | 500 Medium | 0.1 | Tab labels, "Demo" chip, "Last verified …" |
| `button` | 18 / 24 | 700 | 0 | Primary/secondary button labels (reference ≈ 18 Bold) |
| `price` | 16 / 24 | 700 | 0 | Price on cards (blue) |
| `priceLarge` | 18 / 24 | 700 | 0 | Price banner on teacher profile |

**Text scaling:** all text follows the system font-size setting up to **200%**. Layouts grow vertically; nothing is clipped. Text is never shrunk to fit, and **names, areas and prices are never truncated**; they wrap. At ≥ 130% scale, two-column grids become one column (§11). Text scaling is never limited anywhere; where labels cannot fit (bottom navigation at extreme sizes), the layout adapts instead (§7.16).

---

## 3. Spacing and layout

| Token | dp | Typical use |
|---|---|---|
| `space4` | 4 | Icon-to-text in tight rows, chip inner gaps |
| `space8` | 8 | Gap between subject tiles, icon-to-text, inner card gaps |
| `space12` | 12 | Card padding, section-title-to-content, gap between list cards |
| `space16` | 16 | **Page margin (content screens)**, gap between grid cards |
| `space24` | 24 | **Gap between sections**; page margin on auth screens |
| `space32` | 32 | Large separations (auth form blocks) |
| `space40` / `space48` | 40 / 48 | Empty-state illustration spacing, bottom padding above sticky bars |

- **Page margins:** 16 dp (content), 24 dp (sign in, sign up, onboarding).
- **Content width:** fills the phone width. On screens wider than 600 dp, content is centered at a max of 600 dp (safety for large phones and tablets running the phone app).
- **Safe areas:** content respects status bar, notches and the home indicator; sticky bars sit above the system navigation area.

---

## 4. Shape and elevation

| Token | dp | Use |
|---|---|---|
| `radiusSmall` | 8 | Photos inside row cards, icon boxes, chips inside fields |
| `radiusMedium` | **12** | **Default**: cards, buttons, text fields, search bar, tiles, toggles, banners, hero and cover photos |
| `radiusLarge` | 16 | Bottom sheets (top corners), dialogs |
| `radiusFull` | 999 | Pills: "Demo" chip, active-filter chips, badges; choice chips, segmented control, Sort control, search bar and floating navigation (G0-10, G0-11) |

- **Borders:** 1 dp `border` on cards and outlined controls; 1 dp `borderStrong` on text fields; 2 dp `primary` when focused; 2 dp `error` on invalid fields; 1.5 dp `primary` on outlined buttons.
- **Elevation (G0-7, amended by G0-9):** cards keep their **1-dp `border`** and get **one shared subtle shadow**, token `AppShadows.subtle`: navy at 6% opacity, 1 dp down, 3 dp blur. No other card shadows exist. The same token is used on the floating bottom navigation (§7.16). A single 1-dp top divider separates sticky action bars from content. Bottom sheets and dialogs keep their soft shadow + `scrim`.
- **Pills (G0-10):** choice chips, the segmented control, the Sort control and the Home/Explore search bar are fully rounded (`radiusFull`). Buttons, cards, standard text fields, tiles and banners keep `radiusMedium` (12).

---

## 5. Iconography (approved P2-c: built-in outlined icons)

Size 24 dp by default (20 in meta rows, 28 in subject tiles), color `navy` unless stated. The Flutter names below will be verified against the `Icons` class in Phase 3.

| Purpose | Reference glyph | Flutter icon | Match |
|---|---|---|---|
| Brand mark | Open book outline | `Icons.menu_book_outlined` (provisional until logo asset, D2) | ≈ |
| Location / area | Map pin | `Icons.location_on_outlined` | ✅ |
| Search | Magnifier | `Icons.search` | ✅ |
| Subject: Physics | **Atom** | **Custom `AtomIcon`** in `lib/design_system/`: drawn in code (no package, no asset), 24-unit grid, three 20 × 8 orbit ellipses at 0°/60°/120°, 1.8-unit stroke, filled 3.8-unit nucleus, color and size from the surrounding icon theme | ✅ Matches outline style (G0-6) |
| Subject: Chemistry | Flask | `Icons.science_outlined` | ✅ |
| Subject: Math | Calculator grid | `Icons.calculate_outlined` | ✅ |
| Subject: English | Open book | `Icons.menu_book_outlined` | ✅ |
| Teaching mode | Laptop | `Icons.laptop_outlined` | ✅ |
| Price | **Coin stack** | `Icons.toll_outlined` (coins) | ≈ (G0-6) |
| Center / institution | Columned building | `Icons.account_balance_outlined` | ✅ |
| Schedule | Calendar | `Icons.calendar_today_outlined` | ✅ |
| Contact | Chat bubble with dots | `Icons.sms_outlined` | ✅ |
| Directions | Navigation arrow | `Icons.near_me_outlined` | ✅ |
| Save / saved | *(Withdrawn 24 Nov 2026: the bookmark is removed from the product)* | | ✅ |
| Filter | Sliders | `Icons.tune` | ✅ |
| Open / dropdown | Chevrons | `Icons.chevron_right` / `Icons.expand_more` | ✅ |
| Back | Arrow | `Icons.arrow_back` (platform-adaptive in app) | ✅ |
| Tabs (G0-11) | Home / compass / calendar / person, outlined (Schedule replaces Saved, 24 Nov 2026; built in step B2) | `Icons.home_outlined` · `Icons.explore_outlined` · `Icons.calendar_today_outlined` · `Icons.person_outline`. **Outlined in both states**, as in the 17 Nov references; the selected tab is shown by the gray pill, blue color and SemiBold label | ✅ |
| Email / password / show | Envelope / lock / eye | `Icons.mail_outline` · `Icons.lock_outline` · `Icons.visibility_outlined` | ✅ |

Subject icons are resolved by one design-system widget (`SubjectIcon(subject)`), so built-in icons and the custom atom are used the same way everywhere and are hidden from screen readers when a text label is next to them. If more custom glyphs are needed later, I'll propose a verified icon package instead (separate approval).

---

## 6. Imagery

| Image | Aspect ratio | Size / radius | Fallback (approved D6: neutral placeholders) |
|---|---|---|---|
| Teacher grid card photo | 4:3 | Card width; top corners 12 | `neutral` fill + person icon (`textSecondary`) |
| Teacher list card photo | 1:1 | 112 × 112, radius 12 | same |
| Teacher row card photo (center profile) | 11:8 | 88 × 64, radius 8 | same |
| Teacher profile hero | 2:1 | Full content width, radius 12 | same, larger icon |
| Center cover (Home card, Center profile) | 3:1 | Full content width, radius 12 (top corners on cards) | `neutral` fill + building icon |

- Photos are cropped to fill (`cover`), with faces kept in the upper-middle third.
- While loading: a static `neutral` placeholder (no shimmer animation when the system's reduce-motion setting is on).
- Every photo has a screen-reader description such as "Photo of Omar Nabil". Decorative images are hidden from screen readers.

---

## 7. Components

Sizes are dp. "Hit" = minimum tap area. Every interactive component has default, pressed, focused (keyboard / switch access), disabled and, where relevant, loading and error states (§8).

### 7.1 Buttons
| Variant | Spec | Use |
|---|---|---|
| **Primary** | Height 48 (hit 48), radius 12, fill `primary`, label `button` white, optional leading icon 22. Pressed: `primaryPressed`. Disabled: `surfaceMuted` + `textDisabled`. Loading: spinner replaces label, width unchanged, not tappable. | One main action per screen ("Log in", "Contact teacher", "Contact center") |
| **Secondary (outlined)** | Height 48, radius 12, 1.5-dp `primary` border, label `button` `primary`, white fill | "Directions", alternatives |
| **Tonal** | Height 40 visual (hit 48), radius 12, fill `primarySoft`, label `labelLarge` navy, leading icon | "Filter" |
| **Text / link** | `labelLarge` `primary`, no fill, hit 48 | "See all", "Forgot password?", "Create an account" |
| **Icon button** | 48 × 48 hit, icon 24 navy | Back, clear search |

### 7.2 Text field
Label above (`labelLarge` navy, 8 below) · field height 48 · radius 12 · fill `surface` · border 1-dp `borderStrong` · leading icon 20 `textSecondary` · input `bodyLarge` navy · placeholder `bodyLarge` `textSecondary`.
- Focused: 2-dp `primary` border.
- Error: 2-dp `error` border plus an error icon and message below (`bodyMedium` `error`, 4 dp gap).
- Disabled: `surfaceMuted` fill.
- Password variant: trailing show/hide button (48 hit, label "Show password" / "Hide password").

### 7.3 Search bar
Height 48 (the visible bar is the 48-dp target) · **pill-shaped, radius full (G0-10)** · **fill `surface` (white) · 1-dp `borderStrong`** (owner decision, matches the references) · focused: **2-dp `primary` border** · leading search icon 22 `textSecondary` · placeholder "Teacher, subject, or center" (`textSecondary`, 4.76:1) · clear (×) button when text is present. Accessible name: "Search teachers, subjects, or centers". On Home it opens Explore with the keyboard up; on Explore it filters in place (Gate 1 detail).

### 7.4 Segmented toggle (Teachers / Centers)
Height 40 (hit 48 per segment) · track `primarySoft`, **pill (radius full, G0-10)**, 2-dp inner padding · selected segment `primary` fill, **pill**, label `labelLarge` white · unselected label `labelLarge` navy. When a label wraps at large text, all segments take the tallest height. Screen readers announce it as a tab: "Teachers, selected, 1 of 2".

### 7.5 Filter button and Sort control
- **Filter:** **pill** (radius full, G0-12), matching the Sort control beside it: `primarySoft` fill, `Icons.tune` 20 + "Filter" (`labelLarge` navy), height 40 (hit 48). When filters are active it reads "Filter · 2" (the count is also announced). The tonal button (§7.1) stays for other light actions such as "Try again".
- **Sort:** height 40 (hit 48), white, 1-dp `border`, **pill (radius full, G0-10)**, "Sort: Most relevant" + `expand_more`. Opens a sheet of options.

### 7.6 Filter chips
- **Choice chip** (inside the filter sheet): height 36 visual (hit 48), **pill (radius full, G0-10)**. Unselected: white, 1-dp `border`, `labelMedium` navy. Selected: `primarySoft` fill, 1-dp `primary` border, `primary` label + leading check icon 18. **The check icon's room (18 + 4 dp) is kept in every state (G0-18):** selected, the check sits on the left; unselected, the same room is split evenly on both sides of the label, so a chip has the same width selected and unselected and choosing it never moves a chip, a row or a section.
- **Active-filter chip** (above results): height 32 visual (hit 48), radius full, `primarySoft` fill, `labelMedium` navy label, trailing × (accessible name "Remove filter: Physics").
- A "Reset" text link clears all filters.

### 7.7 Subject tile
Height 80, width = (content width − 3 × 8) / 4, radius 12, fill `primarySoft`, icon 28 `primary` centered above label `labelMedium` navy (8 gap). Pressed: fill darkens by a 6% navy overlay. On screens narrower than 360 dp or at text sizes ≥ 130%, the row becomes **horizontally scrollable**; tiles are at least 84 dp wide and grow to fit their label (labels never wrap mid-word or clip). Physics uses the custom atom icon (§5). **Step 4.2 revision:** side padding stays 8 dp; the Home row scrolls when six subjects or large text need the width, with a thin scroll bar under it; the icon is chosen by the subject's icon key (`atom`, `flask`, `calculator`, `book`, `quill` = `history_edu` for Arabic, `microscope` = `biotech` for Biology; unknown key = neutral school icon).

### 7.8 Teacher cards
| Variant | Layout |
|---|---|
| **Grid card** (Home) | White, 1-dp `border`, radius 12. Photo 4:3 on top. Body padding 12: name `titleMedium` · subject `bodyLarge` `primary` · pin + area `bodyMedium` `textSecondary` · price `price` `primary` **without the coin icon** (matches the reference). Gap 4 between lines. **Price rules:** (1) cards in the same row always have **equal height**; (2) the price block is **anchored to the bottom** of the card (min 8 above it), so prices line up across a row whatever the name/area length; (3) a price may break **only before the unit**: "From EGP 1,250" / "/ month", never inside "EGP 1,250"; (4) prices, names and areas are never truncated or shrunk. In Flutter: rows of two cards in an `IntrinsicHeight` + `Row(crossAxisAlignment: stretch)`, price after a `Spacer`, non-breaking spaces inside "EGP 1,250". |
| **List card** (Explore) | White, 1-dp `border`, radius 12, padding 12. Photo 112 × 112 left, 12 gap. Right column: name `titleMedium` · subject `bodyLarge` `primary` · pin + area · laptop + mode (`bodyMedium`) · price row. Min height 136. |
| **Row card** (Center profile) | White, 1-dp `border`, radius 12, padding 8. Photo 88 × 64 (radius 8), 12 gap. Name `titleMedium` · subject `bodyLarge` `primary` · price row. Trailing chevron. Min height 80. |

- **Narrow content rule (list and row cards):** if the text column would be narrower than **160 dp × text scale**, the photo moves above the text and the text uses the full card width.
- **Demo chip placement:** overlaid on the photo for grid and cover cards; **inline after the name** for list and row cards (small thumbnails), so it never covers the photo or overflows at large text.
- The whole card is one tap target with a combined screen-reader label, e.g. "Omar Nabil, Physics, Shoubra, Cairo, from EGP 200 per session. Demo listing."

### 7.9 Center cards
| Variant | Layout |
|---|---|
| **Cover card** (Home) | White, 1-dp `border`, radius 12. Cover 3:1 on top. Body padding 12: name `titleMedium` · pin + branch/area `bodyMedium` `textSecondary` · "N branches" when more than one. |
| **List card** (Explore → Centers) | Same anatomy as the teacher list card: cover thumbnail 112 × 112 · name · pin + area · building icon + "N branches" · subjects summary (`bodyMedium`). |

### 7.10 Location card (teaching location)
White, 1-dp `border`, radius 12, padding 12, min height 64. `account_balance_outlined` 28 navy · center name `titleMedium` · pin + branch `bodyMedium` `textSecondary` · chevron. Opens the center profile on that branch.

### 7.11 Schedule
- **Compact rows** (teacher profile): grouped container (white, 1-dp `border`, radius 12). Rows 44 tall, 12 horizontal padding, calendar icon 20, text `bodyLarge` navy "Sunday · 6:00–8:00 PM", 1-dp dividers.
- **Detailed tile** (center profile): white, 1-dp `border`, radius 12, padding 12, min height 64. Icon box 40 × 40 (`primarySoft`, radius 8, calendar icon 22 navy). Line 1: `titleMedium` "**Sunday** · 6:00–8:00 PM". Line 2: `bodyMedium` `textSecondary` "Physics · Omar Nabil".
- Ordering: **Saturday first** (approved P2-d), then start time. Times are 12-hour with an en dash: "6:00–8:00 PM".

### 7.12 Price display
- **Price tag** (list and row cards): coin icon 20 `primary` + `price` `primary`: "EGP 200 / session", or "From EGP 200 / session" when prices differ. Grid cards show the same text without the icon.
- **Line breaking (all prices):** the amount ("EGP 1,250", "From EGP 200") and the unit ("/ session", "/ month") each stay together; the only allowed break is between them. Thousands use a comma ("EGP 1,250").
- **Price banner** (teacher profile): height 48, `primarySoft`, radius 12, padding 12, coin icon 24 + `priceLarge` `primary`.

### 7.13 Branch selector
Height 48, white, 1-dp `border`, radius 12. Left segment "Branch" (`labelLarge` navy on `primarySoft`, padding 16, left corners rounded). Right: selected branch name `bodyLarge` navy + `expand_more`. Opens the branch picker sheet. With one branch: shown as static text with no chevron. The value wraps and is never truncated; when it needs more room than is left beside the label (threshold **160 dp × text scale**), it moves below the label. The same component is used on the Teacher profile with the label "Location" (added with Teacher profile, T-2). Announced as "Branch: Shoubra branch, button, double-tap to change".

### 7.14 Section header
`titleLarge` navy left; optional "See all" text link right (hit 48). 12 dp to the content below; 24 dp above (between sections). When the title and "See all" don't fit on one line, "See all" **wraps below** the title (left-aligned) and the title wraps by word (added with Home, H-7).

### 7.15 Top bars
- **Brand bar** (Home): min height 56. Brand mark (book icon 28 `primary` + `brand` wordmark navy) left. **Location selector** right: pin 20 `primary` + area `labelLarge` navy + `expand_more` 20, no background, hit 48. When both don't fit on one line (small phones, large text), the location selector **wraps below** the brand mark; the area name is never truncated.
- **Title bar** (Explore, Schedule, Profile): large `display` title in the content (as in Explore), no separate bar title.
- **Detail bar, Teacher profile** (as reference): min height 56, back icon button (the bookmark is removed), **no title**.
- **Detail bar, Center profile** (as reference): back button · **title "Center profile"** (22/28 ExtraBold navy, same metrics as `brand`), left-aligned after the back button. At large text the title wraps and the bar grows; it is never truncated.
- *(Withdrawn: there is no bookmark.)*

### 7.16 Bottom navigation (floating, amendment G0-11)
A **rounded white floating container** (pill, radius full) with a **1-dp `border`** and the shared subtle shadow (`AppShadows.subtle`), **inset 16 dp from the screen sides and 8 dp above the bottom safe area**. Minimum height 64; 6-dp inner padding. Four equal items: icon 24 above `caption` label.
- **Floats over content:** the page scrolls behind the bar. Every tab page adds the bar's full height (provided by the Scaffold as the bottom padding) to the end of its scrolling content, so **the last item can always scroll fully above the bar**.
- Active: a **light-gray pill** (`surfaceMuted`, radius full) fills the tab behind the icon and label; icon and label in `primary`, label SemiBold. `primary` on `surfaceMuted` is 4.73:1.
- Inactive: **dark (navy) outlined icons** and navy labels, no pill.
- Icons are outlined in both states (§5); the selected tab is shown by the pill (shape), the color and the label weight, never color alone.
- Labels: Home · Explore · Schedule · Profile. Announced as tabs.
- **Adaptive layout (final G0-8, owner decision 13 Nov 2026).** Text scaling is **never limited**.
  - **Labelled mode (default):** used whenever every label fits on one line inside its tab slot (slot width − 8 dp) at the current text size.
  - **Icon-only mode:** used when any label would not fit (e.g. 320 dp at 200%). All four tabs switch together; modes are never mixed.
  - **Selected state in icon-only mode:** the same light-gray pill and `primary` icon as in labelled mode; unselected tabs use navy outlined icons. The cue is shape and fill, not color alone (updated by G0-11).
  - **Icons:** 24 dp in labelled mode, 28 dp in icon-only mode.
  - **Accessibility in both modes:** each tab keeps its full semantic label ("Explore, tab, 2 of 4"; selected tabs add "selected"); a long-press shows the label in a tooltip; each touch target is at least 48 × 48 dp; nothing clips or overlaps.
  - **In Flutter:** a `LayoutBuilder` measures each label with the current `TextScaler` and picks the mode.

### 7.17 Sticky action bar
White, 1-dp top `border`, padding 16 horizontal / 12 vertical + bottom safe area. One full-width primary button, or a primary + outlined pair.
- **Pair layout:** side by side, sized to their labels (primary takes the remaining width), 12 gap, 12-dp button side padding, **only on screens ≥ 380 dp and text < 130%**. Otherwise the two buttons **stack** full width (primary on top), so labels never wrap inside a button.
- **Demo variant:** see §9. A note line sits above the (disabled) buttons.
- **Placement (added with Teacher profile, T-3):** the bar is sticky at the bottom. If it would take **more than 35% of the screen height** (e.g. a note plus stacked buttons at 200% text on small phones), it moves to the **end of the scrolling content** instead, so the screen stays readable.

### 7.18 Feedback and state views
| Component | Spec |
|---|---|
| **Loading skeleton** | `neutral` blocks shaped like the final content (cards, lines), radius 8–12; a gentle pulse that is disabled when reduce-motion is on |
| **Empty state** | Icon 48 `textSecondary` in a 96 `neutral` circle · `titleMedium` · `bodyMedium` explanation · optional action (text or tonal button). Centered, 24 margins |
| **Error state** | Same layout, error icon in `errorSoft` circle · "Something went wrong" + plain explanation · "Try again" button |
| **Inline state card** (compact, added with Home, H-7) | For a single section's empty, error or prompt state: white, 1-dp `border`, radius 12, padding 20/16, centered. 64-dp circle (`neutral`, or `errorSoft` for errors) with a 32-dp icon · `titleMedium` · `bodyMedium` `textSecondary` · one text or tonal action |
| **Offline state** | Same layout, `wifi_off` icon · "You're offline" · "Check your connection and try again." · "Try again" |
| **Message banner** | Inline, radius 12, soft fill (`errorSoft`/`successSoft`/`warningSoft`), 4-dp left border in the semantic color, colored icon, **navy** text |
| **Snackbar** | Navy fill, white `bodyMedium` text, radius 12, optional `labelLarge` action in `primaryOnDark` (7.9:1 on navy); 4 s; announced to screen readers. **On a screen with a sticky or end-of-content action bar the snackbar floats above the bar (G0-19)**, so it never covers Continue, Save changes, Contact or Directions |

---

## 8. Interaction states and motion

| State | Treatment |
|---|---|
| Pressed | Primary → `primaryPressed`. White/soft surfaces get a 6% navy overlay. Same on Android and iOS (no heavy ripple). |
| Focused | 2-dp `primary` focus ring, 2 dp outside the component |
| Disabled | `surfaceMuted` fill, `textDisabled` label, no interaction; announced as "dimmed/disabled" |
| Selected | Fill change + weight/icon change (never color alone) |
| Loading | Skeletons for content; spinner inside buttons; duplicate taps blocked |
| Motion | 150–250 ms, standard easing; page transitions use each platform's default. When the system's reduce-motion setting is on, no pulses or non-essential motion. |

---

## 9. Demo content labelling (approved D5, P2-b)

- **"Demo" chip:** min height 20 (grows with text size), radius full, white fill at 92% opacity, 1-dp `border`, `caption` SemiBold navy text "Demo".
  - On grid and cover cards: overlaid on the photo's top-left corner, 8 dp inset. On list and row cards: inline after the name (§7.8).
  - On profiles: next to the name.
- **"Demo content" label:** subtle `caption` `textSecondary` line under the Home brand bar (and in Profile → About) in demo builds only.
- Fictional names: **Omar Nabil, Mariam Adel, Ahmed Hossam, Horizon Learning Center**. Demo records contain **no phone numbers, WhatsApp numbers, links or map coordinates**, and **no contact metadata** of any kind (no contact channels, no "center handles inquiries" flags), so nothing implies that a verified contact exists. Demo screens show the disabled contact and directions buttons based on the listing's demo flag alone (owner decision, Step 6 review, 17 Nov 2026).

### 9.1 Demo safety requirements (mandatory)
For every listing marked as demo (`isDemo = true`), on every screen:

| # | Requirement |
|---|---|
| DS-1 | **"Contact teacher" and "Contact center" are disabled.** |
| DS-2 | **Call and WhatsApp actions are disabled.** |
| DS-3 | **"Directions" is disabled**, so a fictional address can never send someone to a real place. |
| DS-4 | Disabled actions stay **visible** in the disabled style (`surfaceMuted` fill, `textDisabled` label), so layouts match production. They are not hidden. |
| DS-5 | A note appears directly above the actions: ⓘ "Demo listing: contact and directions are disabled." (`bodyMedium`, navy text, `textSecondary` icon). |
| DS-6 | Tapping a disabled action does nothing: no dialer, WhatsApp, browser or maps app opens, and no URL is built. |
| DS-7 | Screen readers announce, e.g., "Contact center, dimmed. Demo listing: contact is disabled." |
| DS-8 | Enforced in code, not only in the UI: the ViewModel exposes no contact or directions action for demo listings, and a unit test checks this for every demo record. |
| DS-9 | Release builds cannot load demo data at all (startup check, ADR-001). |
- Production builds contain no demo chips because they contain no demo data.

---

## 10. Writing style (English)

- Sentence case for everything ("Explore teachers", "Contact teacher"), except proper names.
- Prices: "EGP 200 / session", "EGP 450 / month", "From EGP 200 / session". No decimals unless non-zero.
- Times: "Sunday · 6:00–8:00 PM" (middle dot with spaces, en dash, 12-hour). Dates: "13 Nov 2026". Verification: "Last verified 13 Nov 2026".
- Areas: "Shoubra, Cairo"; branches: "Shoubra branch".
- Buttons are verbs: "Log in", "Contact teacher", "Directions", "Try again".
- Errors say what happened and what to do: "We couldn't load teachers. Check your connection and try again."
- No invented trust claims: never write "Top rated", "Verified" or "Popular" unless backed by data.

---

## 11. Accessibility and responsiveness

- **Targets** ≥ 48 × 48 dp; **contrast** per §1.3; **labels** on all icons, images and icon buttons.
- **Reading order** is top-to-bottom in visual order. Cards read as a single item. Sticky actions are reachable last.
- **Font scaling** up to 200% (§2).
- **Width rules:**
  - Compact phones (< 360 dp): subject tiles scroll horizontally; Home teacher grid becomes one column.
  - Standard phones (360–599 dp): layouts as in the references.
  - ≥ 600 dp: content centered at max 600.
- **Large text** (≥ 130%; Android reports the 130% setting as 1.2999999…, so the check allows a 0.01 tolerance, `AppTextScale`): two-column grids become one column; list-card photos shrink to 88 × 88; side-by-side buttons stack vertically; subject tiles scroll horizontally.
- **Wrap safety nets** (no visual change at normal sizes): the Teachers/Centers toggle, the Filter + Sort row, the branch selector and the brand bar **wrap onto a second line** instead of overflowing when space runs out.
- **Verified in the preview** at 393 / 360 / 320 dp × 100 / 130 / 200% text (9 combinations). An automated check in the preview reports no horizontal overflow, no clipped text, equal grid-row heights and aligned grid prices in all 9.
- **Screen readers:** TalkBack (Android) and VoiceOver (iOS) both tested before Gate 2.
- **Keyboard and switch access:** every control is focusable, shows the focus ring (§8) and activates with Enter or Space; Tab moves through a page's content and then on to the bottom navigation; Shift+Tab goes the other way. The app shell keeps the navigation reachable even from a page with nothing focusable: Tab then enters at the first tab, Shift+Tab at the last (`AppKeyboardTraversal`, Phase 3 Step 8 follow-up). Dialogs and sheets above the tabs keep focus to themselves.

## 12. Android and iOS adaptation

| Topic | Rule |
|---|---|
| Status bar | Dark icons on white; transparent background; content below it |
| Back | Android: system back / predictive back gesture. iOS: swipe from edge + back arrow. Both supported. |
| Scrolling | Platform default physics (bounce on iOS, clamp/glow on Android) |
| Typography and color | Identical on both (Inter bundled) |
| Pickers and sheets | Shared custom bottom sheets in the design system's style |
| Haptics | Light haptic on save/unsave only (both platforms; respects system settings) |

## 13. Implementation notes (for Phase 3, informational)

- Everything lives in `lib/design_system/` (architecture decision A1, ADR-001).
- Tokens become Dart constants (`AppColors`, `AppSpacing`, `AppRadii`, `AppTypography`), mapped into a Material 3 `ThemeData` (light only) plus a `ThemeExtension` for non-Material tokens (`primarySoft`, `neutral`, semantic soft colors).
- Each §7 component becomes one reusable widget with widget tests for its states.
- **Independence rule:** the design system imports only Flutter and `lib/core/`, never `lib/data/` or `lib/features/`. Components receive **display-ready values and callbacks**, e.g. `TeacherCard(name:, subject:, areaLabel:, priceLabel:, photoUrl:, isDemo:, onTap:)`, never a `Teacher` model or a repository. Screens' ViewModels prepare those values.
- Light theme only in V1 (decision G0-5). The app keeps its light appearance when the phone is in dark mode.

---

### 13.1 Composed cards and selectors (Phase 4, Step 4.1)

Built from the §7 components, taking display-ready values and callbacks only: `AppTeacherGridCard` (Home), `AppTeacherListCard` (Explore), `AppTeacherRowCard` (center profile), `AppCenterCoverCard` (Home), `AppCenterListCard` (Explore), their skeletons, `AppSelectorField` (§7.13) with `showAppChoiceSheet`, and `AppSectionView` (switches a section between loading, empty, error and content). Rules as specified: price anchored to the bottom of grid cards (set `fillHeight` inside `IntrinsicHeight` + `Row(stretch)`), photo moves above the text below 160 dp × text scale, list photos 88 dp at text ≥ 130%, "Demo" badge on the photo (grid, cover) or inline after the name (list, row). Neutral placeholder photos only (D6). One clarification found while building: **at the narrow-content breakpoint the row card drops its chevron** (the whole card is the tap target; the chevron's width forced prices to break mid-number).

## 14. Gate 0 decisions (all approved by the owner, 13 Nov 2026)

| ID | Decision | Status |
|---|---|---|
| **G0-1** | Text-field border: `borderStrong` #CBD5E1 + always-visible labels + 2-dp focus border | ✅ Approved |
| **G0-2** | Derived tokens in §1.2 (pressed blue, strong border, muted surface, disabled text, soft semantic backgrounds) | ✅ Approved |
| **G0-3** | Type scale in §2 (display 28 ExtraBold, buttons 18 Bold, sections 20 Bold) | ✅ Approved |
| **G0-4** | Resolutions of reference inconsistencies (`reference-analysis.md` §6): #1 blue price everywhere with bottom-aligned grid prices, #2 full day names, #3 **title kept on Center profile, none on Teacher profile** (owner decision), #12 **white search fields** (owner decision) | ✅ Approved |
| **G0-5** | Light theme only for V1 | ✅ Approved |
| **G0-6** | Icons: Physics = **custom outlined atom drawn in code** (no package); price = `toll` (coins); provisional brand mark = book icon + Inter wordmark | ✅ Approved |
| **G0-8** | **Final (owner, 13 Nov 2026):** adaptive bottom navigation: full labels whenever they fit; otherwise accessible icon-only mode with a clear selected state, full screen-reader labels, ≥ 48-dp targets and no clipping. Text scaling is not restricted. | ✅ Approved |
| **G0-7** | No card shadows (flat + 1-dp borders) | ✅ Approved; **amended by G0-9** (17 Nov 2026) |

### Confirmed at the end of Phase 3 (owner, 17 Nov 2026, Step 8)

- The selected tab keeps the **lighter gray pill** (`surfaceMuted`), because the darker gray in the references would drop the blue label below 4.5:1 contrast.
- The search bar stays **48 dp** tall, so the visible bar is the tap target.
- Navigation icons stay **outlined**, with the **compass** for Explore.
- Search bars stay **white**, and selected choice chips stay **blue** (`primarySoft` + `primary` + check icon), not the references' gray and black variants.
- The Filter button is a pill (G0-12).
- An alternative segmented-selector style from the references (white segment on a gray track) is **deferred to Phase 4**.
- **No unsupported content** from the references is used: no years of experience, operational status, phone numbers or verification claims without backing data (PRD FR-4, §9).

### Amendments (approved by the owner, 17 Nov 2026, Phase 3 Step 7)

Visual source: the owner's references in `docs/design/references/`. Only the changes below were adopted from them; everything else in this document is unchanged.

| ID | Amendment | Status |
|---|---|---|
| **G0-9** | **One shared subtle shadow** (`AppShadows.subtle`: navy 6%, 1 dp down, 3 dp blur) on cards, **keeping the 1-dp card border** (§4). Also used by the floating navigation | ✅ Approved |
| **G0-10** | **Pill shapes** for choice chips, segmented controls, the Sort control and the **Home and Explore search bars** (§7.3–§7.6). Standard text fields and cards keep their radii | ✅ Approved |
| **G0-12** | **Filter button as a pill** (§7.5), matching the Sort control (approved 17 Nov 2026, Phase 3 Step 8) | ✅ Approved |
| **G0-14** | **Profile pieces (Phase 4, Step 4.4):** a detail bar with back and an optional trailing action (§7.15 context), the dashed "Price not available" line (§7.12), an action bar that may carry only a note, per-button spoken labels, a price banner that is its own screen-reader stop, and `fillHeightAtLargeText` for short sheets (§7.13 context). No new colors, sizes or components beyond those the approved S07 specifies | ✅ Approved with S07 |
| **G0-15** | **Center profile pieces (Phase 4, Step 4.5):** the detail bar may carry a title beside the back button (it wraps at large text and the bar grows, minimum 56 dp); `AppActionBarPlacement` is the shared T-3 rule (a bar taller than 35% of the screen moves to the end of the content), now used by both profiles; `AppVerifiedLine` (the "last verified" line) is shared; a text link is its own screen-reader node; profile content is wrapped so each item is its own screen-reader stop in reading order. No new colors, sizes or components beyond those the approved S08 specifies | ✅ Approved with S08 (Step 4.5, 19 Nov 2026) |
| **G0-16** | **Action sheet (Phase 5, Step 5.1):** a sheet variant for rows that perform an action, used first for the contact sheet (Call and WhatsApp, each with the verified phone number beneath). Same frame, row size (52 dp, 64 dp with a line beneath), icon and text styles as the choice sheet (§7.13), but each row is a **button read with its own label**: no check mark, no checked state and no radio group, because nothing is "selected". The choice sheet and every other sheet are unchanged. No new colors, sizes or tokens | ✅ Approved by the owner (20 Nov 2026, Step 5.1) |
| **G0-17** | **Offering card (Phase 5, Step 5.5):** one card per class (offering) on the Center profile's "Available classes" section: the standard card surface (§7.10), the teacher in `titleMedium` with the Demo chip and a chevron, the subject in `primary`, then info rows (20-dp icon, `bodyMedium`) for grades, group and each slot, the price tag (§7.12) or the dashed "Price not available" line (S07 §4.7), and the verified line. The whole card is one tap target and one screen-reader item. Built only from existing components, tokens and icons; no new colors or sizes | ✅ Built from the approved F8 layout (owner, 19 Nov 2026) |
| **G0-18** | **Choice chip layout stability (Phase 5, correction D-2, 21 Nov 2026):** the room of the check icon is reserved in selected and unselected chips alike (§7.6). The selected chip keeps its visible check mark; its semantics, 48-dp tap area and keyboard behavior are unchanged. No color, size or token changes, but every choice chip is 22 dp wider than before when unselected (so, for example, the three grade chips wrap onto two rows on a 393-dp phone in every state instead of changing rows when one is chosen) | ✅ Approved by the owner (21 Nov 2026) |
| **G0-19** | **Snackbar above the action bar (Phase 5, correction D-1, 21 Nov 2026):** on screens with an action bar (onboarding, Study preferences, Teacher profile, Center profile) a message floats **above the bar's actual position**, read from the laid-out bar when the message is shown: fixed or at the end of the content (T-3), any text size, safe area and keyboard. A new message replaces the previous one; a message about the bar goes with the screen; and opening a screen with a bar clears a stale message of the previous screen. It stays an ordinary snackbar for screen readers. Implemented by `ActionBarAnchor` and `showAppSnackBar` with `AppActionBarPlacement`; a message for the screen that follows (for example "Study preferences updated") is not tied to the bar | ✅ Approved by the owner (21 Nov 2026) |
| **G0-20** | **Phase B components (approved as a list, 24 Nov 2026; each component's visual spec is approved with the Gate 1 of the screen that first uses it, R1 to R6):** tab bar (3 tabs), segmented control (In person / Online), selectable group card (radio, 2-dp selected border), booking-period selector (radio rows with session count, seats and deadline), session list (dated rows, expandable), registration status card, status badge (pending, confirmed, rejected, canceled, expired; icon plus text, never color alone), seat indicator chip, grade filter button, booking summary card, form field group with inline errors and a consent checkbox, version and history list, date heading and session row (Schedule), demo banner and demo controls panel (debug and demo builds only). Built from existing tokens; the bottom-navigation Saved tab becomes **Schedule** (calendar icon) and the bookmark is removed | ✅ Approved as a list by the owner (24 Nov 2026) |
| **G0-13** | **Subject tiles: Arabic and Biology icons, icon keys, scrolling row with scroll bar** (§7.7, S04 H-8; approved 18 Nov 2026, Phase 4 Step 4.2 revision) | ✅ Approved |
| **G0-11** | **Floating bottom navigation over content** (§7.16): rounded white container, subtle border and shadow, dark outlined inactive icons, blue active icon and label, light-gray pill behind the selected tab; content padded so the last item scrolls above the bar. 48-dp targets, safe areas and large text (G0-8) are preserved | ✅ Approved |
