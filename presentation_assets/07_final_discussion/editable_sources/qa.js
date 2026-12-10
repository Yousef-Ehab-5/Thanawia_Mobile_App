// Instructor Q&A, grounded in the repository. Fields: c category, q question, d difficulty,
// s short answer, e detail, ev evidence (paths), f follow-up, w common wrong answer.
const Q = [];
const add = (c, q, d, s, e, ev, f, w) => Q.push({ c, q, d, s, e, ev, f, w });

// ------------------------------------------------------------------ Product and business
const P = 'Product and business';
add(P, 'Why did you choose this problem?', 'Easy',
  'Finding and booking a secondary-school class in Egypt is scattered across flyers, pages, calls and chats.',
  'The project brief describes four problems: fragmented information, hard teacher discovery, manual registration and booking, and scattered schedules. I turned each into a feature: discovery, centers, a booking engine and a personal schedule. I am presenting the framing as qualitative; I did not collect statistics.',
  'docs/documents/PRD.md; main slide 2', 'Did you interview students or centers?', 'Quoting market-size numbers. None are claimed anywhere in the project.');
add(P, 'Who are the target users?', 'Easy',
  'Secondary-school students, parents, teachers and educational centers.',
  'Today the student is the account holder. Parent-managed accounts are planned but not built. Teachers and centers have their own web dashboards (Flutter Web) that share the same backend.',
  'CLAUDE.md (Phase B scope); apps/center_dashboard, apps/teacher_dashboard', 'Can a parent use the app today?', 'Saying parents already have accounts. They do not; selecting "parent" would not grant access to a student\'s records.');
add(P, 'What makes Thanawia different from a Facebook page or WhatsApp group?', 'Medium',
  'Structured data and a booking engine: compare classes, see seats, book, and get a schedule.',
  'Groups can announce but cannot count seats, prevent two students taking the last seat, or keep a student record per center per year. Thanawia keeps these rules in PostgreSQL so they hold even when many students act at once.',
  'supabase/migrations/20261126000006_registration_booking.sql', 'Do centers already have their own systems?', 'Claiming it replaces centers. Centers still confirm registrations and bookings.');
add(P, 'What value does the application provide?', 'Easy',
  'Students find and compare classes; centers get organized registration and booking; teachers get visibility.',
  'These are intended benefits, not measured outcomes. I do not claim revenue or market size. Measurement would come from a pilot with a real center.',
  'main slide 4', 'How would you measure success?', 'Inventing adoption or revenue numbers.');
add(P, 'What are the current limitations?', 'Medium',
  'It is a prototype on a development backend. Real bookings are disabled, and there is no store release.',
  'Real bookings need written center agreements. Email confirmation is off on the development project. Some manual acceptance checks are pending. English only. No online payments, no parent accounts.',
  'appendix A15; CLAUDE.md', 'What is the first thing you would fix?', 'Saying "nothing, it is finished".');
add(P, 'How will the app make money?', 'Medium',
  'I have not defined or validated a monetization model.',
  'The app takes no online payments. A class fee is shown as due and paid directly to the center. Any payments phase would need separate approval and design.',
  'lib/data/models/booking.dart (payment status is separate)', 'Would you charge centers or students?', 'Presenting a made-up revenue plan.');
add(P, 'Is Thanawia publicly available?', 'Easy',
  'No. It runs against a hosted development backend; store release is planned.',
  'There is no production project and no Google Play or App Store listing. The deck labels production launch as planned.',
  'appendix A14', 'What blocks the launch?', 'Saying it is live on the stores.');
add(P, 'Which education systems and grades does it support?', 'Easy',
  'Thanaweya Amma and the Egyptian Baccalaureate; Secondary 1, 2 and 3.',
  'These come from reference data in the first migration, with eight academic tracks (four per system). Names later gained Arabic translations in the database.',
  'supabase/migrations/20261124000001_accounts.sql', 'Can you add IGCSE?', 'Hard-coding the list in the app; it is database reference data.');
add(P, 'Why no Arabic interface?', 'Medium',
  'V1 scope is English-only by owner decision; Arabic names exist in the data for search.',
  'The project requirements put an Arabic UI out of scope for V1. The brand identity already includes Readex Pro for Arabic, and the app searches Arabic names.',
  'CLAUDE.md (hard rule 3); lib/core/search_text.dart', 'How hard would Arabic and right-to-left be?', 'Saying Flutter cannot do right-to-left. It can; it was a scope decision.');

// ------------------------------------------------------------------ Flutter and Dart
const FD = 'Flutter and Dart';
add(FD, 'Why did you choose Flutter?', 'Easy',
  'One Dart codebase for Android and iOS, plus the same language for the three web dashboards.',
  'It also gave me full control of a custom design system. The dashboards reuse the root package and a shared kit by path dependency. This is a product decision; I did not record a formal comparison with other frameworks.',
  'pubspec.yaml; packages/thanawia_dashboard_kit', 'Did you benchmark alternatives?', 'Claiming Flutter is always faster than native.');
add(FD, 'Why not native Android development?', 'Medium',
  'Native would mean two codebases for one student app.',
  'The target is Android and iOS students. A single codebase lowers the maintenance cost for a solo developer. Native would be better for deep platform features I do not need here.',
  'ADR-001 context (solo founder)', 'What would you lose with Flutter?', 'Saying native is "obsolete".');
add(FD, 'Why not React Native?', 'Medium',
  'I chose Dart and Flutter\'s rendering for a consistent custom UI across platforms and the web dashboards.',
  'I did not formally evaluate React Native during development, so this is a retrospective reason, not a recorded decision.',
  'appendix A13', 'Is Dart hard to learn?', 'Pretending an evaluation was done.');
add(FD, 'What is the difference between StatelessWidget and StatefulWidget?', 'Easy',
  'A StatelessWidget has no mutable state of its own; a StatefulWidget keeps a State object that can change and rebuild.',
  'In Thanawia most screens are Riverpod ConsumerWidgets whose state lives in a Notifier. ThanawiaApp is a ConsumerStatefulWidget because it owns an AppLifecycleListener and a ScaffoldMessenger key.',
  'lib/app.dart:12-47', 'Why not use setState everywhere?', 'Saying stateless widgets never change; they rebuild when inputs change.');
add(FD, 'How does navigation work in Thanawia?', 'Medium',
  'go_router with a StatefulShellRoute for the four tabs and detail pages above the tabs.',
  'Each tab keeps its own navigator and state. A single redirect function sends signed-out users to /sign-in, incomplete study details to /welcome, and password-reset sessions to the reset screen. Paths are shared through core/route_paths.dart so features never import each other.',
  'lib/routing/app_router.dart:72-118, 133; lib/core/route_paths.dart', 'How do deep links survive onboarding?', 'Saying it uses Navigator.push everywhere.');
add(FD, 'How do you manage application state?', 'Medium',
  'Riverpod 3 with hand-written Notifiers; one ViewModel per screen.',
  'State is immutable and changed only through intent methods. Repositories and infrastructure providers are kept alive; screen state auto-disposes. No code generation, no get_it, no second container.',
  'ADR-001 decision 2; lib/features/*/presentation/*_notifier.dart', 'Why Riverpod and not BLoC?', 'Saying it uses Provider (the old package) or BLoC.');
add(FD, 'How do you handle asynchronous operations?', 'Medium',
  'async/await with Futures inside repositories; AsyncNotifier and StreamProvider in the presentation layer.',
  'Repositories wrap calls in StudentRecords.guard so expected failures become Result values. Streams (for example email-link events) are exposed as StreamProviders. Writes persist first, then publish; there are no optimistic updates.',
  'lib/data/supabase/supabase_student_records.dart:45; lib/data/auth/auth_repository.dart:193', 'What happens if the user leaves a screen mid-request?', 'Using setState after await without checking mounted.');
add(FD, 'How do you manage reusable widgets?', 'Easy',
  'A design system folder holds tokens, theme and shared widgets that take display-ready values and callbacks.',
  'The design system imports only Flutter, core and the brand package. It never imports data or features, so any screen can reuse it and it can be tested alone.',
  'lib/design_system/; packages/thanawia_brand', 'Where do you keep colors?', 'Hard-coding colors in each screen.');
add(FD, 'How does the application communicate with the backend?', 'Medium',
  'supabase_flutter: PostgREST reads for catalog data and RPC calls for every write that changes status.',
  'Reads go through typed repositories that map rows to immutable models. Writes call server functions such as request_booking with an idempotency key. The app never writes booking statuses.',
  'lib/data/supabase/supabase_booking_repositories.dart:391-412', 'Why RPC for writes?', 'Saying the app updates the bookings table directly.');
add(FD, 'What is a ViewModel in your project?', 'Medium',
  'A Riverpod Notifier that owns the screen state and presentation logic.',
  'It produces display-ready values (for example a price line) using the display formatters, and it calls repository methods. The View only renders and forwards taps.',
  'lib/features/booking/presentation/booking_notifiers.dart', 'How do you test it?', 'Putting formatting and Supabase calls inside widgets.');
add(FD, 'How do you load fonts and keep branding consistent?', 'Easy',
  'Brand package with bundled Lexend and Readex Pro, design tokens and a ThanawiaLogo widget.',
  'Fonts are bundled, never downloaded. Brand assets are generated by a script from the supplied SVGs and are never edited by hand.',
  'packages/thanawia_brand; tool/brand/generate_brand_assets.mjs', 'Why bundle fonts?', 'Using Google Fonts downloads at runtime.');
add(FD, 'How do you handle different screen sizes and large text?', 'Medium',
  'A journey test checks small screens and large text; touch targets are at least 48 dp.',
  'This is covered by widget tests rather than only by eye.',
  'test/journeys/small_screen_and_large_text_test.dart', 'Does it support tablets?', 'Saying it was tested on every device.');
add(FD, 'What is the role of bootstrap.dart?', 'Medium',
  'It is the composition root: it builds infrastructure and injects it by overriding providers.',
  'It initializes Supabase with secure session storage, chooses Demo or Supabase repositories, and refuses to start a release build with demo data.',
  'lib/bootstrap.dart:78, 156-170', 'Why not use a service locator?', 'Putting initialization inside widgets.');

// ------------------------------------------------------------------ Software architecture
const SA = 'Software architecture';
add(SA, 'Which architecture does Thanawia use?', 'Medium',
  'Feature-first MVVM with Riverpod 3 and repository interfaces.',
  'That is the name used in ADR-001. It has layered folders and downward-only imports, but I do not call it Clean Architecture or BLoC because the code does not claim those patterns.',
  'docs/decisions/ADR-001-app-architecture.md', 'Is there a domain layer?', 'Saying "Clean Architecture" to sound advanced.');
add(SA, 'Why do you use a repository layer?', 'Medium',
  'To separate data access from UI and to switch between demo and Supabase data without touching screens.',
  'Interfaces exist where something cannot run in a unit test (the network) or must be swappable. The Demo implementations double as test fakes. Shared contract tests check both implementations.',
  'lib/data/booking/booking_repository.dart; ADR-001', 'Is that over-engineering for a small app?', 'Saying repositories are only for big companies.');
add(SA, 'How are UI and business logic separated?', 'Medium',
  'Views render; ViewModels hold presentation logic; booking rules live in the database.',
  'The server is the authority for seats, registrations and statuses. The client mirrors some rules (for example conflict warnings) only to help the user.',
  'lib/data/booking/booking_rules.dart; supabase/migrations', 'Which rules are duplicated on the client?', 'Putting seat checks only in Dart.');
add(SA, 'How do you handle dependencies?', 'Medium',
  'Riverpod providers. Infrastructure providers throw unless overridden in bootstrap.',
  'This makes missing wiring fail loudly. Tests override the same providers with fakes through a ProviderContainer.',
  'lib/data/infrastructure_providers.dart; test/', 'How do you test a screen?', 'Using global singletons.');
add(SA, 'How would you scale the application?', 'Hard',
  'Scale the database first: indexes, set-based functions and Supabase tiers; the app is stateless.',
  'The project already measured workloads at 30,000 bookings and found the hot spots (documented). Heavy administrator pages would need a set-based availability function. I have not load-tested the mobile path beyond that.',
  'docs/decisions/phase-7-platform-hardening.md', 'What would you do for 10x users?', 'Claiming it is already load-tested for production.');
add(SA, 'Where is validation performed?', 'Medium',
  'In both places: forms validate for usability; the server validates for correctness and security.',
  'Client validation can be bypassed, so anything that matters (seats, duplicates, permissions, status changes) is enforced in PostgreSQL functions, constraints and RLS.',
  'main slide 9', 'Can the client validation be removed?', 'Saying client validation is enough.');
add(SA, 'Why Result instead of exceptions?', 'Medium',
  'Expected failures are normal values; screens must handle every case.',
  'Failure is a sealed class (NotFound, Offline, Unexpected) so the compiler forces exhaustive handling in switches.',
  'lib/core/result.dart', 'When do you still throw?', 'Catching everything and ignoring errors.');
add(SA, 'Why does the app have demo repositories?', 'Easy',
  'To develop and test without a backend, and to demo safely.',
  'They run an in-memory world and are labelled Demo in the UI. Release builds refuse demo data, and demo code is compiled out of release builds.',
  'lib/core/app_environment.dart; lib/bootstrap.dart', 'Could demo data reach production?', 'Saying demo data is real.');
add(SA, 'What is the difference between "derive, don\'t store" and caching?', 'Hard',
  'Derived values are computed from source data on read; they have no second copy to go stale.',
  'Seats available, "From" prices and Expired holds are derived. An expired hold is excluded by comparing hold_ends_at to the time at read, so no job has to run for the seat to free up.',
  'migration 6: booking_holds_seat, period_availability', 'What does that cost?', 'Storing seats_left as a column.');
add(SA, 'How is time handled?', 'Medium',
  'An injected clock and Africa/Cairo time; the server uses its own clock function.',
  'No DateTime.now() in logic. The database exposes app_now() so tests can control it, and cairo_instant converts session date and time.',
  'lib/core/clock.dart; migration 7 app_now()', 'Why is time zone important?', 'Using device time for booking deadlines.');
add(SA, 'How do the three dashboards relate to the student app?', 'Medium',
  'They are separate Flutter Web apps sharing the root package, a shared kit and the same backend and booking engine.',
  'Authorization always comes from role_grants in the database, not from which app you use.',
  'docs/decisions/ADR-002-management-apps.md', 'Could a center edit another center\'s data?', 'Saying the dashboards have their own database.');

// ------------------------------------------------------------------ Supabase and PostgreSQL
const SP = 'Supabase and PostgreSQL';
add(SP, 'Why Supabase instead of Firebase?', 'Medium',
  'I needed a relational database with transactions, constraints and SQL functions, and Supabase is PostgreSQL with Auth and Realtime.',
  'It was an owner decision; the Firebase comparison is a retrospective justification. Firestore would make seat counting and constraints harder.',
  'appendix A13', 'What do you lose by choosing Supabase?', 'Saying Firebase cannot scale.');
add(SP, 'Why PostgreSQL?', 'Easy',
  'The data is relational and integrity matters: registrations, bookings, seats.',
  'Foreign keys, unique indexes, check constraints, row locks and server functions are what make overbooking prevention possible.',
  'migration 6 constraints', 'Could MongoDB do this?', 'Saying SQL is old-fashioned.');
add(SP, 'What is the difference between authentication and authorization?', 'Easy',
  'Authentication proves who you are; authorization decides what you may do.',
  'Supabase Auth authenticates the user. Roles (student, center staff, teacher, administrator) are stored in role_grants and checked in the database functions and policies, never from sign-up data.',
  'migration 28; is_center_member in migration 5', 'Where is the role stored?', 'Saying logging in gives access to everything.');
add(SP, 'What is Row Level Security?', 'Easy',
  'A PostgreSQL feature where policies decide which rows each user can see or change.',
  'RLS is enabled on every public table. For example, students read bookings only where student_id equals their own id.',
  'migration 6 policies', 'What if RLS is off on one table?', 'Saying the app hides rows in Dart.');
add(SP, 'What is a foreign key?', 'Easy',
  'A column that must match a row in another table, keeping relationships valid.',
  'For example bookings.period_id references booking_periods(id), and branches.center_id references centers(id) with cascade delete.',
  'migrations 5 and 6', 'What does ON DELETE CASCADE do?', 'Confusing it with a primary key.');
add(SP, 'What is a database transaction?', 'Medium',
  'A group of operations that succeed or fail together, isolated from others.',
  'Each server function runs in one transaction. request_booking locks the period row, checks and inserts; either the whole thing commits or nothing does.',
  'migration 7 request_booking', 'What isolation level?', 'Saying a transaction just means saving data.');
add(SP, 'Why are server-side functions important?', 'Medium',
  'They keep business rules next to the data so no client can bypass them.',
  'Functions are security definer with a fixed search_path and check auth.uid(). Clients have no insert or update grant on bookings.',
  'migration 6 grants', 'What is security definer?', 'Putting the rules only in the Flutter app.');
add(SP, 'How do you protect database writes?', 'Medium',
  'No direct write grants for status tables; writes go through functions that check the caller.',
  'Plus unique indexes, check constraints and idempotency keys.',
  'migration 6 lines 695-701, 726-740', 'What about the registration form?', 'Relying on obfuscating the API.');
add(SP, 'How does the Flutter application communicate with Supabase?', 'Easy',
  'Through the supabase_flutter client using the project URL and publishable key.',
  'The key comes from a git-ignored configuration file at build time. The session is stored in the platform secure store.',
  'lib/bootstrap.dart:156', 'Where does the key live?', 'Committing the key to the repository.');
add(SP, 'What is an idempotency key and why use one?', 'Hard',
  'A client-generated key that makes a retry return the first result instead of repeating the action.',
  'Bookings have unique (student_id, idempotency_key). If the response is lost, the app retries and gets the same booking.',
  'migration 6 line 171; migration 7 request_booking', 'What if two different keys are sent?', 'Saying it prevents all duplicates; a separate unique index does that.');
add(SP, 'What is a unique partial index?', 'Hard',
  'A unique index that applies only to rows matching a condition.',
  'bookings_one_active allows one live (pending or confirmed) booking per student and period, but a canceled one does not block rebooking.',
  'migration 6 lines 174-175', 'Why not a normal unique constraint?', 'Making the whole pair unique forever.');
add(SP, 'What does SECURITY DEFINER mean?', 'Hard',
  'The function runs with its owner\'s privileges, not the caller\'s.',
  'That is why every such function in the project checks auth.uid() and sets search_path to empty, to avoid privilege misuse.',
  'migration 6, 7', 'Is it dangerous?', 'Saying it bypasses RLS and is therefore fine.');
add(SP, 'How does Realtime work in the app?', 'Medium',
  'Small signal rows are published; the app re-reads when it is in the foreground.',
  'Student events carry no sensitive data and listening stops when the app is backgrounded. Notifications are in-app only.',
  'migration 23; lib/data/live/live_sync.dart', 'Do you use push notifications?', 'Saying push notifications are implemented.');
add(SP, 'What are migrations and why number them?', 'Easy',
  'Versioned SQL files that evolve the schema in order.',
  'The repository has 55; the hosted history lists 1 to 54 and 55 is local only. This keeps the schema reproducible and reviewable.',
  'supabase/migrations; Supabase list_migrations (read-only, 9 Dec 2026)', 'Can you edit an applied migration?', 'Editing old migrations in place (the project explicitly avoids it).');
add(SP, 'How many tables are there?', 'Easy',
  '59 tables in the public schema on the hosted project, all with RLS enabled.',
  'Counted with a read-only table listing. The core booking tables are summarized on slide 8; the full inventory is in appendix A5.',
  'appendix A5', 'Which are the most important?', 'Quoting row counts as if they were all real data.');
add(SP, 'How do you store and show teacher and center photos?', 'Medium',
  'Photos live in Supabase Storage with an illustrated fallback in the app.',
  'The app never recolors or replaces uploaded photos. Demo mode uses illustrated avatars and labels them Demo.',
  'docs/decisions/education-catalog.md', 'Who can upload?', 'Embedding images in the app.');

// ------------------------------------------------------------------ Registration and booking
const RB = 'Registration and booking';
add(RB, 'What is the difference between registration and booking?', 'Easy',
  'Registration is the student\'s annual record at one center; booking reserves a place in one class period.',
  'Registration does not reserve a seat. A booking needs a confirmed registration at that center for the academic year (when the class requires it). The app explains this on the registration screen.',
  'lib/features/registration; migration 6; main slide 6', 'Why two steps?', 'Saying they are the same thing.');
add(RB, 'How do you calculate available seats?', 'Medium',
  'Quota minus the bookings that currently hold a seat; it is derived, never stored.',
  'A booking holds a seat if it is confirmed, or pending with an unexpired hold. period_availability also checks that the period is open, not ended, before the join deadline and that the quota was confirmed within 14 days.',
  'migration 6 lines 224-300', 'Why must the quota be confirmed?', 'Showing the center\'s total capacity.');
add(RB, 'What happens if two students book the last seat simultaneously?', 'Hard',
  'One wins and one is refused with no_seats.',
  'request_booking locks the booking_periods row. The second request waits, then sees zero seats left. Recorded results from the project: 12 students racing for 3 seats gave 3 bookings and 9 refusals.',
  'migration 7 request_booking; docs/decisions/phase-7-platform-hardening.md', 'What if the lock is removed?', 'Saying the app checks the seat count first; that races.');
add(RB, 'How do you prevent duplicate bookings?', 'Medium',
  'Function checks plus a partial unique index and an idempotency key.',
  'already_booked and overlapping refusals are returned by the function, and the unique index bookings_one_active is the final guard.',
  'migration 6 line 174; migration 7', 'What about the same class in another month?', 'Only checking in the UI.');
add(RB, 'What happens when a booking is cancelled?', 'Medium',
  'The status becomes canceled and the seat is released immediately.',
  'A pending request can be canceled any time before expiry. A confirmed booking can be canceled in the app until the notice deadline before the first session, otherwise the student is told to contact the center. A center can cancel with a reason.',
  'migration 7 lines 675-735, 956', 'Is money refunded?', 'Saying cancellation deletes the row.');
add(RB, 'How are booking confirmations handled?', 'Medium',
  'Center staff confirm in the Center Dashboard through decide_booking.',
  'The function re-checks that the student\'s registration is confirmed and that confirmed bookings are below the quota, under the period lock, before setting confirmed. Rejection needs a reason.',
  'migration 7 lines 886-955', 'What if the hold expired?', 'Auto-confirming bookings.');
add(RB, 'What happens if the client sends an invalid request?', 'Medium',
  'The server returns a refusal outcome with a reason, or raises an error if not signed in.',
  'Examples: registration_required, already_booked, overlapping, no_seats, joining_closed. The app maps codes to messages and an unknown code is treated as an error, not ignored.',
  'lib/data/booking/booking_server_codes.dart; supabase_booking_repositories.dart:402-409', 'What about a forged status update?', 'Trusting the client\'s input.');
add(RB, 'Can a malicious user bypass the application\'s validation?', 'Hard',
  'They can call the API, but the database still enforces every rule.',
  'No write grants on status tables, RLS on reads, function checks on caller and state. Seats are decided under a row lock on the server.',
  'main slide 9; migration 6 grants', 'What if they steal the publishable key?', 'Saying the app is unhackable.');
add(RB, 'How do you keep booking operations consistent?', 'Hard',
  'Single-transaction functions, row locks, constraints and derived availability.',
  'Expired holds are excluded at read time, not by a background job; a cron job later cleans up. Confirmation re-checks seats. Status transitions happen only inside functions.',
  'migrations 6, 7, 27', 'What if the cron job stops?', 'Relying on a scheduled job for correctness.');
add(RB, 'What is a hold?', 'Medium',
  'A pending booking reserves the seat for a limited time until the center decides.',
  'The default is 48 hours, configurable by policy between 12 and 72, and never beyond the join deadline. An expired hold shows as Expired and no longer blocks seats.',
  'migration 6 line 78; migration 7 request_booking', 'Who sets the hold length?', 'Saying a pending booking holds the seat forever.');
add(RB, 'Does the app take payments?', 'Easy',
  'No. Payment is shown as due and paid directly to the center.',
  'payment_status is separate from confirmation. Cash receipts are recorded by centers in a separate table; there is no online payment.',
  'migration 32; lib/data/models/booking.dart', 'Could a student pay in the app later?', 'Saying payment confirms the booking.');
add(RB, 'What is the QR ticket?', 'Medium',
  'A server-signed, short-lived QR per lecture of a confirmed booking used for check-in.',
  'It carries no personal data, is valid for about 2.5 minutes, and centers scan it with a browser camera in the Center Dashboard. In the demo build it is a labelled placeholder. A physical camera test is still pending.',
  'docs/decisions/qr-tickets-and-attendance.md; migration 31', 'Can it be copied?', 'Saying the physical camera test passed.');
add(RB, 'What are booking packages?', 'Hard',
  'A package groups lectures (single, month, term, year) with calculated or fixed pricing.',
  'Seats are counted per lecture and shared across a class. This is built and tested locally (migration 55) but not applied to the hosted project, so I present it as local work.',
  'supabase/migrations/20261209000055_booking_packages.sql', 'Why was it needed?', 'Presenting it as already live.');
add(RB, 'What is the registration submission limit?', 'Hard',
  'A configurable limit on how many times a student can submit per year, with a staff-assisted retry.',
  'It stops abuse without permanently blocking a legitimate student.',
  'migration 6 line 77; migration 7 request_submission_retry', 'What is a correction request?', 'Making limits permanent.');

// ------------------------------------------------------------------ Security
const SE = 'Security';
add(SE, 'Can students read another student\'s bookings?', 'Easy',
  'No. RLS limits reads to rows where student_id is the caller.',
  'The policy uses (select auth.uid()). Isolation tests exist for student records.',
  'migration 6 line 724; test/supabase_integration/local_student_isolation_test.dart', 'Can center staff read them?', 'Filtering in the client.');
add(SE, 'Can users directly modify booking data?', 'Medium',
  'No. Clients have only SELECT; changes happen through functions.',
  'The grant statements revoke everything from anon and authenticated and then grant only select to authenticated.',
  'migration 6 lines 695-701', 'And through RPC?', 'Trusting the UI to hide buttons.');
add(SE, 'How are operator permissions controlled?', 'Medium',
  'role_grants rows (center owner or staff) scoped to one center, checked by is_center_member.',
  'Staff are invited with one-time codes. Administrators need two-step verification, and administrators get no bypass of center or teacher checks.',
  'migrations 5, 14, 16-18', 'How are staff removed?', 'Using a shared password.');
add(SE, 'What happens if someone extracts the Supabase public client key?', 'Hard',
  'Nothing sensitive: it is designed to be public and RLS limits what it can do.',
  'The key only identifies the project. Without a user session it can read published catalog data and nothing else. The privileged service-role key is never in the app or repository.',
  'CLAUDE.md hard rule 6; lib/data/auth/supabase_config.dart', 'Could they read all students?', 'Saying the publishable key is a secret.');
add(SE, 'Where should privileged credentials be stored?', 'Medium',
  'In a server-side secret store, never in the app or git.',
  'The repository keeps env files, key.properties and keystores git-ignored. The service-role key is not used by the app.',
  '.gitignore; CLAUDE.md', 'What about the CI?', 'Hard-coding secrets in source.');
add(SE, 'How are protected operations authorized?', 'Medium',
  'Each function checks auth.uid() and the caller\'s role or ownership.',
  'For example decide_booking requires is_center_member for that booking\'s center; cancel_booking requires the booking to belong to the caller.',
  'migration 7', 'What about suspended accounts?', 'Checking only in the UI.');
add(SE, 'How is the session stored on the device?', 'Medium',
  'In the Android Keystore or iOS Keychain through flutter_secure_storage.',
  'A legacy plain-file session is deleted at startup. Sign-out forgets the saved profile.',
  'lib/bootstrap.dart:156-170; lib/data/auth/secure_auth_storage.dart', 'What about PKCE?', 'Using SharedPreferences for tokens.');
add(SE, 'What security issues did your review find?', 'Hard',
  'Several; one example: annual registration was open on the server while only bookings were gated.',
  'Finding 85 was fixed by migration 39 and verified closed on the hosted project. Other findings and their fixes are in the project\'s security reviews.',
  'docs/decisions/accounts-security-review.md; docs/refinement', 'Is the app production-secure?', 'Claiming a full penetration test was done.');
add(SE, 'How do you prevent real bookings before centers agree?', 'Hard',
  'A four-condition server gate plus a platform switch that is off.',
  'Real bookings need a verified center, no suspension, an agreement in effect and the platform flag real_bookings_enabled, which has no setter.',
  'migration 29; docs/refinement', 'Who records agreements?', 'Using a client-side flag.');
add(SE, 'Is email confirmation enabled?', 'Medium',
  'Not on the development project; it must be enabled before real users.',
  'The code handles confirmation and reset links, but production email delivery is still a setup item.',
  'CLAUDE.md; appendix A4', 'Why off?', 'Claiming it is production-ready.');

// ------------------------------------------------------------------ Testing and quality
const TQ = 'Testing and quality';
add(TQ, 'How did you test the application?', 'Easy',
  'Automated Flutter tests, SQL tests, concurrency scripts, static analysis and manual emulator checks.',
  'On 9 Dec 2026 I ran 2,339 passing Flutter tests across five suites (65 skipped, none failed) and flutter analyze found no issues.',
  'editable_sources/logs; appendix A12', 'What is not covered?', 'Quoting coverage percentages (none were measured).');
add(TQ, 'What is the difference between unit, widget and integration tests?', 'Easy',
  'Unit tests check logic, widget tests check UI in a simulated environment, integration tests check a larger flow.',
  'In the project, test/core and test/data are mostly unit tests, test/features are widget tests, test/journeys are multi-screen journeys, and test/supabase_integration uses a local API.',
  'test/ folders', 'Which is slowest?', 'Treating them as the same.');
add(TQ, 'What happens when the internet connection is lost?', 'Medium',
  'Repositories return an OfflineFailure and screens show an offline state with Retry.',
  'Saved profile and session restore offline; catalog data fails gracefully. Idempotency keys make retries safe.',
  'lib/core/result.dart; test/data/auth/supabase_auth_restore_test.dart', 'Does it work fully offline?', 'Claiming offline-first.');
add(TQ, 'How do you verify database security?', 'Hard',
  'SQL tests, isolation tests with real sessions and read-only advisor checks.',
  'The repository has 36 SQL test files. Hosted checks were recorded in the project documents. I did not re-run them for this presentation.',
  'supabase/tests', 'Do you use Supabase advisors?', 'Claiming a third-party audit.');
add(TQ, 'What bugs did you encounter?', 'Medium',
  'Examples: registration open on the server, Arabic letters corrupted in a migration, an ambiguous API embed, a price multiplied by four.',
  'Each is documented with a fix: migration 39, migration 30 with Unicode escapes, a guarded embed test, and booking packages with calculated pricing.',
  'CLAUDE.md; engineering_challenges.md', 'How did you find them?', 'Saying there were no bugs.');
add(TQ, 'How did you resolve them?', 'Medium',
  'Reproduce, fix in a numbered migration or code change, add a test, verify, document.',
  'The documents record the cause and the verification step for each fix.',
  'docs/refinement', 'Do you have regression tests?', 'Fixing without a test.');
add(TQ, 'What is static analysis?', 'Easy',
  'Checking code for errors and style issues without running it.',
  'flutter analyze reported no issues on the student app (71 s).',
  'logs/analyze_root.log', 'Which lints?', 'Confusing it with testing.');
add(TQ, 'Why are some tests skipped?', 'Medium',
  'They need a local API or database that is not running by default.',
  '63 in the root app and 2 in the admin dashboard. They are covered by separate local suites.',
  'logs/flutter_test_root.log', 'Did they ever fail?', 'Hiding the skipped count.');
add(TQ, 'What was manually tested?', 'Medium',
  'The app on the Android emulator, including the full registration, booking and schedule journey.',
  'Some manual acceptance checks remain pending and are not claimed as passed.',
  'docs/manual-verification-checklist.md', 'On a real phone?', 'Claiming everything was tested on iOS.');
add(TQ, 'How do you keep demo data out of production?', 'Hard',
  'Release scans, environment guards and compiled-out prototype code.',
  'A scan tool searched release builds for demo content, and the database can refuse demo rows in a production environment.',
  'tool/release_scan; migration 36', 'Is production created?', 'Saying production exists.');

// ------------------------------------------------------------------ Deployment and future
const DF = 'Deployment and future development';
add(DF, 'Where is the backend hosted?', 'Easy',
  'On Supabase Cloud, a development project (Frankfurt region chosen for development).',
  'There is no production project yet.',
  'docs/decisions/auth-completion-plan.md', 'Why Frankfurt?', 'Saying it is hosted in Egypt.');
add(DF, 'What is required before a production launch?', 'Hard',
  'A separate production project, signed builds, legal and privacy decisions, email delivery, written center agreements and security checks.',
  'These are documented in docs/production and marked as not done.',
  'docs/production', 'How long would it take?', 'Giving a made-up date.');
add(DF, 'How would you handle thousands of users?', 'Hard',
  'Index and measure, move heavy reports to set-based SQL, and scale the Supabase plan.',
  'The project measured 30,000 bookings and recorded the slow pages. I would repeat measurements before launch.',
  'docs/decisions/phase-7-platform-hardening.md', 'Would you add caching?', 'Saying it will "just scale".');
add(DF, 'What would you improve next?', 'Medium',
  'Finish manual acceptance, prepare production and run a pilot with one real center.',
  'After that: booking experience improvements and the future ideas on the roadmap.',
  'main slide 11', 'What about parent accounts?', 'Adding unrelated new features.');
add(DF, 'What are the current technical limitations?', 'Medium',
  'Single development backend, no push notifications, English only, no iOS run, packages not yet on hosted.',
  'iOS builds need a Mac or a cloud macOS service.',
  'appendix A15', 'Does it run on iOS?', 'Saying iOS was tested.');
add(DF, 'How is the app built for release?', 'Medium',
  'With a release configuration that requires APP_ENV and signing from a git-ignored key.properties.',
  'Release builds refuse to start with demo data. There is a build script that checks the environment file first.',
  'tool/build; lib/core/app_environment.dart', 'Is it signed?', 'Claiming a store upload happened.');
add(DF, 'Is the Android application ID final?', 'Medium',
  'It is configured as com.thanawia.app, with .dev for debug builds, but domain ownership must be confirmed before a store upload.',
  'The identifiers are unused on the stores today per the production notes.',
  'android/app/build.gradle; docs/production/identifiers.md', 'Who owns the domain?', 'Saying the identifier is already registered.');
add(DF, 'What is the future roadmap?', 'Easy',
  'Educational materials marketplace, expanded center coverage, broader teacher onboarding, booking improvements.',
  'These are ideas, not implemented features.',
  'main slide 11', 'Which comes first?', 'Presenting future items as done.');
add(DF, 'What did you personally build?', 'Medium',
  'The presenter should answer in their own words about the parts they can explain.',
  'The project was built with AI assistance as recorded in the project documents (solo founder with AI assistance, ADR-001). Be ready to explain any file you present, and be honest about which parts you reviewed.',
  'docs/decisions/ADR-001-app-architecture.md context', 'Can you explain this function?', 'Claiming sole authorship if that is not accurate.');
add(DF, 'Why is Smart App Control relevant?', 'Hard',
  'It occasionally blocked build tools on the development machine; no setting was changed.',
  'It affected local builds, not the app\'s design. It is mentioned only as an environment limitation.',
  'CLAUDE.md', 'Did it delay delivery?', 'Turning it into an excuse.');

module.exports = Q;
