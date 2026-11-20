# F8 · Branch information in the Center profile: extension of S08 (Gate 1 draft)

| | |
|---|---|
| Status | **BUILT in Phase 5, Step 5.5 (20 Nov 2026) and merged into S08 §16.** Earlier status: **Gate 1 APPROVED by the owner on 19 Nov 2026 (revision 5):** F8 is approved **as an extension of the existing Center profile, with Teachers and Weekly schedule kept alongside Available classes, and no S09 page.** Optional opening information is verified with **test fixtures only** (F8-7). The approved extension is merged into S08 as an amendment when it is built (Step 5.5), which needs its own authorization. No code is approved by this document. |
| Phase | 5, Step 5.0 (documentation only). Built as an amendment to S08 in Step 5.5 after Gate 1. |
| Based on | PRD F8, F9, F10, FR-1, FR-3, FR-4, FR-6, FR-7, FR-13 · approved S07 and S08 · design system · ADR-001 |
| Rule | S08 is an approved specification. **Every change here is an amendment that needs the owner's approval before coding.** On approval it is merged into S08 (a new §16, with §3, §4, §9, §11 and §13 updated) and recorded in S08 §15 when built. |
| File name | Renamed from `S09-branch-details.md`: **there is no S09 screen.** |

---

## 1. Decision record (replaces the earlier option descriptions)

| ID | Decision | Status |
|---|---|---|
| **F8-1** | **Extend the existing S08 Center profile. Do not create a separate Branch Details page.** The earlier options A, B and C are withdrawn; there is no "S09". | **Owner decision, 19 Nov 2026** |
| **F8-2** | Add **optional, verified opening information** for the selected branch, **hidden when unavailable**. | **Owner decision** (content and wording below are proposed) |
| **F8-3** | Add an **Available classes** section for the selected branch in which **each offering shows teacher, subject, applicable grades, group, schedule and verified price when available**, so a student understands a complete offering without piecing together separate lists. Adding grade labels to the existing teacher rows and schedule tiles is **not** sufficient. | **Owner decision** (layout below is proposed) |
| **F8-4** | Switching branches updates everything correctly; nothing from another branch remains (FR-1). | **Owner decision** (checked by the criteria in §9) |
| **F8-5** | Reuse the existing Contact and Directions bar, navigation and design-system components. | **Owner decision** |
| **F8-6** | **Keep the existing "Teachers at this branch" and "Weekly schedule" sections unchanged alongside "Available classes".** The three sections must have distinct purposes and remain usable at large text sizes (§5). | **Owner decision, 19 Nov 2026 (final review)** |
| **F8-7** | **No fictional opening hours in runtime demo data.** The optional opening-information row is verified with isolated test fixtures (§3.3). | **Owner decision, 19 Nov 2026 (final review)** |

## 2. Gap analysis: why the current S08 is not enough

PRD F8: *"address, directions, contact, opening information, all offerings at the branch."*

| F8 element | Today | Gap |
|---|---|---|
| Address, Directions, Contact, verification date | S08 §4.4, §4.7, §4.8. | None in design (Contact and Directions are enabled in Steps 5.1 and 5.2). |
| **Opening information** | Not in the data model (`Branch` has name, area, address, contact channels, verification, sort order) and not in S07 or S08. | **Gap.** |
| **All offerings at the branch** | S08 shows **two disconnected lists**: one row per teacher (name, *main* subject, "From EGP X") and one tile per slot ("{Day} · {time}", "{Subject} · {Teacher}"). **Grades, per-group price and the link between a group, its days and its price appear nowhere together** (S07 shows them, but only after opening a teacher). | **Gap.** A student cannot answer "which class is for my grade, when, and how much?" on this page. |

**Why labels on the existing rows and tiles are not enough.** The data of one offering (teacher, subject, grades, group, slots, price) would still be spread over two lists, with the price only at teacher level and the group only on a tile. The student would have to match a teacher row to tiles and infer which price belongs to which group. The fix is to present **the offering as one unit**.

The data already exists: `BranchTeacher.offerings` carries, per offering **at this branch**, the subject, grades, group label, current slots and verified price. No new repository method is needed.

## 3. Opening information (optional, verified)

### 3.1 What and where
- **Where:** directly under the **address** row in S08 §4.4, for the selected branch. It changes with the branch like the address (FR-1).
- **What:** one information row (the existing info-row component, clock icon): **the text exactly as recorded** for that branch, for example "Open Saturday to Thursday, 4:00–9:00 PM". The app **never composes, translates, reformats or guesses** it.
- **Verified only:** it is shown only when the branch has opening text **and a verification record** for the branch information. Unverified opening text is never shown (FR-4, PRD §9).
- **Hidden entirely** when absent or unverified: no placeholder, no "not available", exactly like a missing address.
- **Last verified:** the existing line "Branch information last verified {date}" (S08 §4.8) covers it; no new date.
- **Screen reader:** "Opening information: {text}", read right after the address.
- Wraps at large text and is never truncated.

```
 Branch  │ Shoubra branch              ⌄
 🗺  Demo address · Shoubra, Cairo
 🕒  {opening information: only if present and verified}
```

### 3.2 Data
`Branch` gains an optional `openingInformation` text. The branch's existing verification record is the verification (S08 §4.8 derives the date). The Supabase column (Phase 7) is nullable.

### 3.3 Demo data and how the row is verified (F8-7, owner decision)

- **No demo branch has opening information.** `openingInformation` is empty for every branch in runtime demo data, so **the row is not visible in the running demo app on either branch**, and no fictional opening hours exist anywhere in `lib/`.
- **Verification uses isolated test fixtures that live in `test/` only**, with clearly fictional text, and never reach `lib/` or demo data:
  - builder tests: text present and branch verified (shown); text present but no verification record (hidden); no text or only whitespace (hidden); the row follows the selected branch;
  - widget tests: S08 rendered from fixture centers at 393/360/320 dp and 100/130/200% text, including a switch between a branch that has opening text and one that does not (the row appears and disappears with nothing left behind);
  - the existing demo-app checks confirm the row is **absent** in the demo (both branches).
- **Gate 2 evidence for this row** is a screenshot of a **test render from a fixture**, labelled as such, because the demo app cannot show it. The Step 5.5 emulator check records that the demo app correctly shows no opening-information row.

## 4. Available classes (new section)

### 4.1 Position and header
Inserted **after "Teachers at this branch" and before "Weekly schedule"**:

1. header information (name, area, description, branch selector, address, opening information)
2. Teachers at this branch (unchanged)
3. **Available classes (new)**
4. Weekly schedule (unchanged)
5. Branch information last verified
6. action bar (unchanged)

Header: **"Available classes"** (`titleLarge`), with **"See all ({n})"** when there are more than **3** classes (expands in place; then "Show fewer"), the same pattern as S08 C-1. Screen reader: "See all 5 classes at this branch" / "Show fewer classes".

### 4.2 The offering card
**One card per offering** (a teacher's class at this branch: one subject, one set of grades, one group). Built only from existing components: the card surface of §7.10 (1-dp border, radius 12, subtle shadow), `titleMedium`/`bodyLarge` text, the info-row component, the price display (§7.12), and the verified line.

```
┌─────────────────────────────────────────────┐
│ Mariam Adel  [Demo]                       ›  │ teacher (titleMedium) + Demo chip
│ English                                      │ subject (primary)
│ 🎓 Secondary 3                               │ applicable grades
│ 👥 Revision group                            │ group (only when the offering has one)
│ 📅 Wednesday · 6:00–8:00 PM                  │ one row per current slot
│ EGP 250 / session                            │ verified price
│ ⟳ Schedule and price last verified 8 Nov 2026│
└─────────────────────────────────────────────┘
```

| Line | Content and rule |
|---|---|
| **Teacher** | Name, Demo chip when demo. **Tap anywhere on the card** opens the **Teacher profile (S07) with this branch pre-selected** (the existing route). Chevron on the right. |
| **Subject** | The **offering's** subject (not the teacher's main subject), in `primary`. |
| **Grades** | The offering's grades, with the existing grades label ("Secondary 2 & 3", "Secondary 1–3"). Always present (an offering has grades). |
| **Group** | The group label when the offering has one ("Regular group", "Revision group"); otherwise no line. (Unlike the schedule tile, the card always shows the group when it exists.) |
| **Schedule** | **Every current slot of this offering**, one row each, "{Day} · {start}–{end}", **Saturday first**, then start time. Expired slots never appear (FR-3). **No current slot:** one row "Schedule not available" (same wording as S07/S08 T-4), and the card stays. |
| **Price** | "EGP X / session" or "/ month", **only when that offering's price has its own verification record** (FR-2, T-4). **Unverified: a neutral "Price not available" line** (the same dashed line S07 §4.7 uses), so the student is never left guessing. When the schedule is also unavailable, no price line. |
| **Verification** | The shared verified line: **"Schedule and price last verified {d MMM yyyy}"** when the schedule and the price shown are verified; otherwise **"Last verified {d MMM yyyy}"**; hidden when there is no date (the S07 rule, S07 §4.10). |

### 4.3 Order and grouping
**Most recently verified teacher first, then teacher name, then group label** (the S08 C-2 ordering extended to groups; no ranking). A teacher with two groups gives two adjacent cards.

### 4.4 Example, from the demo data (expected content)

| Branch | Cards, in order |
|---|---|
| **Shoubra** | **Omar Nabil** · Physics · Secondary 2 & 3 · Sunday · 6:00–8:00 PM, Tuesday · 5:00–7:00 PM · EGP 200 / session · verified 10 Nov 2026<br>**Mariam Adel** · English · Secondary 1–3 · Regular group · Monday · 5:00–7:00 PM · EGP 200 / session · verified 8 Nov 2026<br>**Mariam Adel** · English · Secondary 3 · Revision group · Wednesday · 6:00–8:00 PM · EGP 250 / session · verified 8 Nov 2026<br>**Ahmed Hossam** · Math · Secondary 3 · Tuesday · 4:00–6:00 PM · EGP 250 / session · verified 5 Nov 2026 (collapsed to the first 3, "See all (4)") |
| **Ain Shams** | **Ahmed Hossam** · Math · Secondary 3 · Saturday · 2:00–4:00 PM · EGP 250 / session · verified 5 Nov 2026 (no "See all") |

(Online offerings are not shown: Online is not a branch.)

### 4.5 Empty state
No offerings at the branch: the inline state card used elsewhere on S08: `school_outlined` · **"No classes listed at this branch yet"** · "We're adding verified classes for this branch." The rest of the page (teachers, schedule) follows its own empty states.

## 5. Three sections, three purposes (F8-6, owner decision)

"Teachers at this branch" and "Weekly schedule" **stay exactly as approved in S08** (C-1, C-2, C-6, C-7), beside the new "Available classes". Nothing is added to them: **no grade labels on the teacher rows, no prices or grades on the schedule tiles.** Each section answers one question and shows only its own data:

| Section | The question it answers | What it shows | What it deliberately does not show | Tap |
|---|---|---|---|---|
| **Teachers at this branch** | **Who teaches here?** | Name, main subject, "From EGP X" at this branch | Slots, grades, groups, per-group prices | Teacher profile on this branch |
| **Available classes** (new) | **What exactly is offered, for which grade, when, and for how much?** | Per offering: teacher, subject, grades, group, every slot, verified price, verified date | Other teachers' roster, the day-by-day view | Teacher profile on this branch |
| **Weekly schedule** | **What happens on which day at this branch?** | Every current slot of every teacher, by day (Saturday first), "{Subject} · {Teacher}" | Prices, grades | None (information only) |

The same slot therefore appears in **Available classes** (grouped by offering) and in **Weekly schedule** (grouped by day). **That overlap is deliberate**: one view answers "tell me about this class", the other "what is on Tuesday". Everything else is the same as S08: branch selector and sheet, the unavailable-branch rule (C-5), the action bar, T-3 placement, demo disabling.

### 5.1 Usable at large text sizes

- **Each list is bounded.** Teachers show two rows and Available classes three cards, each with "See all ({n})" / "Show fewer" that expand in place. Weekly schedule shows every slot, as approved (S08 §4.6).
- **Headers wrap.** At large text a section's "See all" wraps below its title (S08 header rule), and titles wrap by word and are never truncated.
- **Each card and row is one focus item** for screen readers, and **each section has its own heading**, so TalkBack and VoiceOver users can move section by section.
- **No horizontal scrolling and no overlap** at any size. At 320 dp and 200% text the action bar moves to the end of the content (T-3), so it never covers a section.
- **Page length is the cost** of three sections. It is accepted by the owner (F8-6); the bounded lists are what keeps it manageable. Gate 2 checks it at 320 dp / 200% text (§9, criterion 9).

## 6. Switching branches and the unavailable branch

- **Everything is built by one function from one branch** (the existing FR-1 rule): the opening row, the classes, the teachers, the schedule and the verified line. A switch replaces all of it; nothing from the previous branch remains, including expanded or collapsed state (the classes list returns to collapsed, like the teacher list).
- The existing announcement becomes **"Showing classes, teachers and schedule for {branch}"**.
- **Requested branch unavailable (C-5):** the notice, the "Choose a branch" selector and **no** opening information, classes, teachers, schedule, address, verification date or action bar, until the student chooses.
- A center whose last branch is gone stays "center not listed".

## 7. Contact, Directions and navigation (reused, not changed)

- **No per-class contact buttons.** Contact center and Directions stay in the existing bar for the selected branch, with the S08 §4.7 rules, the Step 5.1 and 5.2 behavior and demo disabling (Contact and Directions addendum). **Directions require a branch address and the branch's verification record** (addendum, A-6).
- Card tap → Teacher profile with this branch pre-selected (existing route and location parameter). Back returns to S08 with the same branch.

## 8. Accessibility

- "Available classes" is a heading. Reading order: header, address, **opening information**, Teachers, **Available classes**, Weekly schedule, verified line, Contact, Directions.
- **Each card is one focusable item** with a full spoken label, for example: "Mariam Adel, English, Secondary 3, Revision group, Wednesday 6:00 to 8:00 PM, 250 Egyptian pounds per session, last verified 8 November 2026. Demo listing." Unverified price: "…price not available…". No schedule: "…schedule not available…".
- At 320 dp / 200% text every line wraps and nothing is truncated; the bar follows T-3 as before.

## 9. Data, display and tests (informational)

- **Data:** `Branch.openingInformation` (new, optional). Nothing else new: offerings, grades, groups, slots and prices already come with `BranchTeacher.offerings`.
- **Display layer:** `display/center_profile_data.dart` builds the opening line (shown only when present and the branch is verified) and an `AvailableClassData` list (teacher, subject, grades label, group, schedule lines, price display or "not available", verified line, route, spoken label) from the **same selected-branch input** as the rest of the screen.
- **l10n:** `availableClassesTitle`, `seeAllClassesA11y`, `showFewerClassesA11y`, `noClassesAtBranchTitle` / `noClassesAtBranchBody`, `openingInformationA11y`, `branchSwitchedAnnouncement` (new wording), `priceUnavailable` (reused).

**Acceptance criteria (if approved):**
1. For each demo branch the section lists exactly that branch's offerings (§4.4), one card each, with teacher, subject, grades, group (when present), every current slot (Saturday first) and the verified price or "Price not available" (FR-1, FR-2, FR-3). A unit test asserts that nothing from the other branch appears after a switch, in both directions.
2. Opening information appears only for a branch that has it **and** a verification record; it changes with the branch; it is never composed; absence hides the row completely. **No runtime demo branch has any (F8-7); it is verified with `test/` fixtures only (§3.3).**
3. The card's schedule, group and price are those of **that offering** (Mariam's Revision group shows Wednesday and EGP 250, her Regular group Monday and EGP 200).
4. An offering with no current slot shows "Schedule not available" and no price line when the price is also unverified; an unverified price shows "Price not available".
5. Card tap opens the Teacher profile on this branch; back returns to S08 with the same branch.
6. The C-5 unavailable branch shows none of the new content.
7. The list collapses to three with "See all (n)" and resets on a branch switch.
8. **Teachers and Weekly schedule are unchanged** (no grades, prices or groups added); tests assert the teacher rows show only name, subject and price, and the schedule tiles only day, time, subject, teacher and group (as S08).
9. **Distinct purposes and large-text usability (F8-6):** each of the three sections has its own heading and shows only the data in the §5 table; at all nine width and text-size combinations (393/360/320 dp at 100/130/200%), with both lists expanded, every section is reachable by scrolling, nothing overlaps or truncates, there is no horizontal scroll, and at 320 dp / 200% the action bar is at the end of the content.
10. Everything else in S08 still passes its acceptance criteria.
11. Screen-reader labels follow §8.
12. The View has no data access or formatting (ADR-001).
