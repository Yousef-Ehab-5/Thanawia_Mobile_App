# Technical questions and answers (93 questions)

Answers are grounded in the Thanawia repository, migrations and tests as of 9 Dec 2026. Where the project has no evidence, the answer says so instead of guessing. Paths are relative to the repository root.

Each entry has: difficulty, short answer, detailed explanation, evidence, a possible follow-up, and a common wrong answer to avoid.

## Contents

1. Product and business (9)
2. Flutter and Dart (13)
3. Software architecture (11)
4. Supabase and PostgreSQL (16)
5. Registration and booking (14)
6. Security (10)
7. Testing and quality (10)
8. Deployment and future development (10)

---

## Product and business

### Q1. Why did you choose this problem?

- **Difficulty:** Easy
- **Short answer:** Finding and booking a secondary-school class in Egypt is scattered across flyers, pages, calls and chats.
- **Detailed explanation:** The project brief describes four problems: fragmented information, hard teacher discovery, manual registration and booking, and scattered schedules. I turned each into a feature: discovery, centers, a booking engine and a personal schedule. I am presenting the framing as qualitative; I did not collect statistics.
- **Project evidence:** `docs/documents/PRD.md; main slide 2`
- **Possible follow-up:** Did you interview students or centers?
- **Common wrong answer to avoid:** Quoting market-size numbers. None are claimed anywhere in the project.

### Q2. Who are the target users?

- **Difficulty:** Easy
- **Short answer:** Secondary-school students, parents, teachers and educational centers.
- **Detailed explanation:** Today the student is the account holder. Parent-managed accounts are planned but not built. Teachers and centers have their own web dashboards (Flutter Web) that share the same backend.
- **Project evidence:** `CLAUDE.md (Phase B scope); apps/center_dashboard, apps/teacher_dashboard`
- **Possible follow-up:** Can a parent use the app today?
- **Common wrong answer to avoid:** Saying parents already have accounts. They do not; selecting "parent" would not grant access to a student's records.

### Q3. What makes Thanawia different from a Facebook page or WhatsApp group?

- **Difficulty:** Medium
- **Short answer:** Structured data and a booking engine: compare classes, see seats, book, and get a schedule.
- **Detailed explanation:** Groups can announce but cannot count seats, prevent two students taking the last seat, or keep a student record per center per year. Thanawia keeps these rules in PostgreSQL so they hold even when many students act at once.
- **Project evidence:** `supabase/migrations/20261126000006_registration_booking.sql`
- **Possible follow-up:** Do centers already have their own systems?
- **Common wrong answer to avoid:** Claiming it replaces centers. Centers still confirm registrations and bookings.

### Q4. What value does the application provide?

- **Difficulty:** Easy
- **Short answer:** Students find and compare classes; centers get organized registration and booking; teachers get visibility.
- **Detailed explanation:** These are intended benefits, not measured outcomes. I do not claim revenue or market size. Measurement would come from a pilot with a real center.
- **Project evidence:** `main slide 4`
- **Possible follow-up:** How would you measure success?
- **Common wrong answer to avoid:** Inventing adoption or revenue numbers.

### Q5. What are the current limitations?

- **Difficulty:** Medium
- **Short answer:** It is a prototype on a development backend. Real bookings are disabled, and there is no store release.
- **Detailed explanation:** Real bookings need written center agreements. Email confirmation is off on the development project. Some manual acceptance checks are pending. English only. No online payments, no parent accounts.
- **Project evidence:** `appendix A15; CLAUDE.md`
- **Possible follow-up:** What is the first thing you would fix?
- **Common wrong answer to avoid:** Saying "nothing, it is finished".

### Q6. How will the app make money?

- **Difficulty:** Medium
- **Short answer:** I have not defined or validated a monetization model.
- **Detailed explanation:** The app takes no online payments. A class fee is shown as due and paid directly to the center. Any payments phase would need separate approval and design.
- **Project evidence:** `lib/data/models/booking.dart (payment status is separate)`
- **Possible follow-up:** Would you charge centers or students?
- **Common wrong answer to avoid:** Presenting a made-up revenue plan.

### Q7. Is Thanawia publicly available?

- **Difficulty:** Easy
- **Short answer:** No. It runs against a hosted development backend; store release is planned.
- **Detailed explanation:** There is no production project and no Google Play or App Store listing. The deck labels production launch as planned.
- **Project evidence:** `appendix A14`
- **Possible follow-up:** What blocks the launch?
- **Common wrong answer to avoid:** Saying it is live on the stores.

### Q8. Which education systems and grades does it support?

- **Difficulty:** Easy
- **Short answer:** Thanaweya Amma and the Egyptian Baccalaureate; Secondary 1, 2 and 3.
- **Detailed explanation:** These come from reference data in the first migration, with eight academic tracks (four per system). Names later gained Arabic translations in the database.
- **Project evidence:** `supabase/migrations/20261124000001_accounts.sql`
- **Possible follow-up:** Can you add IGCSE?
- **Common wrong answer to avoid:** Hard-coding the list in the app; it is database reference data.

### Q9. Why no Arabic interface?

- **Difficulty:** Medium
- **Short answer:** V1 scope is English-only by owner decision; Arabic names exist in the data for search.
- **Detailed explanation:** The project requirements put an Arabic UI out of scope for V1. The brand identity already includes Readex Pro for Arabic, and the app searches Arabic names.
- **Project evidence:** `CLAUDE.md (hard rule 3); lib/core/search_text.dart`
- **Possible follow-up:** How hard would Arabic and right-to-left be?
- **Common wrong answer to avoid:** Saying Flutter cannot do right-to-left. It can; it was a scope decision.

---

## Flutter and Dart

### Q10. Why did you choose Flutter?

- **Difficulty:** Easy
- **Short answer:** One Dart codebase for Android and iOS, plus the same language for the three web dashboards.
- **Detailed explanation:** It also gave me full control of a custom design system. The dashboards reuse the root package and a shared kit by path dependency. This is a product decision; I did not record a formal comparison with other frameworks.
- **Project evidence:** `pubspec.yaml; packages/thanawia_dashboard_kit`
- **Possible follow-up:** Did you benchmark alternatives?
- **Common wrong answer to avoid:** Claiming Flutter is always faster than native.

### Q11. Why not native Android development?

- **Difficulty:** Medium
- **Short answer:** Native would mean two codebases for one student app.
- **Detailed explanation:** The target is Android and iOS students. A single codebase lowers the maintenance cost for a solo developer. Native would be better for deep platform features I do not need here.
- **Project evidence:** `ADR-001 context (solo founder)`
- **Possible follow-up:** What would you lose with Flutter?
- **Common wrong answer to avoid:** Saying native is "obsolete".

### Q12. Why not React Native?

- **Difficulty:** Medium
- **Short answer:** I chose Dart and Flutter's rendering for a consistent custom UI across platforms and the web dashboards.
- **Detailed explanation:** I did not formally evaluate React Native during development, so this is a retrospective reason, not a recorded decision.
- **Project evidence:** `appendix A13`
- **Possible follow-up:** Is Dart hard to learn?
- **Common wrong answer to avoid:** Pretending an evaluation was done.

### Q13. What is the difference between StatelessWidget and StatefulWidget?

- **Difficulty:** Easy
- **Short answer:** A StatelessWidget has no mutable state of its own; a StatefulWidget keeps a State object that can change and rebuild.
- **Detailed explanation:** In Thanawia most screens are Riverpod ConsumerWidgets whose state lives in a Notifier. ThanawiaApp is a ConsumerStatefulWidget because it owns an AppLifecycleListener and a ScaffoldMessenger key.
- **Project evidence:** `lib/app.dart:12-47`
- **Possible follow-up:** Why not use setState everywhere?
- **Common wrong answer to avoid:** Saying stateless widgets never change; they rebuild when inputs change.

### Q14. How does navigation work in Thanawia?

- **Difficulty:** Medium
- **Short answer:** go_router with a StatefulShellRoute for the four tabs and detail pages above the tabs.
- **Detailed explanation:** Each tab keeps its own navigator and state. A single redirect function sends signed-out users to /sign-in, incomplete study details to /welcome, and password-reset sessions to the reset screen. Paths are shared through core/route_paths.dart so features never import each other.
- **Project evidence:** `lib/routing/app_router.dart:72-118, 133; lib/core/route_paths.dart`
- **Possible follow-up:** How do deep links survive onboarding?
- **Common wrong answer to avoid:** Saying it uses Navigator.push everywhere.

### Q15. How do you manage application state?

- **Difficulty:** Medium
- **Short answer:** Riverpod 3 with hand-written Notifiers; one ViewModel per screen.
- **Detailed explanation:** State is immutable and changed only through intent methods. Repositories and infrastructure providers are kept alive; screen state auto-disposes. No code generation, no get_it, no second container.
- **Project evidence:** `ADR-001 decision 2; lib/features/*/presentation/*_notifier.dart`
- **Possible follow-up:** Why Riverpod and not BLoC?
- **Common wrong answer to avoid:** Saying it uses Provider (the old package) or BLoC.

### Q16. How do you handle asynchronous operations?

- **Difficulty:** Medium
- **Short answer:** async/await with Futures inside repositories; AsyncNotifier and StreamProvider in the presentation layer.
- **Detailed explanation:** Repositories wrap calls in StudentRecords.guard so expected failures become Result values. Streams (for example email-link events) are exposed as StreamProviders. Writes persist first, then publish; there are no optimistic updates.
- **Project evidence:** `lib/data/supabase/supabase_student_records.dart:45; lib/data/auth/auth_repository.dart:193`
- **Possible follow-up:** What happens if the user leaves a screen mid-request?
- **Common wrong answer to avoid:** Using setState after await without checking mounted.

### Q17. How do you manage reusable widgets?

- **Difficulty:** Easy
- **Short answer:** A design system folder holds tokens, theme and shared widgets that take display-ready values and callbacks.
- **Detailed explanation:** The design system imports only Flutter, core and the brand package. It never imports data or features, so any screen can reuse it and it can be tested alone.
- **Project evidence:** `lib/design_system/; packages/thanawia_brand`
- **Possible follow-up:** Where do you keep colors?
- **Common wrong answer to avoid:** Hard-coding colors in each screen.

### Q18. How does the application communicate with the backend?

- **Difficulty:** Medium
- **Short answer:** supabase_flutter: PostgREST reads for catalog data and RPC calls for every write that changes status.
- **Detailed explanation:** Reads go through typed repositories that map rows to immutable models. Writes call server functions such as request_booking with an idempotency key. The app never writes booking statuses.
- **Project evidence:** `lib/data/supabase/supabase_booking_repositories.dart:391-412`
- **Possible follow-up:** Why RPC for writes?
- **Common wrong answer to avoid:** Saying the app updates the bookings table directly.

### Q19. What is a ViewModel in your project?

- **Difficulty:** Medium
- **Short answer:** A Riverpod Notifier that owns the screen state and presentation logic.
- **Detailed explanation:** It produces display-ready values (for example a price line) using the display formatters, and it calls repository methods. The View only renders and forwards taps.
- **Project evidence:** `lib/features/booking/presentation/booking_notifiers.dart`
- **Possible follow-up:** How do you test it?
- **Common wrong answer to avoid:** Putting formatting and Supabase calls inside widgets.

### Q20. How do you load fonts and keep branding consistent?

- **Difficulty:** Easy
- **Short answer:** Brand package with bundled Lexend and Readex Pro, design tokens and a ThanawiaLogo widget.
- **Detailed explanation:** Fonts are bundled, never downloaded. Brand assets are generated by a script from the supplied SVGs and are never edited by hand.
- **Project evidence:** `packages/thanawia_brand; tool/brand/generate_brand_assets.mjs`
- **Possible follow-up:** Why bundle fonts?
- **Common wrong answer to avoid:** Using Google Fonts downloads at runtime.

### Q21. How do you handle different screen sizes and large text?

- **Difficulty:** Medium
- **Short answer:** A journey test checks small screens and large text; touch targets are at least 48 dp.
- **Detailed explanation:** This is covered by widget tests rather than only by eye.
- **Project evidence:** `test/journeys/small_screen_and_large_text_test.dart`
- **Possible follow-up:** Does it support tablets?
- **Common wrong answer to avoid:** Saying it was tested on every device.

### Q22. What is the role of bootstrap.dart?

- **Difficulty:** Medium
- **Short answer:** It is the composition root: it builds infrastructure and injects it by overriding providers.
- **Detailed explanation:** It initializes Supabase with secure session storage, chooses Demo or Supabase repositories, and refuses to start a release build with demo data.
- **Project evidence:** `lib/bootstrap.dart:78, 156-170`
- **Possible follow-up:** Why not use a service locator?
- **Common wrong answer to avoid:** Putting initialization inside widgets.

---

## Software architecture

### Q23. Which architecture does Thanawia use?

- **Difficulty:** Medium
- **Short answer:** Feature-first MVVM with Riverpod 3 and repository interfaces.
- **Detailed explanation:** That is the name used in ADR-001. It has layered folders and downward-only imports, but I do not call it Clean Architecture or BLoC because the code does not claim those patterns.
- **Project evidence:** `docs/decisions/ADR-001-app-architecture.md`
- **Possible follow-up:** Is there a domain layer?
- **Common wrong answer to avoid:** Saying "Clean Architecture" to sound advanced.

### Q24. Why do you use a repository layer?

- **Difficulty:** Medium
- **Short answer:** To separate data access from UI and to switch between demo and Supabase data without touching screens.
- **Detailed explanation:** Interfaces exist where something cannot run in a unit test (the network) or must be swappable. The Demo implementations double as test fakes. Shared contract tests check both implementations.
- **Project evidence:** `lib/data/booking/booking_repository.dart; ADR-001`
- **Possible follow-up:** Is that over-engineering for a small app?
- **Common wrong answer to avoid:** Saying repositories are only for big companies.

### Q25. How are UI and business logic separated?

- **Difficulty:** Medium
- **Short answer:** Views render; ViewModels hold presentation logic; booking rules live in the database.
- **Detailed explanation:** The server is the authority for seats, registrations and statuses. The client mirrors some rules (for example conflict warnings) only to help the user.
- **Project evidence:** `lib/data/booking/booking_rules.dart; supabase/migrations`
- **Possible follow-up:** Which rules are duplicated on the client?
- **Common wrong answer to avoid:** Putting seat checks only in Dart.

### Q26. How do you handle dependencies?

- **Difficulty:** Medium
- **Short answer:** Riverpod providers. Infrastructure providers throw unless overridden in bootstrap.
- **Detailed explanation:** This makes missing wiring fail loudly. Tests override the same providers with fakes through a ProviderContainer.
- **Project evidence:** `lib/data/infrastructure_providers.dart; test/`
- **Possible follow-up:** How do you test a screen?
- **Common wrong answer to avoid:** Using global singletons.

### Q27. How would you scale the application?

- **Difficulty:** Hard
- **Short answer:** Scale the database first: indexes, set-based functions and Supabase tiers; the app is stateless.
- **Detailed explanation:** The project already measured workloads at 30,000 bookings and found the hot spots (documented). Heavy administrator pages would need a set-based availability function. I have not load-tested the mobile path beyond that.
- **Project evidence:** `docs/decisions/phase-7-platform-hardening.md`
- **Possible follow-up:** What would you do for 10x users?
- **Common wrong answer to avoid:** Claiming it is already load-tested for production.

### Q28. Where is validation performed?

- **Difficulty:** Medium
- **Short answer:** In both places: forms validate for usability; the server validates for correctness and security.
- **Detailed explanation:** Client validation can be bypassed, so anything that matters (seats, duplicates, permissions, status changes) is enforced in PostgreSQL functions, constraints and RLS.
- **Project evidence:** `main slide 9`
- **Possible follow-up:** Can the client validation be removed?
- **Common wrong answer to avoid:** Saying client validation is enough.

### Q29. Why Result instead of exceptions?

- **Difficulty:** Medium
- **Short answer:** Expected failures are normal values; screens must handle every case.
- **Detailed explanation:** Failure is a sealed class (NotFound, Offline, Unexpected) so the compiler forces exhaustive handling in switches.
- **Project evidence:** `lib/core/result.dart`
- **Possible follow-up:** When do you still throw?
- **Common wrong answer to avoid:** Catching everything and ignoring errors.

### Q30. Why does the app have demo repositories?

- **Difficulty:** Easy
- **Short answer:** To develop and test without a backend, and to demo safely.
- **Detailed explanation:** They run an in-memory world and are labelled Demo in the UI. Release builds refuse demo data, and demo code is compiled out of release builds.
- **Project evidence:** `lib/core/app_environment.dart; lib/bootstrap.dart`
- **Possible follow-up:** Could demo data reach production?
- **Common wrong answer to avoid:** Saying demo data is real.

### Q31. What is the difference between "derive, don't store" and caching?

- **Difficulty:** Hard
- **Short answer:** Derived values are computed from source data on read; they have no second copy to go stale.
- **Detailed explanation:** Seats available, "From" prices and Expired holds are derived. An expired hold is excluded by comparing hold_ends_at to the time at read, so no job has to run for the seat to free up.
- **Project evidence:** `migration 6: booking_holds_seat, period_availability`
- **Possible follow-up:** What does that cost?
- **Common wrong answer to avoid:** Storing seats_left as a column.

### Q32. How is time handled?

- **Difficulty:** Medium
- **Short answer:** An injected clock and Africa/Cairo time; the server uses its own clock function.
- **Detailed explanation:** No DateTime.now() in logic. The database exposes app_now() so tests can control it, and cairo_instant converts session date and time.
- **Project evidence:** `lib/core/clock.dart; migration 7 app_now()`
- **Possible follow-up:** Why is time zone important?
- **Common wrong answer to avoid:** Using device time for booking deadlines.

### Q33. How do the three dashboards relate to the student app?

- **Difficulty:** Medium
- **Short answer:** They are separate Flutter Web apps sharing the root package, a shared kit and the same backend and booking engine.
- **Detailed explanation:** Authorization always comes from role_grants in the database, not from which app you use.
- **Project evidence:** `docs/decisions/ADR-002-management-apps.md`
- **Possible follow-up:** Could a center edit another center's data?
- **Common wrong answer to avoid:** Saying the dashboards have their own database.

---

## Supabase and PostgreSQL

### Q34. Why Supabase instead of Firebase?

- **Difficulty:** Medium
- **Short answer:** I needed a relational database with transactions, constraints and SQL functions, and Supabase is PostgreSQL with Auth and Realtime.
- **Detailed explanation:** It was an owner decision; the Firebase comparison is a retrospective justification. Firestore would make seat counting and constraints harder.
- **Project evidence:** `appendix A13`
- **Possible follow-up:** What do you lose by choosing Supabase?
- **Common wrong answer to avoid:** Saying Firebase cannot scale.

### Q35. Why PostgreSQL?

- **Difficulty:** Easy
- **Short answer:** The data is relational and integrity matters: registrations, bookings, seats.
- **Detailed explanation:** Foreign keys, unique indexes, check constraints, row locks and server functions are what make overbooking prevention possible.
- **Project evidence:** `migration 6 constraints`
- **Possible follow-up:** Could MongoDB do this?
- **Common wrong answer to avoid:** Saying SQL is old-fashioned.

### Q36. What is the difference between authentication and authorization?

- **Difficulty:** Easy
- **Short answer:** Authentication proves who you are; authorization decides what you may do.
- **Detailed explanation:** Supabase Auth authenticates the user. Roles (student, center staff, teacher, administrator) are stored in role_grants and checked in the database functions and policies, never from sign-up data.
- **Project evidence:** `migration 28; is_center_member in migration 5`
- **Possible follow-up:** Where is the role stored?
- **Common wrong answer to avoid:** Saying logging in gives access to everything.

### Q37. What is Row Level Security?

- **Difficulty:** Easy
- **Short answer:** A PostgreSQL feature where policies decide which rows each user can see or change.
- **Detailed explanation:** RLS is enabled on every public table. For example, students read bookings only where student_id equals their own id.
- **Project evidence:** `migration 6 policies`
- **Possible follow-up:** What if RLS is off on one table?
- **Common wrong answer to avoid:** Saying the app hides rows in Dart.

### Q38. What is a foreign key?

- **Difficulty:** Easy
- **Short answer:** A column that must match a row in another table, keeping relationships valid.
- **Detailed explanation:** For example bookings.period_id references booking_periods(id), and branches.center_id references centers(id) with cascade delete.
- **Project evidence:** `migrations 5 and 6`
- **Possible follow-up:** What does ON DELETE CASCADE do?
- **Common wrong answer to avoid:** Confusing it with a primary key.

### Q39. What is a database transaction?

- **Difficulty:** Medium
- **Short answer:** A group of operations that succeed or fail together, isolated from others.
- **Detailed explanation:** Each server function runs in one transaction. request_booking locks the period row, checks and inserts; either the whole thing commits or nothing does.
- **Project evidence:** `migration 7 request_booking`
- **Possible follow-up:** What isolation level?
- **Common wrong answer to avoid:** Saying a transaction just means saving data.

### Q40. Why are server-side functions important?

- **Difficulty:** Medium
- **Short answer:** They keep business rules next to the data so no client can bypass them.
- **Detailed explanation:** Functions are security definer with a fixed search_path and check auth.uid(). Clients have no insert or update grant on bookings.
- **Project evidence:** `migration 6 grants`
- **Possible follow-up:** What is security definer?
- **Common wrong answer to avoid:** Putting the rules only in the Flutter app.

### Q41. How do you protect database writes?

- **Difficulty:** Medium
- **Short answer:** No direct write grants for status tables; writes go through functions that check the caller.
- **Detailed explanation:** Plus unique indexes, check constraints and idempotency keys.
- **Project evidence:** `migration 6 lines 695-701, 726-740`
- **Possible follow-up:** What about the registration form?
- **Common wrong answer to avoid:** Relying on obfuscating the API.

### Q42. How does the Flutter application communicate with Supabase?

- **Difficulty:** Easy
- **Short answer:** Through the supabase_flutter client using the project URL and publishable key.
- **Detailed explanation:** The key comes from a git-ignored configuration file at build time. The session is stored in the platform secure store.
- **Project evidence:** `lib/bootstrap.dart:156`
- **Possible follow-up:** Where does the key live?
- **Common wrong answer to avoid:** Committing the key to the repository.

### Q43. What is an idempotency key and why use one?

- **Difficulty:** Hard
- **Short answer:** A client-generated key that makes a retry return the first result instead of repeating the action.
- **Detailed explanation:** Bookings have unique (student_id, idempotency_key). If the response is lost, the app retries and gets the same booking.
- **Project evidence:** `migration 6 line 171; migration 7 request_booking`
- **Possible follow-up:** What if two different keys are sent?
- **Common wrong answer to avoid:** Saying it prevents all duplicates; a separate unique index does that.

### Q44. What is a unique partial index?

- **Difficulty:** Hard
- **Short answer:** A unique index that applies only to rows matching a condition.
- **Detailed explanation:** bookings_one_active allows one live (pending or confirmed) booking per student and period, but a canceled one does not block rebooking.
- **Project evidence:** `migration 6 lines 174-175`
- **Possible follow-up:** Why not a normal unique constraint?
- **Common wrong answer to avoid:** Making the whole pair unique forever.

### Q45. What does SECURITY DEFINER mean?

- **Difficulty:** Hard
- **Short answer:** The function runs with its owner's privileges, not the caller's.
- **Detailed explanation:** That is why every such function in the project checks auth.uid() and sets search_path to empty, to avoid privilege misuse.
- **Project evidence:** `migration 6, 7`
- **Possible follow-up:** Is it dangerous?
- **Common wrong answer to avoid:** Saying it bypasses RLS and is therefore fine.

### Q46. How does Realtime work in the app?

- **Difficulty:** Medium
- **Short answer:** Small signal rows are published; the app re-reads when it is in the foreground.
- **Detailed explanation:** Student events carry no sensitive data and listening stops when the app is backgrounded. Notifications are in-app only.
- **Project evidence:** `migration 23; lib/data/live/live_sync.dart`
- **Possible follow-up:** Do you use push notifications?
- **Common wrong answer to avoid:** Saying push notifications are implemented.

### Q47. What are migrations and why number them?

- **Difficulty:** Easy
- **Short answer:** Versioned SQL files that evolve the schema in order.
- **Detailed explanation:** The repository has 55; the hosted history lists 1 to 54 and 55 is local only. This keeps the schema reproducible and reviewable.
- **Project evidence:** `supabase/migrations; Supabase list_migrations (read-only, 9 Dec 2026)`
- **Possible follow-up:** Can you edit an applied migration?
- **Common wrong answer to avoid:** Editing old migrations in place (the project explicitly avoids it).

### Q48. How many tables are there?

- **Difficulty:** Easy
- **Short answer:** 59 tables in the public schema on the hosted project, all with RLS enabled.
- **Detailed explanation:** Counted with a read-only table listing. The core booking tables are summarized on slide 8; the full inventory is in appendix A5.
- **Project evidence:** `appendix A5`
- **Possible follow-up:** Which are the most important?
- **Common wrong answer to avoid:** Quoting row counts as if they were all real data.

### Q49. How do you store and show teacher and center photos?

- **Difficulty:** Medium
- **Short answer:** Photos live in Supabase Storage with an illustrated fallback in the app.
- **Detailed explanation:** The app never recolors or replaces uploaded photos. Demo mode uses illustrated avatars and labels them Demo.
- **Project evidence:** `docs/decisions/education-catalog.md`
- **Possible follow-up:** Who can upload?
- **Common wrong answer to avoid:** Embedding images in the app.

---

## Registration and booking

### Q50. What is the difference between registration and booking?

- **Difficulty:** Easy
- **Short answer:** Registration is the student's annual record at one center; booking reserves a place in one class period.
- **Detailed explanation:** Registration does not reserve a seat. A booking needs a confirmed registration at that center for the academic year (when the class requires it). The app explains this on the registration screen.
- **Project evidence:** `lib/features/registration; migration 6; main slide 6`
- **Possible follow-up:** Why two steps?
- **Common wrong answer to avoid:** Saying they are the same thing.

### Q51. How do you calculate available seats?

- **Difficulty:** Medium
- **Short answer:** Quota minus the bookings that currently hold a seat; it is derived, never stored.
- **Detailed explanation:** A booking holds a seat if it is confirmed, or pending with an unexpired hold. period_availability also checks that the period is open, not ended, before the join deadline and that the quota was confirmed within 14 days.
- **Project evidence:** `migration 6 lines 224-300`
- **Possible follow-up:** Why must the quota be confirmed?
- **Common wrong answer to avoid:** Showing the center's total capacity.

### Q52. What happens if two students book the last seat simultaneously?

- **Difficulty:** Hard
- **Short answer:** One wins and one is refused with no_seats.
- **Detailed explanation:** request_booking locks the booking_periods row. The second request waits, then sees zero seats left. Recorded results from the project: 12 students racing for 3 seats gave 3 bookings and 9 refusals.
- **Project evidence:** `migration 7 request_booking; docs/decisions/phase-7-platform-hardening.md`
- **Possible follow-up:** What if the lock is removed?
- **Common wrong answer to avoid:** Saying the app checks the seat count first; that races.

### Q53. How do you prevent duplicate bookings?

- **Difficulty:** Medium
- **Short answer:** Function checks plus a partial unique index and an idempotency key.
- **Detailed explanation:** already_booked and overlapping refusals are returned by the function, and the unique index bookings_one_active is the final guard.
- **Project evidence:** `migration 6 line 174; migration 7`
- **Possible follow-up:** What about the same class in another month?
- **Common wrong answer to avoid:** Only checking in the UI.

### Q54. What happens when a booking is cancelled?

- **Difficulty:** Medium
- **Short answer:** The status becomes canceled and the seat is released immediately.
- **Detailed explanation:** A pending request can be canceled any time before expiry. A confirmed booking can be canceled in the app until the notice deadline before the first session, otherwise the student is told to contact the center. A center can cancel with a reason.
- **Project evidence:** `migration 7 lines 675-735, 956`
- **Possible follow-up:** Is money refunded?
- **Common wrong answer to avoid:** Saying cancellation deletes the row.

### Q55. How are booking confirmations handled?

- **Difficulty:** Medium
- **Short answer:** Center staff confirm in the Center Dashboard through decide_booking.
- **Detailed explanation:** The function re-checks that the student's registration is confirmed and that confirmed bookings are below the quota, under the period lock, before setting confirmed. Rejection needs a reason.
- **Project evidence:** `migration 7 lines 886-955`
- **Possible follow-up:** What if the hold expired?
- **Common wrong answer to avoid:** Auto-confirming bookings.

### Q56. What happens if the client sends an invalid request?

- **Difficulty:** Medium
- **Short answer:** The server returns a refusal outcome with a reason, or raises an error if not signed in.
- **Detailed explanation:** Examples: registration_required, already_booked, overlapping, no_seats, joining_closed. The app maps codes to messages and an unknown code is treated as an error, not ignored.
- **Project evidence:** `lib/data/booking/booking_server_codes.dart; supabase_booking_repositories.dart:402-409`
- **Possible follow-up:** What about a forged status update?
- **Common wrong answer to avoid:** Trusting the client's input.

### Q57. Can a malicious user bypass the application's validation?

- **Difficulty:** Hard
- **Short answer:** They can call the API, but the database still enforces every rule.
- **Detailed explanation:** No write grants on status tables, RLS on reads, function checks on caller and state. Seats are decided under a row lock on the server.
- **Project evidence:** `main slide 9; migration 6 grants`
- **Possible follow-up:** What if they steal the publishable key?
- **Common wrong answer to avoid:** Saying the app is unhackable.

### Q58. How do you keep booking operations consistent?

- **Difficulty:** Hard
- **Short answer:** Single-transaction functions, row locks, constraints and derived availability.
- **Detailed explanation:** Expired holds are excluded at read time, not by a background job; a cron job later cleans up. Confirmation re-checks seats. Status transitions happen only inside functions.
- **Project evidence:** `migrations 6, 7, 27`
- **Possible follow-up:** What if the cron job stops?
- **Common wrong answer to avoid:** Relying on a scheduled job for correctness.

### Q59. What is a hold?

- **Difficulty:** Medium
- **Short answer:** A pending booking reserves the seat for a limited time until the center decides.
- **Detailed explanation:** The default is 48 hours, configurable by policy between 12 and 72, and never beyond the join deadline. An expired hold shows as Expired and no longer blocks seats.
- **Project evidence:** `migration 6 line 78; migration 7 request_booking`
- **Possible follow-up:** Who sets the hold length?
- **Common wrong answer to avoid:** Saying a pending booking holds the seat forever.

### Q60. Does the app take payments?

- **Difficulty:** Easy
- **Short answer:** No. Payment is shown as due and paid directly to the center.
- **Detailed explanation:** payment_status is separate from confirmation. Cash receipts are recorded by centers in a separate table; there is no online payment.
- **Project evidence:** `migration 32; lib/data/models/booking.dart`
- **Possible follow-up:** Could a student pay in the app later?
- **Common wrong answer to avoid:** Saying payment confirms the booking.

### Q61. What is the QR ticket?

- **Difficulty:** Medium
- **Short answer:** A server-signed, short-lived QR per lecture of a confirmed booking used for check-in.
- **Detailed explanation:** It carries no personal data, is valid for about 2.5 minutes, and centers scan it with a browser camera in the Center Dashboard. In the demo build it is a labelled placeholder. A physical camera test is still pending.
- **Project evidence:** `docs/decisions/qr-tickets-and-attendance.md; migration 31`
- **Possible follow-up:** Can it be copied?
- **Common wrong answer to avoid:** Saying the physical camera test passed.

### Q62. What are booking packages?

- **Difficulty:** Hard
- **Short answer:** A package groups lectures (single, month, term, year) with calculated or fixed pricing.
- **Detailed explanation:** Seats are counted per lecture and shared across a class. This is built and tested locally (migration 55) but not applied to the hosted project, so I present it as local work.
- **Project evidence:** `supabase/migrations/20261209000055_booking_packages.sql`
- **Possible follow-up:** Why was it needed?
- **Common wrong answer to avoid:** Presenting it as already live.

### Q63. What is the registration submission limit?

- **Difficulty:** Hard
- **Short answer:** A configurable limit on how many times a student can submit per year, with a staff-assisted retry.
- **Detailed explanation:** It stops abuse without permanently blocking a legitimate student.
- **Project evidence:** `migration 6 line 77; migration 7 request_submission_retry`
- **Possible follow-up:** What is a correction request?
- **Common wrong answer to avoid:** Making limits permanent.

---

## Security

### Q64. Can students read another student's bookings?

- **Difficulty:** Easy
- **Short answer:** No. RLS limits reads to rows where student_id is the caller.
- **Detailed explanation:** The policy uses (select auth.uid()). Isolation tests exist for student records.
- **Project evidence:** `migration 6 line 724; test/supabase_integration/local_student_isolation_test.dart`
- **Possible follow-up:** Can center staff read them?
- **Common wrong answer to avoid:** Filtering in the client.

### Q65. Can users directly modify booking data?

- **Difficulty:** Medium
- **Short answer:** No. Clients have only SELECT; changes happen through functions.
- **Detailed explanation:** The grant statements revoke everything from anon and authenticated and then grant only select to authenticated.
- **Project evidence:** `migration 6 lines 695-701`
- **Possible follow-up:** And through RPC?
- **Common wrong answer to avoid:** Trusting the UI to hide buttons.

### Q66. How are operator permissions controlled?

- **Difficulty:** Medium
- **Short answer:** role_grants rows (center owner or staff) scoped to one center, checked by is_center_member.
- **Detailed explanation:** Staff are invited with one-time codes. Administrators need two-step verification, and administrators get no bypass of center or teacher checks.
- **Project evidence:** `migrations 5, 14, 16-18`
- **Possible follow-up:** How are staff removed?
- **Common wrong answer to avoid:** Using a shared password.

### Q67. What happens if someone extracts the Supabase public client key?

- **Difficulty:** Hard
- **Short answer:** Nothing sensitive: it is designed to be public and RLS limits what it can do.
- **Detailed explanation:** The key only identifies the project. Without a user session it can read published catalog data and nothing else. The privileged service-role key is never in the app or repository.
- **Project evidence:** `CLAUDE.md hard rule 6; lib/data/auth/supabase_config.dart`
- **Possible follow-up:** Could they read all students?
- **Common wrong answer to avoid:** Saying the publishable key is a secret.

### Q68. Where should privileged credentials be stored?

- **Difficulty:** Medium
- **Short answer:** In a server-side secret store, never in the app or git.
- **Detailed explanation:** The repository keeps env files, key.properties and keystores git-ignored. The service-role key is not used by the app.
- **Project evidence:** `.gitignore; CLAUDE.md`
- **Possible follow-up:** What about the CI?
- **Common wrong answer to avoid:** Hard-coding secrets in source.

### Q69. How are protected operations authorized?

- **Difficulty:** Medium
- **Short answer:** Each function checks auth.uid() and the caller's role or ownership.
- **Detailed explanation:** For example decide_booking requires is_center_member for that booking's center; cancel_booking requires the booking to belong to the caller.
- **Project evidence:** `migration 7`
- **Possible follow-up:** What about suspended accounts?
- **Common wrong answer to avoid:** Checking only in the UI.

### Q70. How is the session stored on the device?

- **Difficulty:** Medium
- **Short answer:** In the Android Keystore or iOS Keychain through flutter_secure_storage.
- **Detailed explanation:** A legacy plain-file session is deleted at startup. Sign-out forgets the saved profile.
- **Project evidence:** `lib/bootstrap.dart:156-170; lib/data/auth/secure_auth_storage.dart`
- **Possible follow-up:** What about PKCE?
- **Common wrong answer to avoid:** Using SharedPreferences for tokens.

### Q71. What security issues did your review find?

- **Difficulty:** Hard
- **Short answer:** Several; one example: annual registration was open on the server while only bookings were gated.
- **Detailed explanation:** Finding 85 was fixed by migration 39 and verified closed on the hosted project. Other findings and their fixes are in the project's security reviews.
- **Project evidence:** `docs/decisions/accounts-security-review.md; docs/refinement`
- **Possible follow-up:** Is the app production-secure?
- **Common wrong answer to avoid:** Claiming a full penetration test was done.

### Q72. How do you prevent real bookings before centers agree?

- **Difficulty:** Hard
- **Short answer:** A four-condition server gate plus a platform switch that is off.
- **Detailed explanation:** Real bookings need a verified center, no suspension, an agreement in effect and the platform flag real_bookings_enabled, which has no setter.
- **Project evidence:** `migration 29; docs/refinement`
- **Possible follow-up:** Who records agreements?
- **Common wrong answer to avoid:** Using a client-side flag.

### Q73. Is email confirmation enabled?

- **Difficulty:** Medium
- **Short answer:** Not on the development project; it must be enabled before real users.
- **Detailed explanation:** The code handles confirmation and reset links, but production email delivery is still a setup item.
- **Project evidence:** `CLAUDE.md; appendix A4`
- **Possible follow-up:** Why off?
- **Common wrong answer to avoid:** Claiming it is production-ready.

---

## Testing and quality

### Q74. How did you test the application?

- **Difficulty:** Easy
- **Short answer:** Automated Flutter tests, SQL tests, concurrency scripts, static analysis and manual emulator checks.
- **Detailed explanation:** On 9 Dec 2026 I ran 2,339 passing Flutter tests across five suites (65 skipped, none failed) and flutter analyze found no issues.
- **Project evidence:** `editable_sources/logs; appendix A12`
- **Possible follow-up:** What is not covered?
- **Common wrong answer to avoid:** Quoting coverage percentages (none were measured).

### Q75. What is the difference between unit, widget and integration tests?

- **Difficulty:** Easy
- **Short answer:** Unit tests check logic, widget tests check UI in a simulated environment, integration tests check a larger flow.
- **Detailed explanation:** In the project, test/core and test/data are mostly unit tests, test/features are widget tests, test/journeys are multi-screen journeys, and test/supabase_integration uses a local API.
- **Project evidence:** `test/ folders`
- **Possible follow-up:** Which is slowest?
- **Common wrong answer to avoid:** Treating them as the same.

### Q76. What happens when the internet connection is lost?

- **Difficulty:** Medium
- **Short answer:** Repositories return an OfflineFailure and screens show an offline state with Retry.
- **Detailed explanation:** Saved profile and session restore offline; catalog data fails gracefully. Idempotency keys make retries safe.
- **Project evidence:** `lib/core/result.dart; test/data/auth/supabase_auth_restore_test.dart`
- **Possible follow-up:** Does it work fully offline?
- **Common wrong answer to avoid:** Claiming offline-first.

### Q77. How do you verify database security?

- **Difficulty:** Hard
- **Short answer:** SQL tests, isolation tests with real sessions and read-only advisor checks.
- **Detailed explanation:** The repository has 36 SQL test files. Hosted checks were recorded in the project documents. I did not re-run them for this presentation.
- **Project evidence:** `supabase/tests`
- **Possible follow-up:** Do you use Supabase advisors?
- **Common wrong answer to avoid:** Claiming a third-party audit.

### Q78. What bugs did you encounter?

- **Difficulty:** Medium
- **Short answer:** Examples: registration open on the server, Arabic letters corrupted in a migration, an ambiguous API embed, a price multiplied by four.
- **Detailed explanation:** Each is documented with a fix: migration 39, migration 30 with Unicode escapes, a guarded embed test, and booking packages with calculated pricing.
- **Project evidence:** `CLAUDE.md; engineering_challenges.md`
- **Possible follow-up:** How did you find them?
- **Common wrong answer to avoid:** Saying there were no bugs.

### Q79. How did you resolve them?

- **Difficulty:** Medium
- **Short answer:** Reproduce, fix in a numbered migration or code change, add a test, verify, document.
- **Detailed explanation:** The documents record the cause and the verification step for each fix.
- **Project evidence:** `docs/refinement`
- **Possible follow-up:** Do you have regression tests?
- **Common wrong answer to avoid:** Fixing without a test.

### Q80. What is static analysis?

- **Difficulty:** Easy
- **Short answer:** Checking code for errors and style issues without running it.
- **Detailed explanation:** flutter analyze reported no issues on the student app (71 s).
- **Project evidence:** `logs/analyze_root.log`
- **Possible follow-up:** Which lints?
- **Common wrong answer to avoid:** Confusing it with testing.

### Q81. Why are some tests skipped?

- **Difficulty:** Medium
- **Short answer:** They need a local API or database that is not running by default.
- **Detailed explanation:** 63 in the root app and 2 in the admin dashboard. They are covered by separate local suites.
- **Project evidence:** `logs/flutter_test_root.log`
- **Possible follow-up:** Did they ever fail?
- **Common wrong answer to avoid:** Hiding the skipped count.

### Q82. What was manually tested?

- **Difficulty:** Medium
- **Short answer:** The app on the Android emulator, including the full registration, booking and schedule journey.
- **Detailed explanation:** Some manual acceptance checks remain pending and are not claimed as passed.
- **Project evidence:** `docs/manual-verification-checklist.md`
- **Possible follow-up:** On a real phone?
- **Common wrong answer to avoid:** Claiming everything was tested on iOS.

### Q83. How do you keep demo data out of production?

- **Difficulty:** Hard
- **Short answer:** Release scans, environment guards and compiled-out prototype code.
- **Detailed explanation:** A scan tool searched release builds for demo content, and the database can refuse demo rows in a production environment.
- **Project evidence:** `tool/release_scan; migration 36`
- **Possible follow-up:** Is production created?
- **Common wrong answer to avoid:** Saying production exists.

---

## Deployment and future development

### Q84. Where is the backend hosted?

- **Difficulty:** Easy
- **Short answer:** On Supabase Cloud, a development project (Frankfurt region chosen for development).
- **Detailed explanation:** There is no production project yet.
- **Project evidence:** `docs/decisions/auth-completion-plan.md`
- **Possible follow-up:** Why Frankfurt?
- **Common wrong answer to avoid:** Saying it is hosted in Egypt.

### Q85. What is required before a production launch?

- **Difficulty:** Hard
- **Short answer:** A separate production project, signed builds, legal and privacy decisions, email delivery, written center agreements and security checks.
- **Detailed explanation:** These are documented in docs/production and marked as not done.
- **Project evidence:** `docs/production`
- **Possible follow-up:** How long would it take?
- **Common wrong answer to avoid:** Giving a made-up date.

### Q86. How would you handle thousands of users?

- **Difficulty:** Hard
- **Short answer:** Index and measure, move heavy reports to set-based SQL, and scale the Supabase plan.
- **Detailed explanation:** The project measured 30,000 bookings and recorded the slow pages. I would repeat measurements before launch.
- **Project evidence:** `docs/decisions/phase-7-platform-hardening.md`
- **Possible follow-up:** Would you add caching?
- **Common wrong answer to avoid:** Saying it will "just scale".

### Q87. What would you improve next?

- **Difficulty:** Medium
- **Short answer:** Finish manual acceptance, prepare production and run a pilot with one real center.
- **Detailed explanation:** After that: booking experience improvements and the future ideas on the roadmap.
- **Project evidence:** `main slide 11`
- **Possible follow-up:** What about parent accounts?
- **Common wrong answer to avoid:** Adding unrelated new features.

### Q88. What are the current technical limitations?

- **Difficulty:** Medium
- **Short answer:** Single development backend, no push notifications, English only, no iOS run, packages not yet on hosted.
- **Detailed explanation:** iOS builds need a Mac or a cloud macOS service.
- **Project evidence:** `appendix A15`
- **Possible follow-up:** Does it run on iOS?
- **Common wrong answer to avoid:** Saying iOS was tested.

### Q89. How is the app built for release?

- **Difficulty:** Medium
- **Short answer:** With a release configuration that requires APP_ENV and signing from a git-ignored key.properties.
- **Detailed explanation:** Release builds refuse to start with demo data. There is a build script that checks the environment file first.
- **Project evidence:** `tool/build; lib/core/app_environment.dart`
- **Possible follow-up:** Is it signed?
- **Common wrong answer to avoid:** Claiming a store upload happened.

### Q90. Is the Android application ID final?

- **Difficulty:** Medium
- **Short answer:** It is configured as com.thanawia.app, with .dev for debug builds, but domain ownership must be confirmed before a store upload.
- **Detailed explanation:** The identifiers are unused on the stores today per the production notes.
- **Project evidence:** `android/app/build.gradle; docs/production/identifiers.md`
- **Possible follow-up:** Who owns the domain?
- **Common wrong answer to avoid:** Saying the identifier is already registered.

### Q91. What is the future roadmap?

- **Difficulty:** Easy
- **Short answer:** Educational materials marketplace, expanded center coverage, broader teacher onboarding, booking improvements.
- **Detailed explanation:** These are ideas, not implemented features.
- **Project evidence:** `main slide 11`
- **Possible follow-up:** Which comes first?
- **Common wrong answer to avoid:** Presenting future items as done.

### Q92. What did you personally build?

- **Difficulty:** Medium
- **Short answer:** The presenter should answer in their own words about the parts they can explain.
- **Detailed explanation:** The project was built with AI assistance as recorded in the project documents (solo founder with AI assistance, ADR-001). Be ready to explain any file you present, and be honest about which parts you reviewed.
- **Project evidence:** `docs/decisions/ADR-001-app-architecture.md context`
- **Possible follow-up:** Can you explain this function?
- **Common wrong answer to avoid:** Claiming sole authorship if that is not accurate.

### Q93. Why is Smart App Control relevant?

- **Difficulty:** Hard
- **Short answer:** It occasionally blocked build tools on the development machine; no setting was changed.
- **Detailed explanation:** It affected local builds, not the app's design. It is mentioned only as an environment limitation.
- **Project evidence:** `CLAUDE.md`
- **Possible follow-up:** Did it delay delivery?
- **Common wrong answer to avoid:** Turning it into an excuse.

