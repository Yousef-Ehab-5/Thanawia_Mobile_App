# Dependency record

Every package in `pubspec.yaml` is listed here with its verification (CLAUDE.md, hard rule 5). A package is added only after this check **and** owner approval.

**Toolchain (pinned):** Flutter 3.44.6 stable · Dart 3.12.2. Do not upgrade without owner approval.

## Runtime dependencies

| Package | Version | Why it is needed | Publisher / source | License | Android + iOS | Native permissions / config | Approved |
|---|---|---|---|---|---|---|---|
| `flutter_localizations` | SDK | English localization delegates (Material, Cupertino, widgets); lets every UI string come from `lib/l10n/app_en.arb` | Flutter SDK | BSD-3-Clause | ✅ | None | P3-4, 14 Nov 2026 |
| `intl` | 0.20.2 (exact) | Message formatting for generated localizations; date and number formatting. **Pinned by `flutter_localizations`**: 0.20.3 is not compatible with Flutter 3.44.6 | dart.dev (Dart team) | BSD-3-Clause | ✅ | None | P3-4, 14 Nov 2026 |
| `flutter_riverpod` | 3.5.0 (exact) | State management **and** dependency injection (ADR-001): ViewModels, repository providers, composition root, test overrides | dash-overflow.net (Riverpod author, verified publisher) · published 6 Nov 2026 · 140/140 pub points | MIT | ✅ | None (pure Dart) | P3-4, 14 Nov 2026 |
| `go_router` | 18.1.4 (exact) | Declarative navigation: 4-tab shell with per-tab back stacks, route IDs between features, deep links (password reset, QR links later) | flutter.dev (Flutter team, verified publisher) · published 9 Nov 2026 · 150/150 pub points · requires Flutter ≥ 3.44.0 | BSD-3-Clause | ✅ | None (pure Dart) | P3-4, 14 Nov 2026 |
| `url_launcher` | 6.3.3 (exact) | Hands a verified phone number (dialer), a WhatsApp chat or a destination address (maps) to the phone's own applications: Contact (Step 5.1) and Directions (Step 5.2), S07/S08 and the Contact/Directions addendum. Only `launchUrl` is used, **never `canLaunchUrl`** (it returns false in cases where launching works) | flutter.dev (Flutter team, verified publisher) · published 2 Oct 2026 · 160 pub points · 8.19k likes · needs Dart ^3.11.0 and Flutter ≥ 3.41.0 | BSD-3-Clause | ✅ (Android SDK 24+, iOS 13.0+; the project is at minSdk 24 and iOS 13.0) | **No manifest or Info.plist entries are needed** because `canLaunchUrl` is not used (Android `<queries>` and iOS `LSApplicationQueriesSchemes` apply only to it). **No `CALL_PHONE` or `SEND_SMS`**: the merged debug manifest was checked and adds none (only the existing debug `INTERNET`). The plugin declares one non-exported `WebViewActivity`; the app never launches in-app web views. **Needs the build setting recorded below** | Owner, 20 Nov 2026 (Step 5.1) |
| `shared_preferences` | 2.5.6 (exact) | Keeps the student's study details (grade, education system, academic track, area) on the device and restores them after a restart (Step 5.3, S03 §9, S3-18). Only the **`SharedPreferencesAsync`** API is used (the legacy cached API is documented as to be deprecated). One key holds one versioned record | flutter.dev (Flutter team, verified publisher) · published 5 Oct 2026 · 160 pub points · 10.6k likes · needs Dart ^3.11.0 and Flutter ≥ 3.41.0 | BSD-3-Clause | ✅ (Android SDK 24+, iOS 13.0+; the project is at minSdk 24 and iOS 13.0: **no increase**) | **No permission, manifest or Info.plist change** (the merged debug manifest is the same as before: `INTERNET` in debug only, the same `PROCESS_TEXT` query). **Native code:** on Android the implementation (`shared_preferences_android` 2.5.5) uses the `jni` package and Jetpack DataStore, so the APK gains two native libraries, `libdartjni.so` and `libdatastore_shared_counter.so`; the NDK 28.2 and CMake 3.22.1 that were already installed build them without any Gradle change. **The plugin documents that there is no guarantee a write has reached the disk after it returns and that it must not hold critical data:** the design therefore validates every value again after each restart (S03 §9) and never claims an atomic or durable write. Data is not encrypted: it holds only grade, system, track and area IDs, never a name, contact or location | Owner, 20 Nov 2026 (Step 5.3) |
| `supabase_flutter` | 2.18.3 (exact) | The real backend client (step B7): accounts (sign up, sign in, sign out, password reset) through Supabase Auth, and the student's profile as a row in the PostgreSQL table `student_profiles`, protected by Row Level Security. Used only by `SupabaseAuthRepository`; every screen reaches it through the `AuthRepository` interface (ADR-001) | supabase.io (verified publisher) · published 12 Oct 2026 · 150/160 pub points · 991 likes · needs Dart ≥ 3.9 and Flutter ≥ 3.35 (met by the pinned 3.44.6) | MIT | ✅ (Android and iOS listed on pub.dev; the plugin set also lists web, windows, linux and macos, which the project does not build) | **No permission or manifest change was made.** The package adds `INTERNET` use that the app already declares in debug; **a release build still needs the `INTERNET` permission, which the Flutter template adds in the main manifest only for debug: it must be checked before any release (Phase 11).** It brings `app_links` (deep links) which stays unused until password-reset and email-confirmation links are handled (a later step). The sign-in session is stored on the device by the package (in `shared_preferences`, which is already a dependency). Only the **publishable (public) key** goes into the app, from a git-ignored file; the service-role key never does | Owner, 24 Nov 2026 (instruction to build real accounts, with Supabase as the recommended backend) |
| `flutter_secure_storage` | 11.2.0 (exact) | Keeps the sign-in session (including the refresh token) and the PKCE code verifiers in the Android Keystore / iOS Keychain instead of the plain `shared_preferences` file (authentication completion phase, S3, security review finding 9). Used only by `lib/data/auth/secure_auth_storage.dart`, through the `SecretStore` interface so tests use a fake | steenbakker.dev (publisher) · published 16 Sep 2026 · 160/160 pub points · 4,512 likes · needs Dart ≥ 3.8 and Flutter ≥ 3.19 (met by 3.44.6) | BSD-3-Clause | ✅ Android (minSdk 24 in the plugin repository, the project's is 24) and iOS; the package also lists linux, web, windows and macOS, which the project does not build | **No permission added.** Android: RSA-OAEP wrapping an AES-GCM key held through the Keystore (plugin default), `resetOnError: true`; depends on Google Tink (`tink-android`). iOS: Keychain, accessibility `first_unlock_this_device` (not synced to iCloud, not restored on another device). Android Auto Backup is disabled in the manifest (`allowBackup=false` plus Android 12 extraction rules) so the encrypted file is not backed up. The dry run and the install resolved **18 packages added, none changed**. **iOS behaviour is unverified until the first cloud iOS build** (no Mac) | Owner approved 25 Nov 2026; standing authorization of 25 Nov 2026 |

| `http` (dev dependency) | 1.6.0 (exact) | Test-only fake network layer for the catalog REST client test (`test/data/listings/supabase_catalog_source_test.dart`). Already locked as a transitive package of `supabase_flutter`; declaring it as a dev dependency downloads nothing new | dart.dev (Dart team, verified publisher) · BSD-3-Clause | ✅ | none (tests only, not shipped) | engineering decision, 25 Nov 2026 |
| `crypto` (dev dependency) | 3.0.8 (exact) | Test-only: signs HS256 tokens with the **local** test secret so the local-database tests can act as a given student, operator or service role (`test/supabase_integration/local_rest.dart`). Already locked as a transitive package of `flutter_riverpod`; declaring it downloads nothing new (the add command first proposed 3.0.7, re-pinned to the locked 3.0.8) | dart.dev (Dart team, verified publisher) · BSD-3-Clause | ✅ (pure Dart) | none (tests only, not shipped) | engineering decision, 26 Nov 2026 |

### Center Dashboard (`apps/center_dashboard`, Flutter Web, ADR-002)

| Package | Version | Why | Source | License | Notes | Approved |
|---|---|---|---|---|---|---|
| `thanawia` | path `../..` | The student app's data layer and design system, reused (ADR-002) | this repository | — | — | ADR-002, 27 Nov 2026 |
| `flutter_riverpod`, `supabase_flutter` | 3.5.0, 2.18.3 (same pins as the root) | State and DI; the backend client | as above | as above | Web platform only | ADR-002, 27 Nov 2026 |
| `web` | 1.1.1 (exact) | Browser APIs for the photo file dialog (`lib/ui/browser_image_picker.dart`). **Already locked** as a transitive package of `supabase_flutter`; declaring it changed only its listing in `pubspec.lock` (transitive to direct), nothing was downloaded. Chosen over a file-picker plugin, which would add a new third-party package | dart.dev (Dart team, verified publisher) | BSD-3-Clause | Imported only from `main.dart`; tests use a fake picker | engineering decision, 27 Nov 2026 |

### Shared dashboard kit and Teacher Dashboard (`packages/thanawia_dashboard_kit`, `apps/teacher_dashboard`, 28 Nov 2026)

No new third-party package. The kit (sign-in screen, page layout, brand mark, fonts, image picking, load failures) was extracted from the Center Dashboard (ADR-002, decision 2) and depends on `thanawia` (path), `flutter_riverpod` 3.5.0 and `web` 1.1.1, the same pins as above. The Teacher Dashboard depends on `thanawia`, the kit, `flutter_riverpod` 3.5.0 and `supabase_flutter` 2.18.3. Verified: `flutter pub get`, `flutter analyze` (0 issues) and the tests of all three projects.

### Admin Dashboard (`apps/admin_dashboard`, 28 Nov 2026)

No new third-party package. It depends on `thanawia` (path), `thanawia_dashboard_kit` (path), `flutter_riverpod` 3.5.0 and `supabase_flutter` 2.18.3, the same pins as the other dashboards. Two-step verification uses the MFA API already inside `supabase_flutter` (gotrue 2.27.3: `auth.mfa.enroll`, `challengeAndVerify`, `listFactors`, `getAuthenticatorAssuranceLevel`). Verified: `flutter pub get`, `flutter analyze` (0 issues), `flutter test` (29), a web build and the hosted journey.

### Dashboard kit: account activation (pre-launch refinement, 30 Nov 2026)

No new third-party package. `packages/thanawia_dashboard_kit` now also depends directly on `supabase_flutter` 2.18.3 (the same exact pin as the root and all three dashboards, already in every lock file), for the shared "Activate your account" step (`lib/account_activation.dart`: create or open the account with `auth.signUp` / `signInWithPassword`, then the dashboard redeems its invitation). Nothing was downloaded; no permission, manifest or platform change. Verified: `flutter pub get`, `flutter analyze` (0 issues) and `flutter test` of the kit and of the three dashboards.

**Exact pins:** `flutter pub add` wrote exact versions. They are kept on purpose: upgrades happen only as a reviewed change.

### Indirect (transitive) packages brought in

Not chosen directly; they come with the packages above and are locked in `pubspec.lock`.

| Brought in by | Packages |
|---|---|
| `flutter_riverpod` / `riverpod` | `riverpod` 3.5.0, `state_notifier` 1.0.0, `listen` 1.0.1, `uuid` 4.6.0, `material_ui` 1.2.0, `crypto` 3.0.8, `fixnum` 1.1.1 |
| `go_router` | `logging` 1.3.0, `cupertino_ui` 1.0.2, `material_ui` 1.2.0, `flutter_web_plugins` (SDK) |

`flutter_web_plugins` is an SDK library that `go_router` always imports; it does **not** add the web platform (the project has only `android/` and `ios/`).

| Brought in by | Packages (all locked in `pubspec.lock`, verified 20 Nov 2026: 10 additions, no existing package changed, SDK constraints unchanged) |
|---|---|
| `supabase_flutter` | **24 packages added, none changed** (dry run and install, 24 Nov 2026): `supabase` 2.16.5, `gotrue` 2.27.3, `postgrest` 2.9.1, `realtime_client` 2.13.2, `storage_client` 2.8.1, `functions_client` 2.7.1, `supabase_common` 0.1.2, `http` 1.6.0, `http_parser` 4.1.2, `web_socket` 1.0.1, `web_socket_channel` 3.0.3, `app_links` 7.2.2 and its linux/web/platform_interface packages, `passkeys_platform_interface` 2.11.0, `dart_jsonwebtoken` 3.4.1, `pointycastle` 4.0.0, `convert`, `mime`, `typed_data`, `json_annotation`, `yet_another_json_isolate`. Realtime, storage and functions clients are present but unused until a later step. |
| `flutter_secure_storage` | **18 packages added, none changed** (25 Nov 2026): `flutter_secure_storage_darwin` 0.4.3, `_linux` 3.0.3, `_platform_interface` 2.1.1, `_web` 2.1.1, `_windows` 4.2.2, `jni_flutter` 1.1.0, `path_provider` 2.1.6 with `path_provider_android` 2.3.1 and `path_provider_foundation` 2.6.0, `objective_c` 9.5.0, `win32` 6.4.0, `yaml` 3.1.4, `pub_semver` 2.2.1, `hooks` 2.0.2, `code_assets` 1.2.1, `record_use` 0.6.0, `ffi_leak_tracker` 0.1.2. The linux, web and windows implementations are not used by this Android and iOS project. |
| `shared_preferences` | **18 packages added, none changed** (verified 20 Nov 2026; SDK constraints unchanged): `shared_preferences_android` 2.5.5 (needs Dart ^3.12.0 and Flutter ≥ 3.44.0, like `url_launcher_android`: exactly the pinned Flutter at its minimum), `shared_preferences_foundation` 2.5.7, `shared_preferences_platform_interface` 2.4.2, `jni` and `jni_util` (Android native bridge), `ffi`, `file`, `args`, `package_config`, `platform` 3.2.0, and the `shared_preferences_linux` 2.4.1, `_windows` 2.4.1, `_web` 2.4.3, `path_provider_linux`, `path_provider_windows`, `path_provider_platform_interface`, `xdg_directories` implementations, of which the last seven are **not used** (the project has only `android/` and `ios/`). |
| `url_launcher` | `url_launcher_android` 6.3.35 (needs Dart ^3.12.0 and Flutter ≥ 3.44.0, i.e. exactly the pinned Flutter at its minimum), `url_launcher_ios` 6.4.2, `url_launcher_platform_interface` 2.3.2, `plugin_platform_interface` 2.1.8, and the `url_launcher_linux` 3.2.3, `url_launcher_macos` 3.2.6, `url_launcher_windows` 3.1.6, `url_launcher_web` 2.4.3 and `web` 1.1.1 implementations. The last five are **not used**: the project has only `android/` and `ios/`, and no platform is added. |

## Bundled assets

| Asset | Version | Why | Source | License | Files |
|---|---|---|---|---|---|
| **Inter** typeface | 4.1 | Approved typeface (Gate 0, design system §2); bundled so it works offline with no runtime download | Official release `Inter-4.1.zip` from github.com/rsms/inter (33,707,794 bytes, SHA-256 `9883FDD4A49D4FB66BD8177BA6625EF9A64AA45899767DDE3D36AA425756B11E`) | SIL Open Font License 1.1 (`assets/fonts/inter/LICENSE.txt`, shipped with the app) | Static TTFs from `extras/ttf/`: Regular 400, Medium 500, SemiBold 600, Bold 700, ExtraBold 800 (≈ 2 MB total) |

Only these five weights are bundled, matching the design system's type scale. The variable font and italics are not included.

## Dev dependencies

| Package | Version | Why | Source |
|---|---|---|---|
| `flutter_test` | SDK | Unit and widget tests | Flutter SDK |
| `flutter_lints` | ^6.0.0 | Base lint set (stricter rules in `analysis_options.yaml`) | flutter.dev (Flutter template) |

## Considered and not added

| Package | Decision | Date |
|---|---|---|
| `clock` (Dart team) | Not added. ADR-001 named it as a candidate for the injected clock. A two-method interface in `lib/core/clock.dart` (`SystemClock`, `FixedClock`) covers the need without a dependency. | Phase 3 Step 6, 17 Nov 2026 |

## Build configuration exceptions

Hard rule 8 forbids Gradle/Kotlin workarounds unless a reproduced failure proves them necessary. One is recorded, **approved by the owner on 20 Nov 2026**.

| Setting | Where | Why |
|---|---|---|
| `kotlin.incremental=false` | `android/gradle.properties` | **Evidence:** after adding `url_launcher`, `flutter build apk --debug` failed three times, including after stopping the Gradle daemon, in `:url_launcher_android:compileDebugKotlin` with `IllegalArgumentException: this and base files have different roots: C:\Users\…\Pub\Cache\hosted\pub.dev\url_launcher_android-6.3.35\… and D:\Thanawia_app\…`. The Kotlin incremental compiler cannot relate source files on two drives (pub cache on `C:`, project on `D:`). The follow-on errors in the log ("storage already registered", "could not close incremental caches") are consequences. **Fix check:** the same build with the equivalent command-line argument `--android-project-arg=kotlin.incremental=false` succeeded. **Cost:** slower incremental Kotlin builds. **Scope:** this is the only Gradle setting changed. It can be removed if the pub cache and the project ever share a drive. |

## Verification log

- **14 Nov 2026 approval / 17 Nov 2026 install:** `flutter pub add … --dry-run` resolved all planned packages against Flutter 3.44.6 / Dart 3.12.2 with exit code 0 before anything was installed.
- **Generated localization code** (`lib/l10n/generated/`) is committed, so the project analyzes and builds on a fresh clone without running `flutter gen-l10n` first. Regenerate with `flutter gen-l10n` after editing `app_en.arb`.
- **20 Nov 2026 (Step 5.1):** `url_launcher` 6.3.3 resolved against Flutter 3.44.6 / Dart 3.12.2 (`pub add --dry-run`, then the real add). `pubspec.lock` gained 10 packages and lost or changed none. An Android debug APK builds with the setting above, and its merged manifest contains no `CALL_PHONE` or `SEND_SMS`. Adding or resolving a plugin makes the tool regenerate `lib/l10n/generated/` with CRLF line endings; the committed files stay LF, so they are restored (or re-normalized after `flutter gen-l10n`) before every commit.
- **20 Nov 2026 (Step 5.3):** `shared_preferences` 2.5.6 resolved against Flutter 3.44.6 / Dart 3.12.2 with exit code 0. `pubspec.lock` gained 18 packages and lost or changed none; SDKs unchanged. The Android debug APK builds (about 2 minutes; one earlier attempt failed once in `:app:packageDebug` with `!zip.isFile()` and succeeded on an immediate retry after stopping the Gradle daemon: a transient incremental-build error, not a dependency problem). Merged manifest: minSdk 24, no new permission, no new query. Native libraries added to the APK: `libdartjni.so`, `libdatastore_shared_counter.so`.

## Brand Identity V1.0 (8 Dec 2026)

| Package | Version | Why | Source | License |
|---|---|---|---|---|
| `flutter_svg` (in `packages/thanawia_brand`) | 2.5.1 (exact) | Draws the supplied logo SVGs without altering their geometry | pub.dev; repository `flutter/packages` (`third_party/packages/flutter_svg`) | MIT |

Checks: pure Dart, **no native code, permission, manifest or Info.plist change**; requires Dart ^3.12 and Flutter >=3.44, which match the pinned toolchain; a dry run added eight pure-Dart packages (`flutter_svg`, `cli_util`, `path_parsing`, `petitparser`, `vector_graphics`, `vector_graphics_codec`, `vector_graphics_compiler`, `xml`) and changed none. Not paid, no account. `thanawia_brand` itself is a path dependency of all four applications.

**Fonts (bundled files, not packages):** Lexend v1.008 (`googlefonts/lexend`) and Readex Pro v1.205 (`ThomasJockin/readexpro`), static 400, 500 and 600, SIL Open Font License 1.1; the license files ship with them and appear on the licenses page. **Inter was removed.**

## QR tickets (2 Dec 2026)

| Package | Version | Why | Source |
|---|---|---|---|
| `qr_flutter` | ^4.1.0 (resolved 4.1.0; depends on `qr` 3.0.3) | Draws the student's ticket QR code (My Ticket screen). The app only **draws** the text the server signs; it never creates, signs or checks a ticket. | pub.dev; repository `theyakka/qr.flutter`; license BSD-3-Clause (the `qr` package: MIT) |

Checks (2 Dec 2026): pure Dart `CustomPainter` rendering, so it has **no native code, no permission and no manifest or Info.plist change**; Android and iOS both work. `pub add --dry-run` then the real add resolved against Flutter 3.44.6 / Dart 3.12.2 (two dependencies added, none changed). **Maintenance note:** 4.1.0 is the latest 4.x and releases are infrequent; the code is small and the QR payload is plain text, so the package can be replaced by `qr` plus a small painter without touching any other layer. Not paid, no account.

The Center Dashboard reads QR codes in the browser with **jsQR 1.4.0** (Apache-2.0, vendored at `apps/center_dashboard/web/vendor/jsQR.js` with its license; nothing is fetched at run time). It is not a Dart dependency.

## Brand icons for teacher links (9 Dec 2026)

| Package | Version | Why | Source |
|---|---|---|---|
| `simple_icons` | 16.23.0 (pinned) | The logos of Facebook, WhatsApp, Instagram, YouTube, TikTok, Telegram, Google Classroom, Moodle and Zoom on the teacher profile | pub.dev, publisher `teavelopment.com`; repository `jlnrrg/simple_icons`; license CC0 1.0 (read in the package) |

Checks (9 Dec 2026): an icon font and constants only, so **no native code, permission or manifest change**; Android, iOS and web. Added one package and changed no other (Flutter 3.44.6 / Dart 3.12.2); published 7 June 2026; pub.dev 150 of 160 points. Release builds keep only the glyphs used (icon tree shaking). **Limits:** the library has **no Microsoft Teams logo** (a plain meeting icon is shown) and no Edmodo (the service closed in 2022). The logos are trademarks of their owners: they are used unaltered, in one colour, only to label a link to that service.
