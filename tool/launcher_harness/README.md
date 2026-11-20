# Launcher harness (test only)

A tiny separate Flutter entrypoint that hands a **fictional** phone number to the
phone's own applications through the app's **real** `ExternalLauncher`
(`UrlLauncherExternalLauncher`), so that the real launch links and the app's real
Android configuration can be seen working (or failing) on an emulator or device,
without putting any fictional contact into the app's demo data.

It belongs to Phase 5, Step 5.1 (Contact/Directions addendum §7, decision A-8). It
is **not part of the app**.

## Run it (by hand only)

```
flutter run -t tool/launcher_harness/main.dart
```

It uses the same Android module, manifest and application ID as the app, so it
replaces the installed app while it runs; install the app again afterwards.

The screen has three buttons:

| Button | What reaches the phone | What it never does |
|---|---|---|
| **Open the dialer** | `tel:+12025550100` to the dialer | Place a call. The dialer only shows the number; a person would have to press Call. |
| **Open a WhatsApp chat (no message)** | `https://wa.me/12025550100`, no text, in the non-browser application mode | Send a message, or open a web page when WhatsApp is missing (that is reported as `failed`). |
| **Ask for directions** | `https://www.google.com/maps/dir/?api=1&destination=1+Example+Street%2C+Exampleville&dir_action=navigate` to the maps application | Look up a real place: the address is made up and matches nothing. |

`+12025550100` is in the range reserved for fiction. A third button asks for directions to a made-up
address (added with Step 5.2).

## Safety conditions and how each is enforced

| Condition (addendum §7.1) | Enforcement |
|---|---|
| Production code cannot import the harness | `test/policy/launcher_harness_isolation_test.dart` fails the build if anything under `lib/` imports, exports or parts anything in `tool/`, if the marker string appears under `lib/`, if the entrypoint or composition root mentions it, if `pubspec.yaml` lists it, or if any app route reaches it. |
| Its marker is absent from release output | `check_apk.py` searches every file of a release APK for the marker `THANAWIA_LAUNCHER_HARNESS_MARKER_7f3c91`. A release build of the harness is the **control**: the marker must be found there, which proves the search works. |
| It never places calls or sends messages | The policy test limits the harness's imports to Flutter, the result type and the launcher; forbids message text, SMS, `tel:` and `Intent` wording; allows no phone number but the fictional one; and checks that no Android manifest in the project names `CALL_PHONE`, `CALL_PRIVILEGED`, `SEND_SMS`, `READ_PHONE_STATE` or `READ_CONTACTS`. `check_apk.py` checks the built manifests. |
| It adds no unrelated dependency | It adds none: its imports are Flutter and app code. The Step 5.1 dependency change is the single `url_launcher` commit; `git diff` of `pubspec.yaml` and `pubspec.lock` after it is empty. |
| It cannot be reached through normal navigation | The policy test opens `/launcher_harness`, `/launcher-harness`, `/harness` and `/tool/launcher_harness` in the running app and requires the "page not found" screen each time. |

## Verification record (20 Nov 2026)

**Automated:** the policy tests (14) and the harness widget tests (6) pass with the
rest of the suite; `flutter analyze` reports no issues.

**Release output**, repeated for the final Step 5.2 code (`flutter build apk --release`, and the same with
`-t tool/launcher_harness/main.dart` as the control):

| APK | Marker found in | Fictional number found in | Call/SMS permission strings in the manifest |
|---|---|---|---|
| App release | **nowhere** | **nowhere** | **none** |
| Harness release (control) | `libapp.so` for arm64-v8a, armeabi-v7a and x86_64 | the same three files | none |

**Android emulator** (Pixel 8 image, Android 15 / API 35, with the Google dialer,
Chrome and Maps installed and **no WhatsApp**):

| Action | Observed |
|---|---|
| Open the dialer | The Google dialer opened with **+1 202-555-0100** entered. Call state stayed idle (`mCallState=0`): **no call was placed**. |
| Open a WhatsApp chat | The harness reported **`WhatsApp: failed`**. The harness stayed in front, and **no browser opened** (no Chrome task): there was no web-page fallback. |
| Ask for directions (Step 5.2, Maps present) | **Google Maps** opened (`MapsActivity`) with the intent `VIEW https://www.google.com/maps/dir/?api=1&destination=1+Example+Street%2C+Exampleville&dir_action=navigate`. The emulator's Maps showed its first-run "Make it your map / Sign in" screen, so what Maps does next with the made-up address was not observed. |
| Ask for directions, Maps disabled, Chrome present | **Chrome** opened: the documented browser fallback to the maps web page. |
| Ask for directions, Maps and Chrome both disabled | The harness reported **`Directions: failed`** and stayed in front: nothing could handle it. (Both packages were re-enabled afterwards.) |

## What this does not prove

- **No physical Android device was used.** The real hand-off to WhatsApp and to maps
  on a phone with those apps is **not tested**. That item stays pending (Phase 5
  plan §2.1).
- **iOS is not tested** (no Mac; the iOS cloud build is deferred, D7). How iOS
  treats the WhatsApp launch mode is not verified.
- The emulator image has Chrome, so the "no web page" result applies to an image
  where a browser exists; it is a real observation, not an assumption.
- It checks the hand-off only. The contact sheet and the ViewModels are covered by
  the widget tests.
