# S07 · Teacher profile: screen specification (Gate 1)

| | |
|---|---|
| Status | **Approved: Gate 1** (14 Nov 2026). T-1, T-2, T-3, T-5 and T-7 approved; **T-4 and T-6 approved with owner modifications** (applied below). |
| Phase B note (24 Nov 2026) | **Superseded in part by R2** (layout, tabs, group or class selection, registration and booking) once R2 passes Gate 1. Contact, Directions, verification, branch rules and demo safety stay in force. **The bookmark is removed from the product** (Saved and favorites are withdrawn); wherever this document mentions the bookmark or Saved, read "removed". |
| Class list (owner, 8 Dec 2026) | **Supersedes the one-location selector** (parts of §3 to §6 and §11 that describe choosing a location). Every published class is shown, grouped by the venue or delivery arrangement where it is taught, with the filters **All / Educational centers / Private groups / Online**. Each class card carries its own schedule, price and unit, classification, place, delivery mode and the server's booking state (Booking open, closed, paused, Fully booked; no state is shown for demo data). The linked or student-area venue is listed first. A location that is no longer listed shows a notice above the current classes. One venue keeps the sticky Contact/Directions bar; several venues have their own buttons beside each. |
| Milestone | M1 (Home → Explore → **Teacher profile** → Center profile) |
| Based on | Approved design system (Gate 0) · approved Home (S04) and Explore (S05) specs · reference image *Thanawia teacher discovery mobile screens*, phone 4 (Teacher profile) · PRD F6, F9, F10, FR-1…FR-4, FR-6, FR-7, FR-13 · demo safety DS-1…DS-9 |
| Preview | `docs/design/preview/S07-teacher-profile-preview.html`: switch teacher, location, state, width and text size; open the location sheet |
| Data | Fictional demo content only (approved names; neutral photo placeholders, D6; addresses shown as "Demo address · {area}") |

---

## 1. Purpose

The teacher profile answers the questions a student or parent needs before contacting a teacher:
- **What** do they teach?
- **Where** (which center and branch, or online)?
- **When**, and **how much**?
- **Is this information current?**

Its core rule (PRD FR-1): **choosing a different teaching location updates the schedule, price, address, teaching mode, verification date and Directions together.** Nothing on the screen may describe a different location than the one selected.

**Primary user goal:** confirm the schedule and price at a convenient location, then contact the teacher or get directions.
**Business goal:** profile view → contact / directions (PRD §14 funnel).

## 2. Reference mapping and fidelity checklist

| Reference element (phone 4) | Specification | Must match |
|---|---|---|
| Back arrow (left), bookmark (right), **no title** | §4.1 | ✔ (G0-4 #3) |
| Large photo, 2:1, rounded | §4.2 | ✔ neutral placeholder until authorized photos (D6) |
| "Omar Nabil" large; "**Physics** • Secondary school" | §4.3 | ✔ subject in blue, grades in navy |
| "About" + paragraph | §4.4 | ✔ |
| "Teaching locations" + card: building icon, "Horizon Learning Center", pin + "Shoubra branch", chevron | §4.5 | ✔ |
| "Schedule": calendar rows "Sunday · 6:00–8:00 PM", "Tuesday · 5:00–7:00 PM" | §4.6 | ✔ compact rows |
| Price banner: coin icon + "EGP 200 / session" on pale blue | §4.7 | ✔ |
| Fixed "Contact teacher" button with chat icon | §4.9 | ✔ |

**Deliberate deviations:**
1. "Demo" chip next to the name (D5).
2. The subtitle shows **real grades** ("Secondary 2 & 3") instead of "Secondary school" (G0-4 #10).
3. **New: location selector** above the location card when a teacher has 2 or more locations. It reuses the approved branch selector (Gate 0 §7.13) with the label "Location".
4. **New:** the location card adds an address line and an "In-person classes" / "Online classes" line.
5. **New:** "Schedule and price last verified {date}" line (PRD FR-4).
6. **New: "Directions"** next to "Contact teacher" for in-person locations (PRD F10). It uses the approved split action bar.
7. In demo builds, **Contact and Directions are disabled**, with the demo note above them (DS-1…DS-9).

## 3. Layout and hierarchy (393 dp, 100% text)

```
┌──────────────────────────────────────────┐
│ status bar                               │
├──────────────────────────────────────────┤ ─┐
│ [←]                               [🔖]   │  │ detail bar 56 (no title)
│ ┌──────────────────────────────────────┐ │  │
│ │ photo 2:1 (radius 12)                │ │  │ hero, full content width
│ └──────────────────────────────────────┘ │  │ 16
│ Omar Nabil [Demo]                        │  │ display 28/36
│ Physics • Secondary 2 & 3                │  │ bodyLarge (subject = primary)
│                                          │  │ 24
│ About                                    │  │ titleLarge
│ A physics teacher for secondary …        │  │ bodyLarge
│                                          │  │ 24
│ Teaching locations (2)                   │  │ count only when ≥ 2
│ [Location | Shoubra branch · Horizon… ⌄] │  │ selector (only when ≥ 2 locations)
│ ┌──────────────────────────────────────┐ │  │ 12
│ │ 🏛 Horizon Learning Center         ›  │ │  │ location card
│ │    📍 Shoubra branch                  │ │  │
│ │    🗺 Demo address · Shoubra, Cairo   │ │  │
│ │    👥 In-person classes               │ │  │
│ └──────────────────────────────────────┘ │  │ 24
│ Schedule                                 │  │
│ ┌ 📅 Sunday · 6:00–8:00 PM ────────────┐ │  │ compact rows (44)
│ └ 📅 Tuesday · 5:00–7:00 PM ───────────┘ │  │ 12
│ [🪙 EGP 200 / session                   ] │  │ price banner (48)
│ ↻ Schedule and price last verified 10 Nov 2026 │ caption · 12
├──────────────────────────────────────────┤ ─┘ scrolls
│ ⓘ Demo listing: contact and directions are disabled. │ sticky action bar
│ [ 💬 Contact teacher ]  [ ➤ Directions ] │ (disabled in demo)
└──────────────────────────────────────────┘
```

- The profile opens **above the tab bar** (no bottom navigation). Back returns to Home or Explore at the same scroll position.
- **Page margin:** 16 dp. Section rhythm is 24 between sections and 8–12 inside them, per Gate 0.

## 4. Components and content

### 4.1 Detail bar
- Back (`arrow_back`, 48-dp target, "Back"). On Android, system back and predictive back do the same.
- **Bookmark** (Gate 0 §7.15), right:
  - Outlined when not saved; filled `primary` when saved. Accessible name "Save {name}" / "Remove {name} from saved".
  - **Guests:** tapping opens a sign-in prompt sheet, "Sign in to save teachers" with **"Sign in"** / **"Not now"**. After signing in, the student returns here and the teacher is saved.
  - **Signed in:** the save is written to the server **first** (ADR-001). The icon shows a brief pending state, then a snackbar: **"Saved"** or **"Removed from saved"** + **"Undo"**.
  - **Milestone 1 (T-1):** the bookmark is **hidden** until accounts and favorites exist (Phase 8), so it never leads to an unbuilt screen. The preview shows it, and it can be toggled off.
- **No title** (reference; G0-4 #3).

### 4.2 Photo
- Teacher portrait, 2:1, full content width, radius 12, cropped to fill with the face in the upper-middle third.
- **Missing photo:** neutral placeholder with a person icon (D6). The layout stays the same.
- Screen reader: "Photo of {name}".

### 4.3 Name and subtitle
- **Name:** `display`, navy, wraps (never truncated), marked as the page heading. The "Demo" chip follows the name on demo listings.
- **Subtitle:** `bodyLarge`: **{main subject}** in `primary` + " • " + **{grades}** in navy.
  - Grade format: one grade "Secondary 3"; two "Secondary 2 & 3"; a consecutive range "Secondary 1–3".
  - If grades are unknown, only the subject is shown.

### 4.4 About
- Heading "About" (`titleLarge`) + the teacher's description (`bodyLarge`), at most about 400 characters, shown in full.
- **Missing:** the whole section is hidden. No placeholder text is invented.

### 4.5 Teaching locations and location selection
A **teaching location** is either a center **branch** where the teacher has current offerings, or **Online**.

- **Heading:** "Teaching locations", plus " ({n})" when there are 2 or more.
- **Location selector** (shown only with 2+ locations): the approved branch selector (Gate 0 §7.13) with label **"Location"**.
  - Value: "{branch} · {center}" (e.g. "Shoubra branch · Horizon Learning Center") or "Online"; it wraps and is never truncated.
  - Tapping opens the **location sheet** (§4.8).
  - Screen reader: "Location: Horizon Learning Center, Shoubra branch. Double-tap to change."
- **Which location is pre-selected:**
  1. The one passed in by the screen that opened the profile: the branch inside the student's area from Home or Explore, or the branch chosen on a center profile.
  2. Otherwise, the first branch in the student's area.
  3. Otherwise, the first location.
- **Location card** (the reference card; it shows the selected location only):

| Row | Branch location | Online location |
|---|---|---|
| Icon (28) | `account_balance_outlined` | `laptop_outlined` |
| Title (`titleMedium`) | Center name | "Online" |
| Line 2 | pin + branch name | — |
| Line 3 | map icon + **address** (hidden if missing) | — |
| Line 4 | groups icon + **"In-person classes"** | wifi icon + **"Online classes"** |
| Trailing | chevron button (48-dp target) → **Center profile (S08) with this branch selected**; screen reader: "Open Horizon Learning Center, Shoubra branch" | none |

### 4.6 Schedule (for the selected location)
- **Heading:** "Schedule".
- **One offering at the location** (as in the reference): compact rows (Gate 0 §7.11): calendar icon + "**{Day} · {start}–{end}**", e.g. "Sunday · 6:00–8:00 PM". Sorted Saturday first, then by start time; only current, non-expired slots.
- **Several offerings at the location** (e.g. a regular and a revision group): one block per offering, 20 dp apart. Each block has:
  - a subheading (`labelLarge`): **"{group} · {grades}"**, e.g. "Revision group · Secondary 3";
  - its own rows;
  - its own price banner.
- **Teaching mode** comes from the location card line ("In-person classes" / "Online classes"). Every offering at a location shares that mode.
- **Empty schedule** (no current slots at this location; T-4 as modified by the owner, clarified 17 Nov 2026):
  - inline state card (H-7): `event_busy` · **"Schedule not available"** · "The schedule for this location hasn't been confirmed yet.";
  - the offering **stays listed**, but **no price and no "last verified" line** are shown for it (owner decision, Step 6 review, 17 Nov 2026). Its price is also left out of cards, rows, price filters and price sorting everywhere;
  - when a location has several offerings, the "last verified" line uses only the offerings that still have a current schedule;
  - a price is shown only when it is independently verified **and** its offering has a current schedule (§4.7);
  - no schedule or price is ever invented or estimated.

### 4.7 Price
- Price banner (Gate 0 §7.12): coin icon + `priceLarge` `primary` on `primarySoft`, **one per offering**, directly under that offering's schedule.
- **Format:** "EGP {amount} / session" or "EGP {amount} / month". The amount and the unit each stay together (non-breaking spaces). Thousands use commas.
- The price is always the **exact price of that offering at the selected location**. No "From" here: "From" is only for cards that summarize several offerings.
- **Verified prices only (T-4):** a price banner appears only when that offering's price has its own verification record. Otherwise, under that offering's schedule, a neutral line reads **"Price not available"** (`bodyMedium` `textSecondary`, dashed `borderStrong` outline, no coin icon). When the schedule is also unavailable, nothing about price is shown.
- Screen reader: "Price: 200 Egyptian pounds per session".

### 4.8 Location sheet
- Modal bottom sheet (Gate 0 sheet anatomy): title **"Choose a location"**, close (×, "Close location options").
- **Options:** one radio row per location (min 64 dp): icon + title (center name or "Online") + subtitle (branch or "Classes held online"). The selected row shows a check icon and is announced as checked.
- **Selecting** closes the sheet, updates the whole screen (§1) and returns focus to the selector. Screen reader: "Showing schedule and price for {location}".
- Close, a scrim tap, back or a swipe down keep the current location.

### 4.9 Contact and directions (sticky action bar)
- **In-person location with an address:**
  - **"Contact teacher"** (primary, chat icon) + **"Directions"** (outlined, navigation icon);
  - side by side on screens ≥ 380 dp with text < 130%, otherwise stacked (Gate 0 §7.17).
- **Online location, or no address:** only **"Contact teacher"**, full width.
- **Who the student contacts (T-6 as clarified by the owner):**
  1. **The teacher has verified contact methods:** the button is **"Contact teacher"**. It opens a sheet **"Contact {name}"** listing only the teacher's verified channels: **"Call"** and/or **"WhatsApp"**.
  2. **Otherwise, the center fallback.** It applies only if the selected location is a branch whose center is **authorized to handle inquiries for this teacher** (recorded with the listing's verification).
     - The button is labelled **"Contact center"**, never "Contact teacher".
     - A note above it reads ⓘ **"Inquiries for this location are handled by {center}. You won't be contacting the teacher directly."**
     - The sheet title is **"Contact {center}"** and lists only the branch's verified channels.
  3. **Otherwise** (including online locations, which have no center fallback): no contact button; the note ⓘ **"Contact details for this teacher aren't available yet."**
  - Nothing on the screen may suggest the student is reaching the teacher directly when they are contacting the center.
  - If a channel fails to open: snackbar **"Couldn't open {app}. Try another option."**
- **Directions (production):** opens the phone's maps app at the selected branch's coordinates or address (FR-7).
- **Demo listings (DS-1…DS-9):**
  - Both buttons stay visible but **disabled**.
  - Note above them: ⓘ **"Demo listing: contact and directions are disabled."** (or "… contact is disabled." when there is no Directions button).
  - No dialer, WhatsApp, browser or maps app ever opens.
  - Screen reader: "Contact teacher, dimmed. Demo listing: contact is disabled."
- **Placement (T-3):** the bar is **sticky** at the bottom. If it would take **more than 35% of the screen height**, it moves to the **end of the content** instead, so the profile stays readable. In the preview this happens only at 200% text on 320 dp, and on 360 dp for branch locations.

### 4.10 Trust and verification
- **"Schedule and price last verified {d MMM yyyy}"** (`caption` `textSecondary`, `update` icon), after the price, when the schedule and every price shown are verified. Otherwise it reads **"Last verified {d MMM yyyy}"**, e.g. when a price is not verified.
  - The date is the **oldest** verification among the location's offerings that have a current schedule, so nothing looks fresher than it is (owner decision, Step 6 review).
  - The line is **hidden when the location has no current schedule** (T-4, clarified 17 Nov 2026).
  - It is per location: it changes with the selected location.
  - The date comes from verification records (derived, ADR-001).
- **Missing date:** the line is hidden.
- The screen never shows ratings, reviews, student counts, seat counts, "Verified" badges, "Top teacher" or similar claims (PRD FR-4).

## 5. Location switching rules (FR-1)

| Element | Updates when the location changes |
|---|---|
| Location selector value | ✔ |
| Location card: title, branch, address, mode line, chevron target | ✔ |
| Schedule rows / offering blocks | ✔ |
| Price banner(s) | ✔ |
| "Last verified" line | ✔ |
| Directions button (shown, hidden, target) | ✔ |
| Contact button label and target (teacher / center / none, T-6) | ✔ |
| Price shown or "Price not available" | ✔ |
| Demo note wording | ✔ |
| Photo, name, subtitle, About | — (teacher-level) |

The preview's automated check verifies that **every location-dependent element shows the selected location**. It is proven by the self-test (§12).

## 6. Navigation and interactions

| Trigger | Result |
|---|---|
| Back / system back | Previous screen (Home or Explore) at the same scroll position |
| Bookmark (Phase 8) | Guest: sign-in prompt · signed in: save/unsave with "Saved" / "Removed from saved" + Undo |
| Location selector | Location sheet → select → whole screen updates |
| Location card chevron | Center profile (S08) with that branch selected |
| Contact teacher | Production: contact sheet with verified channels · demo: disabled |
| Directions | Production: maps app at the branch · demo: disabled |
| Pull down at top | Refresh profile |
| Deep link `/teachers/{id}?location={id}` | Opens with that location selected (QR posters later) |

## 7. States

| State | What the student sees |
|---|---|
| **Loading** | Detail bar (back only) + skeleton photo, name, subtitle, About lines, location card and schedule. Screen reader: "Loading teacher profile". No action bar |
| **Loaded** | §3 |
| **Missing information** | Missing photo → placeholder; missing grades → subject only; missing About → section hidden; missing address → address line and Directions hidden; missing verification date → line hidden; missing contact → note "Contact details for this teacher aren't available yet." Nothing is filled with invented text |
| **Empty schedule** | §4.6: "Schedule not available"; no price and no "last verified" line for that offering (clarified 17 Nov 2026); other locations unaffected |
| **Price not verified** | Schedule shown; "Price not available" in place of the price banner; verification line reads "Last verified {date}" |
| **Center handles inquiries** | Teacher has no direct contact and the center is authorized: "Contact center" + note "Inquiries for this location are handled by {center}. You won't be contacting the teacher directly." (online location: "Contact details for this teacher aren't available yet.") |
| **Error** | Full-page error state (Gate 0): **"Something went wrong"** · "We couldn't load this profile. Please try again." · **"Try again"**; back still works |
| **Offline, saved details** | Banner under the detail bar: **"You're offline. Showing details saved on this device."** Contact still opens the dialer or WhatsApp in production (apps work offline); Directions may not load maps |
| **Offline, nothing saved** | Full-page offline state: **"You're offline"** · "Check your connection and try again." · **"Try again"** |
| **No longer listed** | Teacher unpublished or removed: `person_off` · **"This teacher is no longer listed"** · "The listing may have been removed or is being updated." · **"Back to Explore"**. Saved favorites pointing here show this state |

## 8. Responsive behavior

| Condition | Behavior |
|---|---|
| 393 / 360 dp, 100–130% | Layout as in §3; action bar sticky |
| Location selector value needs more room than is left beside the label (threshold **160 dp × text scale**) | The value moves below the "Location" label (T-2) |
| < 380 dp or text ≥ 130% | Contact and Directions stack |
| Action bar taller than 35% of the screen | Bar moves to the end of the content (T-3) |
| Text ≥ 130% | Location sheet opens full height below the status bar |
| Always | Names, addresses, schedule rows and prices wrap and are never truncated; targets ≥ 48 dp; content scrolls fully above the sticky bar |

## 9. Accessibility

- **Reading order:**
  1. Back;
  2. bookmark;
  3. photo;
  4. "{name}, heading" + "Demo";
  5. subtitle;
  6. About;
  7. "Teaching locations, heading", location selector, location card, center link;
  8. "Schedule, heading", rows (list), price;
  9. verification line;
  10. demo note;
  11. Contact;
  12. Directions.
- Section titles are headings. Schedule rows form a list ("Schedule, 2 items").
- **Changing the location** announces "Showing schedule and price for {location}".
- **Disabled demo actions** are announced as dimmed, with the reason (DS-7).
- **Contrast** per Gate 0. Nothing relies on color alone.

## 10. Data contract (for Phase 4, informational)

```
TeacherProfileState
  status: loading | loaded | error(Failure) | notFound | offlineNoCache
  offlineWithCache: bool
  isDemo: bool
  name, subjectLabel, gradesLabel?, about?, photoUrl?, photoA11y
  bookmark: hidden | notSaved | saving | saved          // hidden in M1
  locations: List<LocationOption {id, title, subtitle, icon}>
  selectedLocationId
  selected: SelectedLocationData                        // everything that changes together (FR-1)
    card {title, branch?, address?, modeLabel, centerRoute?}
    offerings: List<{heading?, slots: List<String>, priceLabel, priceA11y}>   // empty → empty-schedule state
    lastVerifiedLabel?
    actions {contact: enabled|disabled|unavailable, directions: hidden|enabled|disabled, demoNote?}
Intents: load(id, preselectedLocationId?), selectLocation(id), toggleSaved(), contact(), directions(), retry(), refresh()
```

`selected` is computed in one place in `TeacherProfileNotifier` from `ListingsRepository.teacherProfile(id)`. A location change therefore can't leave a stale price or schedule behind. The View only renders.

## 11. Exact English UI text

| Key | Text |
|---|---|
| `back` | Back |
| `saveTeacherA11y` / `unsaveTeacherA11y` | Save {name} / Remove {name} from saved |
| `savedSnack` / `removedSnack` / `undo` | Saved / Removed from saved / Undo |
| `signInToSaveTitle` / `signInToSaveBody` | Sign in to save teachers / Save teachers and find them again on any device. |
| `signIn` / `notNow` | Sign in / Not now |
| `teacherPhotoA11y` | Photo of {name} |
| `gradesTwo` / `gradesRange` | Secondary {a} & {b} / Secondary {a}–{b} |
| `aboutTitle` | About |
| `locationsTitle` / `locationsTitleCount` | Teaching locations / Teaching locations ({count}) |
| `locationLabel` | Location |
| `locationA11y` | Location: {center}, {branch}. Double-tap to change. |
| `online` / `onlineSubtitle` | Online / Classes held online |
| `inPersonClasses` / `onlineClasses` | In-person classes / Online classes |
| `openCenterA11y` | Open {center}, {branch} |
| `chooseLocationTitle` / `closeLocationOptions` | Choose a location / Close location options |
| `locationChangedA11y` | Showing schedule and price for {location} |
| `scheduleTitle` | Schedule |
| `offeringHeading` | {group} · {grades} |
| `slot` | {day} · {start}–{end} |
| `priceSession` / `priceMonth` | EGP {amount} / session / EGP {amount} / month |
| `priceA11y` | Price: {amount} Egyptian pounds per {unit} |
| `noScheduleTitle` / `noScheduleBody` | Schedule not available / The schedule for this location hasn't been confirmed yet. |
| `priceUnavailable` | Price not available |
| `lastVerified` / `lastVerifiedGeneric` | Schedule and price last verified {date} / Last verified {date} |
| `contactTeacher` / `directions` | Contact teacher / Directions |
| `contactSheetTitle` | Contact {name} |
| `call` / `whatsapp` | Call / WhatsApp |
| `contactCenter` | Contact center |
| `contactCenterSheetTitle` | Contact {center} |
| `centerHandlesInquiries` | Inquiries for this location are handled by {center}. You won't be contacting the teacher directly. |
| `contactCenterDisabledA11y` | Contact center: {center}, dimmed. Demo listing: contact is disabled. |
| `openAppFailed` | Couldn't open {app}. Try another option. |
| `contactUnavailable` | Contact details for this teacher aren't available yet. |
| `demoNoteContactDirections` / `demoNoteContact` | Demo listing: contact and directions are disabled. / Demo listing: contact is disabled. |
| `contactDisabledA11y` | Contact teacher, dimmed. Demo listing: contact is disabled. |
| `loadingProfileA11y` | Loading teacher profile |
| `errorTitle` / `profileErrorBody` / `tryAgain` | Something went wrong / We couldn't load this profile. Please try again. / Try again |
| `offlineDetailsBanner` | You're offline. Showing details saved on this device. |
| `offlineTitle` / `offlineBody` | You're offline / Check your connection and try again. |
| `teacherNotListedTitle` / `teacherNotListedBody` / `backToExplore` | This teacher is no longer listed / The listing may have been removed or is being updated. / Back to Explore |

## 12. Verification results (13 Nov 2026)

**Method:** the in-browser automated check (same as Home and Explore) in headless Chrome. It checks:
- overflow, past-edge elements and clipped text;
- content or text sticking out of buttons;
- content scrolling fully above the sticky bar;
- the location sheet fitting on screen;
- **every location-dependent element showing the selected location** (FR-1);
- **demo safety:** Demo chip next to the name, Contact/Directions disabled, demo note present, no call/WhatsApp/maps link.

| Run set | Renders | Failures |
|---|---|---|
| Every teacher × location (Omar: Shoubra, Online · Mariam: Shoubra with 2 groups · Ahmed: Shoubra, Ain Shams, Online monthly) × 3 widths × 3 text sizes | 54 | **0** |
| Location sheet open (Omar, Ahmed) × 9 | 18 | **0** |
| States: loading, missing info, empty schedule, error, offline saved, offline none, not listed (Omar) × 9 | 63 | **0** |
| Missing info and empty schedule on Ahmed's Ain Shams branch × 9 | 18 | **0** |
| Milestone 1 variant without bookmark (3 sizes) | 3 | **0** |
| **Total (first review)** | **156** | **0** |
| Self-test (`?selftest=1`): Demo chip removed, Contact enabled, phone link added, a schedule block tagged with another location, bar pushed over content | 1 | **all 5 detected** |

**Finalization re-verification (14 Nov 2026, after the T-4 and T-6 changes):**

| Run set | Renders | Failures |
|---|---|---|
| Every teacher × location × 9 sizes + location sheets | 72 | **0** |
| States: loading, missing, empty schedule, **price not verified**, **center handles inquiries**, error, offline ×2, not listed (Omar) × 9 | 81 | **0** |
| Empty schedule (Mariam, 2 groups), price not verified and center contact (Ahmed, Ain Shams), center contact on an online location (Omar), missing info (Ahmed, Ain Shams) × 9 | 45 | **0** |
| Without bookmark (3 sizes) | 3 | **0** |
| **Total** | **201** | **0** |

**Location-switch test (`?switchtest=1`, owner requirement 4):** the preview selects each of the 6 teacher locations in turn. For each one it verifies that the location card **title and branch**, **schedule rows**, **prices**, **teaching mode line**, **address**, **Directions availability** and the selector value match that location's data, and that Contact and Directions stay **disabled**. Result at 393 dp / 100% and 320 dp / 200%: **6 of 6 locations checked, 0 failures**.

**Problems found and fixed during verification:**
1. At 360 dp / 200% the long location name overflowed the selector. The value now moves below the label using a text-scaled threshold (T-2).
2. At 320 dp / 200% the sticky bar (note + two stacked buttons) covered most of the screen. It now moves to the end of the content when taller than 35% of the screen (T-3). That threshold keeps it sticky at 320 dp with normal text.
3. The empty-schedule state still showed "last verified". The line is now hidden when there's no schedule (T-4).
4. A false alarm in the check: the hidden "Loading" announcement sat outside the scroll area. It now uses a standard visually-hidden element.

**Bar placement observed:** sticky in all 393 dp combinations and at 360/320 dp up to 130%. At the end of the content at 320 dp / 200%, and at 360 dp / 200% for branch locations.

## 13. Acceptance criteria (checked at Gate 2 and by tests)

1. Layout matches §3 and the reference at 393 dp / 100%, with deviations limited to §2.
2. Changing the location updates every element in §5 in one step; a unit test asserts `selected` contains only data for the selected location.
3. Pre-selection follows §4.5 (entry branch → area branch → first).
4. Several offerings at one location show separate blocks, each with its own exact price; empty schedules show the §4.6 state without price or verification line.
5. Demo listings: Contact and Directions disabled with the note; no external app can open (DS-1…DS-9). A unit test covers every demo record.
6. Production: the contact sheet lists only verified channels; Directions only for in-person locations with an address.
7. All states in §7 render as specified; nothing is invented when information is missing.
8. All 9 width/text combinations pass the automated check; the bar placement follows T-3.
9. TalkBack and VoiceOver read the §9 order and announce location changes.
10. The View has no data access or formatting (ADR-001).

## 14. Decisions for this screen (owner decisions, 14 Nov 2026)

| ID | Decision | Outcome |
|---|---|---|
| **T-1** | **Bookmark hidden in Milestone 1**, shown from Phase 8 when accounts and favorites exist (guest → sign-in prompt) | ✅ Approved |
| **T-2** | Location choice via the approved **branch selector** ("Location") + sheet, reused from the center profile, so both profiles behave the same; the value wraps below the label using a 160 dp × text-scale threshold (design-system clarification for §7.13) | ✅ Approved |
| **T-3** | Sticky action bar **moves to the end of the content when taller than 35% of the screen** (design-system addition for §7.17) | ✅ Approved |
| **T-4** | Empty schedule: show **"Schedule not available"**; show a price **only when independently verified**; never invent schedule or price | ✅ Approved **with owner modification** (applied). **Clarified 17 Nov 2026 (Step 6 review):** with no current schedule, the offering stays listed but its price and "last verified" line are hidden |
| **T-5** | Several groups at one location are shown as **separate blocks**, each with its own schedule and exact price | ✅ Approved |
| **T-6** | "Contact teacher" offers the teacher's **verified** methods; if unavailable, the center's verified contact **only when the center is authorized to handle inquiries**, labelled **"Contact center"**, never implying direct teacher contact | ✅ Approved **with owner clarification** (applied) |
| **T-7** | Online is shown as its **own location** ("Online", "Classes held online"), with no Directions | ✅ Approved |

## 15. Implementation notes (Phase 4, Step 4.4, 19 Nov 2026)

How the approved specification was built, and the places where it needed an interpretation. Nothing here adds a feature; items marked **owner** are for the owner to confirm at the visual review.

| # | Note |
|---|---|
| 1 | **Contact and Directions are built (Phase 5, Steps 5.1 and 5.2, 20 Nov 2026).** A real listing's enabled **Contact** button opens the contact sheet (design system amendment G0-16): titled **"Contact {teacher}"** when the teacher's own verified channels are used and **"Contact {center}"** for the center fallback (never the teacher's name), listing **Call** then **WhatsApp** with the verified number exactly as stored beneath each. The sheet opens even for one channel. **Call** only opens the dialer (the app never places a call); **WhatsApp** opens a chat with no prefilled message and, if the WhatsApp application is not available, reports the failure instead of opening a web page. A failed hand-off shows "Couldn't open {phone / WhatsApp / maps}. Try another option." Demo listings keep both buttons disabled with the demo note and have no sheet and no destination, so nothing can be launched for them. The launcher is `UrlLauncherExternalLauncher` (`launchUrl` only, never `canLaunchUrl`). **Directions** (Step 5.2, 20 Nov 2026) is enabled for a real in-person listing whose branch has an address **and a verification record for its own information**; it asks the maps application for **directions to that address, exactly as recorded** (the documented Google Maps directions link with `dir_action=navigate`; the maps application plans the route, the Thanawia app never reads the student's location). Without the Google Maps app the link opens the maps web page in the browser (documented fallback); if nothing can handle it, "Couldn't open maps. Try another option." is shown. An address with no verification record has no Directions button; Online locations never have one; demo listings keep Directions disabled with no destination. No coordinates or addresses are invented. **Not verified:** iOS (Apple Maps is not used; the same link opens Google Maps or the browser there, untested). **Not verified:** how iOS treats the WhatsApp launch mode (no Mac; D7 deferred). **Owner** |
| 2 | **"Offline, saved details" is not built** (§7). Nothing is cached, so offline always shows "You're offline · Check your connection and try again."; the page never claims saved details. |
| 3 | The bookmark is left out (T-1). The detail bar accepts a trailing action for Phase 8. |
| 4 | The photo is always the neutral placeholder until portraits are authorized (D6); it keeps the 2:1 layout and the label "Photo of {name}". |
| 5 | **Back** returns to the previous page; when the profile was opened by a link and nothing is behind it, back goes to Home. |
| 6 | **Action bar placement (T-3)** is decided from the bar's measured height after the first frame, so the bar is sticky for one frame before it moves to the end of the content when it is taller than 35% of the screen. Measured on a Pixel 8: sticky at 393 dp and at 360 dp up to 130% text (about 29% at 360 dp / 130%); at the end of the content at 320 dp / 200%. |
| 7 | **The location sheet opens full height at large text** (§8), even with only two or three rows (design-system option `fillHeightAtLargeText`, used by the location sheet and later by the branch sheet). |
| 8 | A teacher's location card and the "Location" selector change together with the schedule, price, verification line and actions: they are built by one function from one location (`buildSelectedLocation`), so nothing from another location can remain on screen (FR-1, acceptance 2). |
| 9 | With several offerings and no group name, the grades head each block; with neither, the block has no heading. |
| 10 | The screen reader announces "Showing schedule and price for {location}" when the student picks another location; picking the one already shown announces nothing. |
| 11 | **A requested location that is no longer listed is never replaced** (owner review, 19 Nov 2026; the same rule as the center profile, C-5). A link such as `?location=<removed branch>` (or Online for a teacher with no online classes) shows the teacher-level information, the heading "Teaching locations (n)", a selector reading **"Choose a location"** (announced "Location: none selected. Double-tap to choose a location."), and a notice card **"This location is no longer available. Please choose another location."** with a **"Choose a location"** button. No schedule, price, address, verification line or action bar is shown until the student chooses; pull to refresh asks for the same location again and never picks another. A link with no location still follows §4.5 (area, then first). Even a teacher with a single location shows the selector in this state. **Owner** |
| 12 | **Scrolling under the fixed header was checked and is correct** (owner review, 19 Nov 2026). The back bar and the status-bar area are above the scrolling list, which is clipped at the bar's bottom edge; scrolled text is cut at that edge and never painted under the bar or the status bar. Verified on the Pixel 8 screenshots (no ink between the back arrow and the first content row) and by a pixel test with a 50 dp status bar. A hairline under the bar while content is scrolled beneath it would make the cut edge more obvious; it is not added because it is a new visual detail for the owner to approve. **Owner** |

