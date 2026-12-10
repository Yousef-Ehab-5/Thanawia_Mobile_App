# Thanawia presentation assets

Presentation package for the DEPI final project (Cross-Platform Mobile App Developer track). Built on 9 to 10 Dec 2026 from the repository and from read-only inspection of the hosted DEVELOPMENT Supabase project. Nothing in the application, the migrations or the hosted database was changed.

## Executive summary
Three complementary hero visuals (2560 x 1440), 21 engineering and product diagrams (PNG and SVG), 21 transparent device mockups, five showcases built from 35 real screenshots of the running Android app, brand assets from the official identity, and the factual references for an external infographic designer.

| Hero | Path |
|---|---|
| Product (what it solves and for whom) | `01_product_presentation/product_presentation_hero.png` |
| Engineering (how it is built and protected) | `02_engineering_presentation/engineering_presentation_hero.png` |
| Mobile experience (the real app) | `03_mobile_experience/showcases/mobile_experience_hero.png` |

Recommended attachments for an infographic prompt: `05_infographic_references/recommended_attachments/` (start with `infographic_prompt.md`).

## Directory structure
- `01_product_presentation/`: project_overview.md; product_identity, business_problem, product_ecosystem, features_overview, student_journey, development_roadmap, business_value, product_presentation_hero (PNG and SVG).
- `02_engineering_presentation/`: technical_architecture, database_erd and database_erd_detailed (with .mmd), registration_workflow, booking_workflow, booking_sequence_diagram (.mmd), booking_state_machine, authentication_flow (.mmd), security_architecture, technology_stack, deployment_architecture, testing_strategy, engineering_presentation_hero; database_schema_summary.md, booking_engine_summary.md, security_summary.md, quality_assurance_summary.md.
- `03_mobile_experience/`: `raw_screenshots/` (35 real captures, probes in `_probes/`), `device_mockups/` (21 transparent PNG and SVG), `showcases/` (5 showcases and the hero).
- `04_brand_assets/`: official logo and icon copies, real splash capture, color_palette, typography_reference, brand_guidelines.md.
- `05_infographic_references/`: verified_project_information.md, implementation_status.md, asset_index.md (generated), infographic_prompt.md, recommended_attachments/.
- `06_editable_sources/`: scripts (Node SVG kit and renderer, adb capture helpers, icon extractor), schema snapshot data, fonts, HTML wrappers.
- `07_final_discussion/`: NOT part of this package. It was created by another session working in parallel; it was not read for content or modified.

## Real screenshots captured
35 screens from the demo-data (fixtures) build on an Android emulator (Pixel_10 image, 1080 x 2424): splash, sign in, create account, forgot password, Home, Explore, filters, teacher profile and classes, centers list, center profile, branch chooser, booking packages, annual registration, booking review, booking requested and pending, Schedule, notifications, Profile, study preferences, simulated staff console and the QR ticket. All data in them is fictional and labelled "Demo" by the app; registration, booking and staff decisions are a labelled local simulation. Not captured: the real-catalog build against the hosted project (to avoid reading or creating real records), account deletion, teacher links (the demo fixtures have none), branch details as a separate page, and any iOS screen.

## Engineering diagrams
Architecture, two ERDs (15 and all 59 tables), registration and booking workflows, sequence diagram, state machine, authentication, security layers, stack, deployment, testing. Mermaid sources exist for the ERDs, the sequence diagram and the authentication flow; they were written by hand from the same data and were not rendered with Mermaid (no Mermaid renderer was installed).

## Verification methods
- Repository inspection (pubspec.yaml, lib/, supabase/migrations, tests).
- Hosted development project, SELECT-only SQL and migration list: tables, columns, primary and foreign keys, policies, grants, function definitions, triggers, extensions, cron jobs. No write, no migration, no configuration change.
- A fixtures APK built from a copy of the working tree in a scratch folder (the repository `build/` was not touched) and driven with adb.
- `flutter analyze lib test` and `flutter test` in the scratch copy (see `02_engineering_presentation/quality_assurance_summary.md`).
- Every PNG was rendered by headless Microsoft Edge; the main visuals were inspected after rendering and corrected.

## Test results (scratch copy, root package)
`flutter test`: 2123 passed, 63 skipped (need a local database), 2 failed (they read `app_identity/` and `docs/`, left out of the copy; not re-run in the repository). `flutter analyze lib test`: 10 info-level hints in one uncommitted test file. SQL, race and hosted checks were not run.

## Unverified or conflicting claims (do not state as fact)
- Project notes say hosted migrations end at 51 and real bookings are off. The hosted project listed migrations 1 to 54 and `real_bookings_enabled = true` (changed 9 Dec 2026, 16:41 UTC); one class has a booking authorization; no center has annual registration authorization.
- Email confirmation and CAPTCHA settings of the hosted project were not read; they are described as release items.
- iOS: the project folder exists, no iOS build was made. No Google Play or App Store listing and no production project exist.
- The reference lists of education systems, grades and tracks are in the database and were not enumerated; the demo build showed Thanaweya Amma, Egyptian Baccalaureate, Secondary 1 to 3, Scientific and Literary.
- `infographic/Thanawia DEPI slide light.png` (owner's earlier concept) was not used as a source.

## Missing assets
The official DEPI logo (not in the repository; supply it separately). No Mermaid-rendered images. No screenshots of the dashboards (the task asked for the student app).

## Environment limitations and side effects
- The emulator clock was advanced (19 Dec 2026, then 3 Jan 2027) so the demo packages were open and the QR ticket window applied. This is a device setting on a disposable emulator; the screenshots therefore show those dates.
- Two Android emulators were running at times (one shared with the parallel session). The one started for this work (emulator-5560) was shut down at the end.
- Smart App Control or other host policies did not block the debug build here.

## Regenerate
```
cd presentation_assets/06_editable_sources/scripts
node render.mjs                # everything (needs Node and Microsoft Edge)
node render.mjs booking        # only ids containing "booking"
python make_asset_index.py     # asset_index.md
python extract_icons.py        # icon paths (needs: pip install fonttools)
```
Screenshots: `adb_tools.py` and `signup_demo.ps1` (set `ANDROID_SERIAL`).

## Counts
About 250 files under the six numbered folders; 51 rendered visuals plus 35 real screenshots. Verify the unchanged state of the application with `git status`: the only new untracked path from this work is `presentation_assets/`.
