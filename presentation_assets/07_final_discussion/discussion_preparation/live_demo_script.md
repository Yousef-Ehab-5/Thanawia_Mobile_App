# Live demonstration script (3 to 5 minutes)

**Use the in-memory demo build, not the hosted backend.** It needs no network, creates nothing on Supabase, and every screen is labelled Demo.

Setup (before the session):
1. Start the Android emulator (Pixel_8) or a phone.
2. Install the debug APK built with `--dart-define=CATALOG_MODE=fixtures --dart-define=DEV_SIGNED_IN_DEMO=true` (package `com.thanawia.app.dev`).
3. Set the emulator clock to **Sat 19 Dec 2026** (demo packages open relative to the clock); turn auto time back on afterwards.
4. Demo accounts are in memory and reset when the app closes, so you will create one on stage (or pre-create it and do not close the app).
5. Fallback images: `editable_sources/screenshots/` (s00 to s16).

| # | Action | Say | Expected | Concept | If it fails |
|---|---|---|---|---|---|
| 1 | Launch the app | "This is Thanawia, running on an Android emulator." | Splash then Sign in | Branding, route guard | `s00_splash`, `s01_signin` |
| 2 | Create account (names, birth date, WhatsApp, email, password, area, system, grade, branch) | "Study details personalize everything." | Home opens, "Demo content" label | Auth, study gate | `s01b_signup`, `s02_home` |
| 3 | Look at Home | "Scoped to my area and grade." | Subjects, teachers, centers | Personalization | `s02_home` |
| 4 | Explore, filter | "Search and filters." | Teacher list | Discovery | `s03_explore` |
| 5 | Open a teacher | "Classes by center, private, online." | Profile with classes and prices | Offerings | `s04_teacher` |
| 6 | Book a class, pick group and January package | "Packages and seats." | Review screen | Booking periods | `s06_periods`, `s07c_review_ready` |
| 7 | Tap Register first | "Registration is separate from booking." | Registration form | Registration vs booking | `s08_register_keep` |
| 8 | Send registration | "Pending until the center decides." | Status pending | Pending state | `s09b_reg_detail` |
| 9 | Profile, Center staff console, confirm | "Simulated center; in reality the Center Dashboard." | Registration confirmed | Server-side decisions | `s10_staff` |
| 10 | Request booking, then confirm it in the console | "Seat held, then confirmed." | Awaiting, then Confirmed | Hold, confirmation | `s11b_booking_pending`, `s15_booking_confirmed` |
| 11 | Schedule tab | "Confirmed sessions with a ticket link." | Week view, sessions | Schedule | `s13_schedule` |
| 12 | My ticket | "QR appears an hour before the lecture; this is a placeholder in demo." | Ticket screen | QR check-in | `s14_ticket` |
| 13 | Profile | "Account, preferences, delete account." | Profile hub | Account management | `s12_profile` |
| 14 | Return to slides | "Now the questions." | | | |

Rules: do not use real accounts or real credentials; do not point the app at the hosted project for state-changing steps; keep real bookings off. Practice the flow twice; it takes about 4 minutes.
