# Addendum to S07 and S08 · Contact and Directions in production (Phase 5): Gate 1 draft

| | |
|---|---|
| Status | **Gate 1 APPROVED by the owner on 19 Nov 2026 (revision 4).** Decisions A-1, A-2, A-3 (rejection and replacement), A-5, A-6, A-7 and **A-8 (the launcher harness and its three safety checks)** are approved; **A-4 (physical device) is decided for now as "emulator only", with the device item PENDING (§7, Phase 5 plan §2.1).** The addendum **adds detail to the approved S07 §4.9 and S08 §4.7 and changes none of their decisions** (T-6, C-4, T-3, DS-1…DS-9). It approves no code: Step 5.1 needs its own authorization. |
| Phase | 5, Step 5.0 (documentation only); built in Steps 5.1 (Contact) and 5.2 (Directions). |
| Based on | PRD F9, F10, FR-6, FR-7, FR-13 · S07 §4.9 · S08 §4.7 · CLAUDE.md hard rules 2 and 5 |
| Not decided here | The package version, native configuration and exact link or intent forms are **verified in Steps 5.1 and 5.2 and recorded in `docs/decisions/dependencies.md` before `url_launcher` is added** (hard rule 5). Nothing below assumes a package behavior that has not been checked. |

---

## 1. What stays exactly as approved

- Who is contacted, the labels ("Contact teacher" / "Contact center"), the note texts, the center fallback and its authorization rule (S07 §4.9, T-6; S08 §4.7, C-4).
- **Demo listings: both buttons visible and disabled, the demo note, and nothing ever opens** (DS-1…DS-9). **Demo data has no contact channels, and none is added to runtime demo data for any purpose** (see §7).
- No button is enabled while its action does not exist; sticky or end-of-content placement (T-3).
- Directions never appear for an Online location.

## 2. The contact sheet (opens from an enabled Contact button)

- **A-1 (owner decision): the sheet always opens, even when there is only one verified channel.** Its title always names who the student is actually contacting.
- A modal bottom sheet (the existing choice-sheet component; full height at large text).
- **Title (owner decision Q1, 20 Nov 2026: it always names the actual recipient, as in the approved S07 and S08):** **"Contact {teacher}"** when the teacher's own channels are used; **"Contact {center}"** on the Teacher profile for a center fallback (S07 §4.9) and on the Center profile for the center's main channels (S08 C-4); **"Contact {center} · {branch}"** on the Center profile for the selected branch's channels (S08 §4.7). A center's number is never presented as the teacher's own. (This corrects the first draft of this addendum, which gave the S08 wording for both screens.)
- **Rows:** only **verified** channels, in this order: **Call**, **WhatsApp** (at most one per kind).
  - **A-2 (owner decision): each row shows the phone number beneath the action label** (`bodyMedium`, secondary), in the stored international format ("+20 …"), so the student sees which number will be used.
  - Tapping a row **closes the sheet and starts the action**.
- **No channels at all:** no button and the existing note (never an empty sheet).
- **Screen reader:** each row is one button whose label gives the action and the number (for example "Call, followed by the number"); the sheet is modal, and focus returns to the Contact button on close.

## 3. What each action does

| Action | Behavior |
|---|---|
| **Call** | Hands the number to the phone's dialer. **The student still presses Call**: the app never places a call. |
| **WhatsApp** | **A-5 (owner decision): opens a chat to the number with no prefilled message.** The app never writes on the student's behalf. If WhatsApp is not installed, the platform's fallback applies; if nothing can handle the link it is a failure (§5). |
| **Directions** | **Requests directions to the destination, not a place search.** The branch is the **destination of a route request** in the maps app, where the platform and app support it; the maps app then plans the route from the device's location under its own permissions (the Thanawia app never reads the student's location). Where a platform cannot express a route request, the fallback is to open the destination in the maps app, and that limitation is recorded in the Step 5.2 report. The exact link or intent for each platform is chosen and verified in Step 5.2. |

**Directions eligibility (A-6, owner decision: "a verified branch address until coordinates are available").**
- Directions are offered only when the branch has **an address and a verification record for the branch's own information** (the same record that gives S08 §4.8 its date). A branch with an address but no verification has **no Directions button**, like a branch with no address (FR-4, PRD §9).
- **This tightens the current builder** (today an address alone enables Directions); the change is made in Step 5.2 with tests.
- The destination text is the **verified address exactly as recorded**.
- **When verified coordinates exist** (the Phase 7 schema), they are preferred over the address text. No coordinates are invented or geocoded by the app.
- Demo branches stay disabled (DS-1…DS-9) regardless.

**Status (Step 5.2, 20 Nov 2026): built.** Link: `https://www.google.com/maps/dir/?api=1&destination=<address>&dir_action=navigate` (Google Maps URLs, the documented format; `destination` is the verified address exactly as recorded, percent-encoded so it cannot add parameters; no `travelmode`, so the maps application offers the relevant modes), opened with `LaunchMode.externalApplication`. Google documents that `dir_action=navigate` launches turn-by-turn navigation or route preview and is ignored where unavailable, and that on Android and iOS the link opens the Google Maps application if installed and otherwise the maps web page in the browser. **Recorded limitations:** (1) where the Google Maps app is absent the browser web map opens (accepted, per this section); (2) Apple Maps is not used because its link format could not be verified, so on iOS the same link opens Google Maps or the browser; **iOS is untested**; (3) a destination that is blank, longer than 500 characters or contains control characters is never turned into a link. Directions eligibility now requires the address **and** the branch's verification record (enforced in both builders, with tests).

**Whether a pre-check ("can this be opened?") is used** is decided in Steps 5.1 and 5.2 after verification. Preference: **no pre-check**; attempt the launch and treat a refusal as a failure, so the app needs the fewest native permissions and queries.

## 4. Privacy: what leaves the app, and to whom

The corrected statement (it replaces the earlier wording that implied nothing is passed on):

> When a student taps Call, WhatsApp or Directions, **the phone number or destination address they selected is handed to the external application they use** (the phone dialer, WhatsApp, or a maps app). That application then handles it under its own privacy terms. The Thanawia app itself does not log, store or transmit the number or address anywhere else, and **it passes no information about the student** (no name, grade, education system, track, area or location) to those applications.

- **Call:** the number goes to the dialer. **WhatsApp:** the number goes to WhatsApp, which may record that a chat was opened with it. **Directions:** the destination address goes to the maps app, which may use the device location and its own history under its own permissions.
- These hand-offs are the student's explicit action, and the sheet shows the number first (A-2). Directions show no number and are one tap on a clearly labelled button.
- The in-app privacy notice (Phase 12) must state this plainly.
- **Not logged, not cached, no analytics in Phase 5.** A later phase may add consent-aware funnel events (contact taps) with their own approval and wording.
- A channel number is validated at model level (international format, 8–15 digits), so no malformed link can be built.

## 5. Failure and feedback

- **Any action that cannot open** shows the S07 §4.9 snackbar: **"Couldn't open {app}. Try another option."**, where {app} is **"phone"**, **"WhatsApp"** or **"maps"**. The sheet is already closed; the student can reopen it.
- While an action is starting, the tapped row or button ignores a second tap.
- **Offline:** calls and WhatsApp hand over to other apps; maps may not load; the same message covers a refusal. No separate offline message.

## 6. Where this is implemented (informational)

- An `ExternalLauncher` interface (open phone, WhatsApp, directions), with the `url_launcher` implementation and a **fake for automated tests**, injected at the composition root. Views never call a launcher: the ViewModel's intent does.
- The display builders already decide hidden, enabled or disabled; Step 5.1 adds the sheet rows (number included), and Step 5.2 adds the verification condition for Directions.
- New l10n keys: `contactSheetTitleTeacher`, `contactSheetTitleCenter`, `couldntOpenApp`, `appNamePhone` / `appNameWhatsApp` / `appNameMaps`. Existing: Call, WhatsApp, Contact teacher, Contact center, Directions, the demo notes.

## 7. Testing without fabricating real-world data

**Automated tests (unit and widget).**
- Link and intent construction, channel ordering, the teacher-versus-center title, the number shown in each row, every enabled, disabled and hidden combination (including Directions with an address but no verification).
- Widget tests with the **fake launcher**: the sheet always opening (A-1), each row, the failure snackbar, no double launch, and that **demo listings never reach the launcher**.
- Test fixtures use obviously fictional values **inside the tests only**; nothing fictional is added to `lib/` or to runtime demo data.

**A-3 (owner decision: rejected).** The earlier proposal, a **temporary runtime override that put a fictional contact channel into a demo listing**, is **withdrawn**. **No fictional contact channel enters runtime demo data, even temporarily.**

**Replacement: an isolated, test-only native launcher harness** (specified here, built in Step 5.1 after Gate 1).

| Aspect | Specification |
|---|---|
| **Purpose** | Confirm on a real Android runtime (the emulator now; a physical device only if the owner obtains one, A-4) that the **real `ExternalLauncher`** and the **app's real native configuration** actually hand a number or address to the platform, and that an unhandled hand-off is reported as a failure. It does **not** test the contact sheet or ViewModels (the widget tests do). |
| **Where it lives** | **Outside `lib/`**: a separate Dart entrypoint under a `tool/` folder (for example `tool/launcher_harness/main.dart`), started manually with `flutter run -t tool/launcher_harness/main.dart`. It uses **the same Android module, manifest and queries as the app**, so it exercises the real native setup. |
| **Isolation** | Not imported by anything in `lib/`, `test/` or the app's entrypoint; **a policy test fails the build if any file under `lib/` imports `tool/`**; the shipped app and the release build never reference it. It is not run by CI and not part of the app's routes. |
| **What it shows** | A minimal screen with three buttons (Call, WhatsApp, Directions) that call the real launcher with **fixed fictional inputs** and print the result (success or the failure the app would show). |
| **Inputs** | A phone number from the **fictional range reserved for fiction** (for example +1 202 555 0100: it opens the dialer, which only displays it; **no call is placed unless the person presses Call**) and a fictional address ("1 Example Street, Exampleville"). **No real number or address, no Egyptian number, and no value taken from demo or real listings.** |
| **Data** | It imports **no demo data, no repositories and no listings**, and creates **no `ContactChannel` or listing**. |
| **Dependencies** | **None added.** It does not use `integration_test` (that package would need its own verification and approval). |
| **Evidence** | Results are recorded in the Step 5.6 closure document **as a separate section from the automated tests**, stating the device used. |
| **Limits** | It cannot show WhatsApp installed or a real maps route unless the device has those apps. |

### 7.1 Conditions for the harness (A-8: approved in principle, subject to verification)

The owner approved the isolated `tool/` harness **in principle**. Step 5.1 is not complete, and the harness is not accepted, until **all three** of the following are demonstrated and recorded in the Step 5.1 report:

1. **Production code cannot import the harness.**
   - A policy test fails the build if any file under `lib/` (or the app's entrypoint) imports anything under `tool/`.
   - A **release build is made and its output checked** for a unique marker string that exists only in the harness; the marker must be absent.
   - The harness is not listed in `pubspec.yaml` assets, routes, or any provider.
2. **It never places calls or sends messages.**
   - **Call** only passes a `tel:` number to the dialer, which displays it; **the person must press Call**. **WhatsApp** only opens a chat with **no prefilled text** and has no send action. Directions only open a route screen. The harness never automates taps in another application.
   - The merged Android manifest is checked and **must not contain** the call-placing permission (`CALL_PHONE`) or SMS-sending permission (`SEND_SMS`); the harness requests no permission at all.
   - Inputs are only the fictional values in §7; no real number, address or person.
3. **It adds no unrelated dependency.**
   - The `pubspec.yaml` and `pubspec.lock` changes for Step 5.1 are reviewed: **only `url_launcher` (approved first, in its own commit) and its own transitive packages**, nothing added for the harness; no `integration_test`, no test-automation or device-control package.
   - The harness imports only app code and already-approved packages.

If any condition cannot be met, the harness is not built, and the Step 5.1 report says so and proposes an alternative for the owner's decision.

**Status (20 Nov 2026, Step 5.1):** the harness is built (`tool/launcher_harness/`) and all three conditions are met and recorded in `tool/launcher_harness/README.md`: a policy test enforces the isolation, release output of the app does not contain the harness marker (the harness build is the control that does), the manifests contain no call or SMS permission, and the dependency change is the single approved `url_launcher` commit. **Emulator only** (Android 15 image with a dialer and a browser, no WhatsApp): the dialer opened with the fictional number and no call was placed; the WhatsApp hand-off reported failure without opening a web page. **No physical device and no iOS testing is claimed** (A-4 stays pending; D7 deferred).

**A-4 (decided for now: emulator only; physical-device verification PENDING).** The owner has an **Android emulator only** today and **may obtain a physical Android phone later**.
- **Phase 5 uses the emulator** for development, automated checks, manual UI verification and the supported harness checks (the harness runs on the emulator).
- **No document may say a physical device was tested** unless one was. The Step 5.6 closure states exactly what ran: automated tests and the harness on the emulator, and the harness on a physical device **only if one is provided and used**.
- **The physical-device item is an explicit PENDING acceptance item in Step 5.6** (Phase 5 plan §2.1): Contact (Call, WhatsApp) and Directions on a physical Android device. **It is not silently waived.** If no device is available at Step 5.6, the closure report says in plain words that the real hand-off to the dialer, WhatsApp and maps was **not tested on a device** and **asks the owner for a separate closure decision.**
- **No real calls, no messages sent, no fictional contacts in runtime demo data**, on the emulator or any device. Release-readiness items depending on a device (Phase 11 device QA) stay open.

## 8. Decisions (full text)

| ID | Decision | Status |
|---|---|---|
| **A-1** | Contact **always** opens the verified-channel sheet, even with one channel, so the title always names who is being contacted. | **Owner decision, 19 Nov 2026** (applied §2). |
| **A-2** | The sheet shows the **phone number beneath each action**. | **Owner decision, 19 Nov 2026** (applied §2). |
| **A-3** | The **temporary runtime demo-data override** for manual testing is **rejected**. Replaced by an **isolated, test-only native launcher harness** that adds no fictional contact channel to runtime demo data (§7). | **Owner decision (rejection), 19 Nov 2026.** The harness design in §7 is approved at Gate 1 (see A-8). |
| **A-4** | **Physical Android device:** the owner has an emulator only and may obtain a phone later. Phase 5 uses the emulator; the physical-device item is **PENDING** in Step 5.6 and is not waived; if no device exists then, the limitation is reported and the owner makes a separate closure decision. | **Owner decision, 19 Nov 2026** (emulator only for now). **Device verification remains pending. No device testing may be claimed.** |
| **A-5** | **WhatsApp opens with no prefilled message.** | **Owner decision, 19 Nov 2026.** |
| **A-6** | **Directions use a verified branch address** until verified coordinates exist, **and request directions to the destination**, not a place search. Directions require the branch's address **and** its verification record (§3). | **Owner decision, 19 Nov 2026**; the "directions, not search" and verification conditions are the owner's wording, applied in §3. |
| **A-7** | **Corrected privacy wording (§4):** the selected number or address is passed to the external app. | **Owner correction, 19 Nov 2026**, applied. |
| **A-8** | The harness is a separate entrypoint under `tool/`, run manually, with a policy test that `lib/` never imports it, and with no unrelated dependency (§7, §7.1). | **Approved by the owner (Gate 1, 19 Nov 2026), including its three safety checks** (§7.1), which are acceptance conditions for Step 5.1: production code cannot import it, it never places calls or sends messages, and it adds no unrelated dependency. |
