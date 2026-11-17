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

**Exact pins:** `flutter pub add` wrote exact versions. They are kept on purpose: upgrades happen only as a reviewed change.

### Indirect (transitive) packages brought in

Not chosen directly; they come with the packages above and are locked in `pubspec.lock`.

| Brought in by | Packages |
|---|---|
| `flutter_riverpod` / `riverpod` | `riverpod` 3.5.0, `state_notifier` 1.0.0, `listen` 1.0.1, `uuid` 4.6.0, `material_ui` 1.2.0, `crypto` 3.0.8, `fixnum` 1.1.1 |
| `go_router` | `logging` 1.3.0, `cupertino_ui` 1.0.2, `material_ui` 1.2.0, `flutter_web_plugins` (SDK) |

`flutter_web_plugins` is an SDK library that `go_router` always imports; it does **not** add the web platform (the project has only `android/` and `ios/`).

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

## Verification log

- **14 Nov 2026 approval / 17 Nov 2026 install:** `flutter pub add … --dry-run` resolved all planned packages against Flutter 3.44.6 / Dart 3.12.2 with exit code 0 before anything was installed.
- **Generated localization code** (`lib/l10n/generated/`) is committed, so the project analyzes and builds on a fresh clone without running `flutter gen-l10n` first. Regenerate with `flutter gen-l10n` after editing `app_en.arb`.
