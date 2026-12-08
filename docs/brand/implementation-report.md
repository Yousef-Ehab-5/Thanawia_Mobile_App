# Brand V1.0: implementation report (8 Dec 2026)

Branch `prototype-and-accounts`. Local commits only; nothing pushed, merged or deployed.

**Scope:** branding, typography and the design system. No database change, no migration, no record created, edited or deleted. Authentication, administrator two-step verification, permissions, real-catalog filtering, booking and registration gates, QR and attendance, cash records, Realtime and production protections were not changed.

## Shared

- New package `packages/thanawia_brand`: supplied SVGs, tokens, fonts, `ThanawiaLogo`.
- Reproducible asset generator `tool/brand/generate_brand_assets.mjs`.
- Light and dark themes rebuilt from the semantic tokens; the old palette and the Inter font are removed.
- New: a 2 dp focus ring outside focused buttons (`AppFocusRingBorder`).
- One new dependency, `flutter_svg` ([record](../decisions/dependencies.md)).

## Student application

- Android launcher, adaptive and themed icons; splash and Android 12 splash.
- iOS icons and launch screen (prepared, not built).
- Sign-in shows the symbol; account creation and password reset carry it in the top bar.
- Home has a Deep header with the dark horizontal logo, the area selector and a white search field. The area picker, subject bar, View all, sections, search and filters behave as before.
- Status-bar icons follow the page under them (dark on light pages, light over the Home header).
- Every other screen takes the new colors and type through the theme. Navigation, fields and flows are unchanged.

## Dashboards (Center, Teacher, Admin)

- One shared Deep sidebar (`DashboardSidebar`) replaces the three separate rail and drawer shells: dark logo, role name beneath it, same destinations, same badges, same routes and permission rules.
- Collapsed form (symbol, icons, tooltips): **Center Dashboard** between 720 and 1099 px. Teacher and Admin keep a labelled sidebar down to 720 px. Below 720 px all three use a drawer.
- Sign-in: Deep brand panel beside the form on wide windows, a card on narrow ones.
- Paper canvas; buttons, forms, dialogs, tables, charts and badges follow the tokens.
- Browser title, favicon, web manifest, icons and a Deep loading state.
- The Geography and Catalog dialogs keep their layout from the earlier refinement.
- A center's uploaded logo and teachers' photographs are shown as uploaded.

## Defects found and fixed while implementing

| Defect | Fix |
|---|---|
| Teacher overview overflowed by 6 px at 820 px wide with the wider typeface | Chart date labels scale down to fit |
| Status-bar icons stayed white on light pages after visiting Home | One app-wide system-bar style from the active theme, overridden only by the Deep header |

## Where the result differs from the manual's mockups

| Mockup | Implementation | Reason |
|---|---|---|
| Sample teachers, centers, figures and ratings | Not used | Mockup content is fictional |
| Greeting and notification bell on Home | Not added | New features, outside a branding task |
| Light inactive-tab color #8590AB | `text.secondary` | 3.19:1 is too low for labels |
| Android 12 branding wordmark filling its slot | 160 dp wordmark inside the 200 × 80 dp slot | Keeps the clear space inside Android's slot |
| Focus ring on every control | Text fields show focus with their border in `border.focus`; buttons and sidebar items get the ring | Material input decoration |
| Dark theme examples | Dark theme built and tested, not offered to users | No theme setting exists, and none was to be added |

## Local commits

1. `cf506bf` extract and generate the official assets
2. `5bb4e03` shared light and dark themes, tokens and typography
3. `9e0a95c` student app
4. `e985496` the three dashboards
5. `15123ce` status-bar icons stay readable after Home
6. the commit containing this report: brand tests and documentation

The two earlier concept files in `app_identity/` (`Tha, refined.html`, `Thanawia identity concepts.html`) are left untracked. Only the approved manual is committed.
