# Thanawia Brand Identity V1.0

The approved identity manual, [`app_identity/Thanawia brand identity.html`](<../../app_identity/Thanawia brand identity.html>), is the **source of truth**. These documents describe how the four applications implement it. If a document or the code disagrees with the manual, the manual wins. The manual is changed only with the owner's approval.

| Document | Contents |
|---|---|
| This file | Asset inventory, generation, logo usage, Flutter integration |
| [design-tokens.md](design-tokens.md) | Color, typography and theme tokens; contrast results |
| [implementation-report.md](implementation-report.md) | What changed in each application and where it departs from the mockups |
| [verification-report.md](verification-report.md) | Tests, builds, screenshot index, limitations |

## Asset inventory

Every file below is generated. `brand/manifest.json` records the SHA-256 of each one and of the manual it came from.

| Location | Contents |
|---|---|
| `packages/thanawia_brand/assets/svg/symbol/` | Tha symbol and its small-size drawing: light, dark, black, white |
| `packages/thanawia_brand/assets/svg/logo/` | Horizontal and vertical logos, English and Arabic, four tones |
| `packages/thanawia_brand/assets/svg/wordmark/` | "Thanawia" and "ثانوية" outlined wordmarks, four tones |
| `brand/svg/` | Launcher, splash and web icon sources |
| `brand/png/symbol/` | 512, 1024 and 2048 px; small drawing at 48 and 96 px |
| `brand/png/logo/`, `brand/png/wordmark/` | 2048 px |
| `brand/png/launcher/` | Android adaptive foreground, background and monochrome (432), Play icon (512), iOS icon (1024) |
| `brand/png/splash/` | Splash logo, wordmark and Android 12 icon |
| `brand/web/` and each dashboard's `web/` | `favicon.svg`, `favicon.ico` (16, 32, 48), `favicon.png`, Apple touch icon (180), PWA icons (192, 512, maskable) |
| `android/app/src/main/res/` | `mipmap-*` launcher icons, adaptive and monochrome layers, splash drawables |
| `ios/Runner/Assets.xcassets/` | `AppIcon` (no alpha), `LaunchImage`, `LaunchBranding` |
| `brand/design-tokens/thanawia_tokens.json` | The manual's token set as JSON |
| `packages/thanawia_brand/lib/src/thanawia_colors.dart` | The same tokens as Dart |
| `packages/thanawia_brand/assets/fonts/` | Lexend and Readex Pro (400, 500, 600) with their OFL licenses; not generated |

## Regenerating assets

```
node tool/brand/generate_brand_assets.mjs
```

Needs Node and a local Microsoft Edge or Chrome (`BROWSER=path` chooses one). No packages and no network access. SVG sources are copied byte for byte from the manual; raster files are drawn from those same sources.

- Never edit a generated file by hand. `test/brand/brand_assets_test.dart` compares the SVGs with the manual and the files with the manifest.
- After regenerating, run `flutter test test/brand`.

## Logo usage

| Rule | Value |
|---|---|
| Minimum width | Symbol 16, horizontal logo 96, vertical logo 64, wordmark 72 (logical px) |
| Small sizes | At 24 px and below the symbol uses the supplied small-size drawing |
| Clear space | One third of the symbol's height on every side |
| Light background (white, Paper) | `light` tone |
| Deep background | `dark` tone |
| Royal or photography | `white` tone |
| One-color print | `black` tone |
| Right-to-left layouts | The symbol is **never mirrored**: it is a letter |

Do not redraw, recolor, stretch, rotate or add effects to the symbol, and do not set the brand name in a text widget where a wordmark is meant. A center's or teacher's uploaded logo or photograph is never replaced by or tinted with the Thanawia brand.

## Flutter integration

`packages/thanawia_brand` (version 1.0.0) holds the assets, fonts, color tokens and the logo widget. It depends only on Flutter and `flutter_svg`. All four applications use it by path dependency.

```dart
import 'package:thanawia_brand/thanawia_brand.dart';

const ThanawiaLogo(width: 132);                       // horizontal, English, follows the theme
const ThanawiaLogo.symbol(width: 40);                 // the symbol
const ThanawiaLogo(width: 120, layout: ThanawiaLogoLayout.vertical,
    language: ThanawiaLogoLanguage.arabic);
const ThanawiaLogo(width: 140, tone: ThanawiaLogoTone.dark);   // on a Deep surface
const ThanawiaLogo.symbol(width: 40, decorative: true);        // name already read nearby
```

The widget asserts the minimum width, picks the small drawing, keeps the supplied aspect ratio and sets the accessibility label ("Thanawia" or "ثانوية").

- **Themes:** `AppTheme.light()` and `AppTheme.dark()` in `lib/design_system/theme/`. The dashboards reuse them through the root package.
- **Screens use tokens, not literals:** `context.appColors` and the text styles of the theme.
- **Fonts:** `ThanawiaFonts.latin` with `ThanawiaFonts.fallback` (Arabic). Each app calls `registerThanawiaFontLicenses()` at start. Nothing is downloaded at run time.
- **Dashboard shell:** `DashboardSidebar` and `BrandMark` in `packages/thanawia_dashboard_kit`.
- **Student app pages with a top bar:** `AppBarSymbol`.
