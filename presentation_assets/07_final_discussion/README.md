# Thanawia: DEPI final discussion package

Presenter: Yousef Ehab Disoki. Generated 9 to 10 Dec 2026 from the working tree (branch `prototype-and-accounts`). No application source, migration, hosted record or configuration was changed.

## Files
| File | What it is |
|---|---|
| `Thanawia_DEPI_Final_Presentation.pptx` | 12 editable slides (native text and shapes), English speaker notes embedded |
| `Thanawia_DEPI_Final_Presentation.pdf` | PDF export from PowerPoint (use this if the room computer lacks Segoe UI) |
| `Thanawia_Technical_Appendix.pptx` | Cover + A1 to A16 for instructor questions (PDF: `editable_sources/Thanawia_Technical_Appendix.pdf`) |
| `slides/` | PNG of each main slide (1920x1080) |
| `speaker_notes/` | English script, Egyptian Arabic script, quick revision, timing |
| `discussion_preparation/` | 93 Q&A, architecture decisions, code walkthrough, live demo script, engineering challenges, checklist |
| `editable_sources/` | Build scripts (PptxGenJS), screenshots, logs, tools |

## Rebuild
```
cd editable_sources
npm install            # pptxgenjs, sharp (local to this folder)
node build_main.js && node build_appendix.js && node gen_docs.js
powershell -File tools/export.ps1 -Pptx <pptx> -OutDir <dir> [-Pdf <pdf>]   # needs PowerPoint
```

## Evidence used (run 9 Dec 2026)
- `flutter test`: student app 2,132 passed / 63 skipped; center dashboard 65; teacher dashboard 34; admin dashboard 74 (2 skipped); dashboard kit 34. Total 2,339 passed, 65 skipped, 0 failed. `flutter analyze` (student app): no issues. Logs: `editable_sources/logs/`.
- Hosted project (read-only): migration history 1 to 54; 59 public tables, RLS enabled on all. Migration 55 (booking packages) is in the repository only.
- Screenshots: Android emulator (Pixel 8), in-memory fixtures build (`CATALOG_MODE=fixtures`), fictional data labelled Demo; no hosted writes.

## Limitations and assumptions
- **DEPI logo:** no official file exists in the repository; the deck shows text only. To add it, save it as `editable_sources/assets/depi_logo.png` and rebuild.
- **Booking packages** appear in the screenshots but are not on the hosted project.
- SQL tests, race tests and hosted checks are cited from the repository and project documents; they were not re-run.
- Pending manual checks (Q1d, Q2 to Q5) are not claimed as passed. Only Android was run; iOS was not.
- Font is Segoe UI. Alternatives to Flutter and Supabase were not formally compared during development; those justifications are labelled retrospective.
- The Arabic script is written in Egyptian Arabic with English technical terms; please read it aloud once and adjust wording to your own speech.
- `editable_sources/node_modules` and generated files are untracked by git.
