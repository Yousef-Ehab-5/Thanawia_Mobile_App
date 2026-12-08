# Brand V1.0: design tokens

Machine-readable copy: `brand/design-tokens/thanawia_tokens.json`. Dart: `ThanawiaPalette`, `ThanawiaScales`, `ThanawiaColors.light` and `ThanawiaColors.dark`.

## Palette

| Name | Hex | Role |
|---|---|---|
| Deep | #0C1B44 | Text, brand panels, sidebars, splash |
| Royal | #2453E8 | Actions, links, focus |
| Periwinkle | #7B93FF | Support color on Deep |
| Nile | #00B3A4 | Signature accent, used sparingly. Not a button color and not body text |
| Paper | #F5F7FD | App background |
| White | #FFFFFF | Surfaces |

## Semantic colors

| Token | Light | Dark | Use |
|---|---|---|---|
| bg.canvas | #F5F7FD | #070F26 | App background |
| bg.surface | #FFFFFF | #0C1B44 | Cards, sheets, sidebars, inputs |
| bg.raised | #FFFFFF | #13245A | Menus, popovers |
| bg.subtle | #EEF1F8 | #0A1636 | Table stripes, wells, skeletons |
| bg.inverse | #0C1B44 | #EEF1F8 | Brand panels, tooltips |
| text.primary | #0C1B44 | #EEF1FA | Headings and body |
| text.secondary | #4C5674 | #AEB8D6 | Supporting text, labels |
| text.tertiary | #5E6987 | #8F9BBE | Placeholders, captions |
| text.disabled | #AEB6CC | #4A577D | Disabled labels |
| text.onPrimary | #FFFFFF | #FFFFFF | Text on primary buttons |
| text.onInverse | #FFFFFF | #0C1B44 | Text on bg.inverse |
| text.link | #2453E8 | #9FB0FF | Links and text buttons |
| border.subtle | #E3E7F1 | #1B2A55 | Dividers, card outlines |
| border.default | #CDD3E3 | #2A3B73 | Containers that need an edge |
| border.strong | #8590AB | #5A6A99 | Input and checkbox outlines |
| border.focus | #2453E8 | #9FB0FF | 2 px focus ring |
| primary.default | #2453E8 | #3360F0 | Primary buttons, active controls |
| primary.hover | #1C43C9 | #3D6BF5 | Hover |
| primary.pressed | #1736A3 | #2453E8 | Pressed |
| primary.subtle | #EEF2FE | #16286A | Selected items, chips |
| primary.onSubtle | #1736A3 | #CCD6FF | Content on primary.subtle |
| disabled.bg / disabled.fg | #E3E7F1 / #8590AB | #1B2A55 / #5A6A99 | Disabled controls |
| accent.nile / accent.nileText | #00B3A4 / #007A70 | #00B3A4 / #4FD1C5 | Accent; text version of the accent |
| success.fg / success.bg | #0E7A4E / #E7F6EE | #5BD89E / #0F2E2A | Success |
| warning.fg / warning.bg | #8F5400 / #FFF4E0 | #FFC266 / #33260A | Warning |
| error.fg / error.bg | #C4241A / #FDECEA | #FF8A80 / #3A1418 | Error |
| info.fg / info.bg | #1C43C9 / #EEF2FE | #9FB0FF / #14245C | Information |

Status is never shown by color alone: badges carry text, and usually an icon.

## Typography

Lexend for Latin text, Readex Pro for Arabic (as a font fallback, so mixed lines work). Weights 400, 500 and 600 only. Letter spacing 0. Text follows the system text size.

| Manual step | Size / line / weight | Style names in `AppTypography` |
|---|---|---|
| Display | 32 / 40 / 600 | `hero` |
| Headline | 24 / 32 / 600 | `display` |
| Title | 18 / 26 / 600 | `brand`, `titleLarge`, `priceLarge` |
| Body | 16 / 24 / 400 | `bodyLarge`; at 600 `titleMedium`, `button`, `price`; at 500 `labelLarge` |
| Body small | 14 / 20 / 400 | `bodyMedium`; at 500 `labelMedium` |
| Label | 13 / 18 / 500 | `label` |
| Caption | 12 / 16 / 400 | `caption` |

## Themes

`AppTheme.light()` and `AppTheme.dark()` are built by one function from these tokens.

- **The applications run the light theme.** The dark theme is complete and tested but there is no setting that offers it to users.
- Dashboard sidebars, the dashboards' sign-in brand panel and the student Home header are Deep surfaces drawn with the dark theme.
- In the dark theme `colorScheme.primary` is `text.link` (#9FB0FF), because `primary.default` is only 3.24:1 as text on Deep. Filled buttons keep `primary.default` with white labels.
- Spacing (8-point grid), radii (12, pills for chips and search) and 48 dp touch targets are unchanged from the earlier design system.

## Contrast, recalculated

Calculated from the implemented colors with the WCAG 2.x formula (8 Dec 2026). `test/brand/brand_tokens_test.dart` repeats the main pairs on every run.

- **The manual's 50 listed checks:** all reproduce within 0.01 and all pass.
- **The manual's quoted facts** (white on Royal 6.04, Nile on white 2.63, Royal on Deep 2.77 and the rest): all reproduce.

Pairs outside the manual's list that need to be known:

| Pair | Ratio | Handling |
|---|---|---|
| `border.strong` on `bg.canvas`, light | **2.98** (3:1 expected) | **Open.** Inputs are filled white, where the same border is 3.19:1; against the Paper around them it is 0.02 short. The approved color was not changed. |
| `primary.default` as text on Deep (dark) | 3.24 | Resolved: dark theme text uses `text.link` |
| Mockup's inactive tab color #8590AB as a label on white | 3.19 | Not used for labels; inactive tabs use `text.secondary` (7.26) |
| Nile on white | 2.63 | Decoration only; text uses `accent.nileText` (5.23) |
| Royal on Deep | 2.77 | Not used for text on Deep |
| `border.default` on white / Deep | 1.50 / 1.57 | Container edges only, never the sole boundary of a control |
| `disabled.fg` on `disabled.bg` | 2.58 / 2.62 | Disabled controls are exempt |
