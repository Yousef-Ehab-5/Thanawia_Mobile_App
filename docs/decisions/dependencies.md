# Dependency record

Every package in `pubspec.yaml` is listed here with its verification (CLAUDE.md, hard rule 5). A package is added only after this check **and** owner approval.

**Toolchain (pinned):** Flutter 3.44.6 stable · Dart 3.12.2. Do not upgrade without owner approval.

## Runtime dependencies

| Package | Version | Why it is needed | Publisher / source | License | Android + iOS | Native permissions / config | Approved |
|---|---|---|---|---|---|---|---|
| `flutter_localizations` | SDK | English localization delegates (Material, Cupertino, widgets); lets every UI string come from `lib/l10n/app_en.arb` | Flutter SDK | BSD-3-Clause | ✅ | None | P3-4, 14 Nov 2026 |
| `intl` | 0.20.2 (exact) | Message formatting for generated localizations; date and number formatting. **Pinned by `flutter_localizations`**: 0.20.3 is not compatible with Flutter 3.44.6 | dart.dev (Dart team) | BSD-3-Clause | ✅ | None | P3-4, 14 Nov 2026 |

## Dev dependencies

| Package | Version | Why | Source |
|---|---|---|---|
| `flutter_test` | SDK | Unit and widget tests | Flutter SDK |
| `flutter_lints` | ^6.0.0 | Base lint set (stricter rules in `analysis_options.yaml`) | flutter.dev (Flutter template) |

## Verification log

- **14 Nov 2026 approval / 17 Nov 2026 install:** `flutter pub add … --dry-run` resolved all planned packages against Flutter 3.44.6 / Dart 3.12.2 with exit code 0 before anything was installed.
- **Generated localization code** (`lib/l10n/generated/`) is committed, so the project analyzes and builds on a fresh clone without running `flutter gen-l10n` first. Regenerate with `flutter gen-l10n` after editing `app_en.arb`.
