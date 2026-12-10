# Implementation status (verified inventory)

Legend: **Implemented** = code exists. **Integrated** = connected to the Supabase development project in the real-catalog build. **Tested** = automated tests exist (counts in `quality_assurance_summary.md`). Status date: 9 to 10 Dec 2026. "Not verified here" means no check was made for this package.

| Feature | Status | Evidence | Integration | Tests | Limitations |
|---|---|---|---|---|---|
| Accounts: sign up, sign in, reset, sign out, delete | Implemented | lib/data/auth, lib/features/auth, account | Supabase Auth (dev project) | unit, widget, SQL files (SQL not run) | Email confirmation and CAPTCHA are settings, off in development per project notes; not re-read |
| Study profile (grade, system, track, area) | Implemented | lib/features/onboarding, student_profiles | yes | yes | Reference lists live in the database |
| Home, Explore, filters | Implemented | lib/features/home, explore | real-catalog or demo fixtures | yes | Demo teachers are fictional and labelled |
| Teacher profile, classes, prices | Implemented | lib/features/teacher_profile, teacher_profile_details | yes | yes | Demo fixtures show no teacher links |
| Centers and branches | Implemented | lib/features/center_profile | yes | yes | Real catalog is small (3 non-demo centers, 7 non-demo teachers on the dev project) |
| Annual registration | Implemented | submit_registration, decide_registration | server functions (BOOKING_SOURCE=server) or local simulation | yes (server rules in SQL tests, not run) | Real registration closed per center until authorized: 0 center authorizations on dev |
| Booking and packages | Implemented | request_booking, decide_booking_checked | server functions or simulation | yes | Package engine is migration 55, local only; the platform switch reads ON on dev with one class authorized |
| Schedule | Implemented | lib/features/schedule | yes | yes | Week view uses the injected clock |
| QR ticket, check-in, attendance | Implemented | lib/features/ticket, migrations 31 to 35 | yes | SQL tests exist | Physical camera test pending per project notes |
| In-app notifications | Implemented | lib/features/notifications, student_events | Realtime signals | yes | In-app only; no push service |
| Center, Teacher, Admin dashboards | Implemented | apps/* | same backend | 28 test files | Manual acceptance items pending per project notes |
| Study books | Prototype only | lib/features/books | none | n/a | Compiled out of release builds |
| Payments | Not implemented | n/a | n/a | n/a | Cash receipts are recorded by centers; no online payment |
| Parent accounts | Not implemented | PRD §4 | n/a | n/a | Deferred |
| Production project, store release | Not done | docs/production (plans, paused) | n/a | n/a | No production project, no Google Play or App Store listing |
| iOS build | Not verified here | ios/ project exists | n/a | n/a | No macOS build was made |
