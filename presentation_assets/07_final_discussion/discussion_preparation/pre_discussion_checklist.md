# Pre-discussion checklist

## One day before
- [ ] Open `Thanawia_DEPI_Final_Presentation.pptx` in PowerPoint; check fonts (Segoe UI). If the room computer lacks them, present the PDF.
- [ ] Copy the PDF, both PPTX files and `editable_sources/screenshots/` to a USB drive and a second device.
- [ ] Read `speaker_notes/quick_revision.md` and the 20 questions.
- [ ] Practice the live demo twice (`live_demo_script.md`).
- [ ] If you have the official DEPI logo file, put it at `editable_sources/assets/depi_logo.png` and rebuild (`node build_main.js` in `editable_sources`), then re-export.

## One hour before
- [ ] Emulator or phone charged; demo APK installed (package `com.thanawia.app.dev`, built with `CATALOG_MODE=fixtures`).
- [ ] Emulator clock set to Sat 19 Dec 2026 (demo packages depend on the date); turn it back afterwards.
- [ ] Notifications off; screen brightness up; status bar clean.
- [ ] VS Code open on the walkthrough files (`code_walkthrough.md`).
- [ ] Appendix open in a second window.

## Say honestly
- [ ] Prototype on a development backend; real bookings disabled; no store release, no online payment, no push notifications.
- [ ] Demo teachers and centers are fictional and labelled Demo.
- [ ] Booking packages (migration 55) are local only; hosted history lists migrations 1 to 54.
- [ ] Manual acceptance checks (Q1d, Q2 to Q5) are still pending.
- [ ] Alternatives to Flutter and Supabase were not formally compared; those are retrospective reasons.

## Do not
- [ ] Do not use real accounts or point the app at the hosted project for state-changing steps.
- [ ] Do not quote statistics, revenue or coverage percentages.
- [ ] Do not say the architecture is Clean Architecture or BLoC.
