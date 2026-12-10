# Thanawia: English presentation script

Presenter: Yousef Ehab Disoki. Total speaking time for the 12 main slides: about 14:00 (before the live demo).

Speak slowly and look at the instructor, not the slide. The script is a guide: say it in your own words. Facts that must stay exact are marked **(exact)**.

---

## Slide 01: Thanawia

**Duration:** about 0:45

### Suggested script

Good morning. My name is Yousef Ehab Disoki, and this is Thanawia, my final project for the Digital Egypt Pioneers Initiative, in the Cross-Platform Mobile App Developer track.

Thanawia is a mobile app that connects secondary school students in Egypt with the right teachers and educational centers. The idea is in the tagline: Find. Compare. Book. Learn.

In the next few minutes I will explain the problem, the solution, and how I built it. After that, I will show you the real app running.

### Main talking points

- Name, program, track
- One-sentence product: teachers and centers for secondary school students
- Roadmap of the talk: problem, solution, engineering, live demo

### Transition

> Let me start with the problem Thanawia is trying to solve.

### If the instructor interrupts

**Question:** Is the app already published on the stores?

**Suggested response:** Not yet. It runs on a hosted development backend, and store release is planned. Real bookings are also switched off on purpose until centers sign written agreements. Today everything I show is built and tested, but it is a prototype with demo data.

---

## Slide 02: The problem

**Duration:** about 1:00

### Suggested script

When a secondary school student wants a class, the information is spread across many places: flyers, social media pages, phone calls and group chats.

I grouped this into four problems. First, the information is fragmented. Second, it is hard to find the right teacher, because there is no single place to compare. Third, registration and booking are manual: seats are reserved by phone or message. And fourth, the student has to keep the schedule in chats and in memory.

I am not showing market statistics here, because I do not want to invent numbers. This is the problem as described in my project brief.

### Main talking points

- Four problems: fragmented information, hard teacher discovery, manual registration and booking, scattered schedules
- No invented statistics: qualitative framing only

### Transition

> So the question was: what if all of this lived in one place?

### If the instructor interrupts

**Question:** Do you have market research or numbers to prove the problem?

**Suggested response:** I am not presenting statistics. The framing is qualitative, from my project brief. Validating it with real centers and students is part of the pilot phase, and that is also why real bookings are not enabled yet.

---

## Slide 03: The solution

**Duration:** about 1:00

### Suggested script

Thanawia is one platform between students and the teachers and centers they want to learn from.

A student can discover teachers, explore educational centers and their branches, and compare the available classes with their times and prices. Then they can register and book digitally, and follow everything in a personal schedule.

What you see on the right is the real application, not a mock-up. The demo teachers shown are fictional and labelled Demo.

### Main talking points

- Students and parents on one side, teachers and centers on the other
- Five capabilities: discover, explore, compare, register and book, schedule
- Screens are real; demo data is fictional and labelled

### Transition

> Now, who is this for, and what value does it give each of them?

### If the instructor interrupts

**Question:** Why not just use WhatsApp groups or Facebook pages?

**Suggested response:** Those are good for announcements, but they cannot compare classes, count seats, or prevent two students taking the last seat. Thanawia puts structured data and a booking engine behind the same experience.

---

## Slide 04: Target market and business value

**Duration:** about 1:00

### Suggested script

The users are secondary school students, parents, teachers and educational centers.

The app supports the two Egyptian systems in the reference data: Thanaweya Amma and the Egyptian Baccalaureate, and the three secondary grades.

These are the intended benefits for each group. They are expected benefits, not measured results, and I am not making revenue or market-size claims. One honest note: the accounts today belong to students. Parent-managed accounts are planned for later.

### Main talking points

- Four user groups
- Two education systems, three grades, verified in the database reference data
- Benefits are intended, not measured
- Parent-managed accounts are not built yet

### Transition

> Let me show what the application actually does.

### If the instructor interrupts

**Question:** How will Thanawia make money?

**Suggested response:** I have not defined or validated a monetization model, so I do not want to guess. The app takes no online payments today. Payment for a class is made directly to the center, outside the app.

---

## Slide 05: Core application features

**Duration:** about 1:15

### Suggested script

The app has four tabs: Home, Explore, Schedule and Profile. Behind them are six modules.

One: authentication and personalization. The student signs up with study details, and Home is scoped to their area and grade. Two: teacher discovery with search, filters and full profiles. Three: educational centers, with branches and classes. Four: registration and booking. Five: the personal schedule, with notifications and a QR ticket for each lecture. Six: account management, including deleting the account.

Everything on this slide exists in the code and I have run it on the emulator.

### Main talking points

- Home | Explore | Schedule | Profile
- Six modules, all implemented
- QR ticket and notifications are part of the schedule module

### Transition

> Let me walk through the main user journey from the first screen to the schedule.

### If the instructor interrupts

**Question:** Is there a payment feature?

**Suggested response:** No. There is no online payment. The app only shows what is due and states that payment is made directly to the center. A payments phase would need its own approval and design.

---

## Slide 06: Mobile experience and user journey

**Duration:** about 1:15

### Suggested script

This is the main journey, with real screenshots from the app running on the Android emulator.

The student creates an account, discovers teachers, and picks a center and a class. Then there are two separate steps, and this is important. Registration creates the student's record at a center for the academic year. Booking reserves a place in one specific class. Registration does not reserve a seat.

Both are requests. They stay pending until center staff confirm them. Only then do the sessions appear in the student's schedule.

### Main talking points

- Seven steps: account, discover, select class, register, book, confirmation, schedule
- Registration once a year per center; booking per class period
- Nothing is confirmed until the center decides
- Demo screens use a simulated center

### Transition

> Now let me show how it is built, starting with the architecture.

### If the instructor interrupts

**Question:** Who confirms a booking?

**Suggested response:** Center staff, through the Center Dashboard. In the live demo I use a simulated staff console that is only included in development builds, to show the same status changes.

---

## Slide 07: System architecture

**Duration:** about 1:30

### Suggested script

The app is built with Flutter, so one Dart codebase runs on Android and iOS. The structure is feature first, with an MVVM style. Views only draw the screen. Each screen has a ViewModel, which is a Riverpod Notifier that holds the state. ViewModels talk only to repositories.

Repositories are interfaces. Each one has a demo implementation and a Supabase implementation, so I can switch the data source without touching the screens, and I can test without a network. They return a Result object instead of throwing errors.

The backend is Supabase: authentication, the REST API and realtime. The important business rules run inside PostgreSQL functions, not in the app. The app never writes booking statuses itself.

### Main talking points

- Feature-first MVVM with Riverpod 3 (documented in ADR-001)
- Views, ViewModels, Repositories, Supabase, PostgreSQL functions, tables
- Repositories: Demo and Supabase implementations; Result<T> instead of exceptions
- Rules enforced on the server

### Transition

> The foundation of all of that is the database design.

### If the instructor interrupts

**Question:** Is this Clean Architecture or BLoC?

**Suggested response:** No. I call it feature-first MVVM with Riverpod, because that is what the code and ADR-001 describe. It borrows the idea of separated layers, but I do not claim it is Clean Architecture.

---

## Slide 08: Database design

**Duration:** about 1:15

### Suggested script

The data is relational, so I used PostgreSQL through Supabase. A center has branches. A teacher teaches through classes, which the database calls offerings, and each class belongs to a branch. A class has booking periods, and each period has a list of sessions.

A student has a registration at a center for an academic year, and bookings for periods. Foreign keys keep these links valid, and unique indexes and check constraints protect the rules, for example one active registration per student, center and year.

There are 59 tables on the hosted project, and row level security is enabled on every one of them. The full diagram is in the technical appendix.

### Main talking points

- centers, branches, offerings, booking_periods, period_sessions
- registrations and bookings link students to centers and periods
- Primary and foreign keys, unique indexes, check constraints
- 59 tables, RLS on all of them

### Transition

> The most interesting part of that design is how booking works, so let me show it.

### If the instructor interrupts

**Question:** Why PostgreSQL and not Firebase or MongoDB?

**Suggested response:** The data is highly relational and needs transactions and constraints. Seats, registrations and bookings must stay consistent, and PostgreSQL gives row locks, unique indexes and server functions for that. That is a retrospective justification as well as a design choice.

---

## Slide 09: Registration and booking engine

**Duration:** about 1:45

### Suggested script

Booking is the heart of the system. The app calls one server function, request_booking, with the class period and an idempotency key.

Inside PostgreSQL, the function first locks the row of that period. Then it checks: is this a repeated request, is the student registered, is the booking duplicated or overlapping, and are seats left. If everything passes, it inserts a pending booking that holds a seat for a limited time.

Now the last seat example. Two students send a request at the same moment. The first one gets the lock and takes the seat. The second one waits for the lock, then sees that no seats are left and gets a clear refusal. This is why the check and the insert are not done in the app.

The app only shows availability. The server decides. The client has no permission to write booking rows at all.

### Main talking points

- request_booking: lock period row, check, insert pending hold
- Confirmation by center staff re-checks the seat
- Idempotency key makes retries safe
- Expired holds are excluded when read
- Client validation is convenience; server enforcement is the rule

### Transition

> Let me summarize security, testing and the real challenges.

### If the instructor interrupts

**Question:** Can a malicious user bypass the validation in the app?

**Suggested response:** They can call the API directly, but it does not help. The rules live in the database function, the tables have no insert or update permission for clients, and Row Level Security limits reads to the student's own records.

---

## Slide 10: Security, testing and engineering challenges

**Duration:** about 1:30

### Suggested script

For security, I use Supabase Authentication, Row Level Security on every table, role grants for staff, teachers and administrators, and server functions that check who is calling. Clients cannot write status columns.

For testing: across the student app, the three dashboards and the shared package, 2,339 Flutter tests pass, 65 are skipped, and none fail. I ran them before this presentation. They include unit, widget and journey tests, and there are also SQL tests for the database, real concurrent-connection tests for overbooking, static analysis, and manual testing on the emulator.

I want to highlight three challenges: preventing overbooking, expired holds that must not block seats, and a security review finding where annual registration was open on the server while only bookings were gated. Each one has a decision and a result.

### Main talking points

- Auth, RLS, role grants, server functions, no client writes to status
- Tests: 2,339 passed, 65 skipped, 0 failed across 5 Flutter suites (run on 9 Dec 2026)
- Challenges: overbooking, expiry at read time, server-side gate

### Transition

> Finally, where the project stands and what comes next.

### If the instructor interrupts

**Question:** Why are 63 tests skipped?

**Suggested response:** They are integration tests that need a local test API and database running. They are skipped by default, and they are covered by separate database and local-API suites.

---

## Slide 11: Development roadmap and deployment

**Duration:** about 1:00

### Suggested script

The project followed six phases. Planning and design are done. Mobile development is done for the student app and for the three web dashboards. Backend integration is done on the hosted development project. Testing and refinement is in progress, with some manual acceptance checks still pending.

The last phase, production launch, is planned. There is no production project and no store release yet. Today the app talks to Supabase Cloud, which stores the data in PostgreSQL. Later the Flutter app would be released through Google Play and the App Store.

Future ideas include an educational materials marketplace, more centers, more teachers, and better booking experiences. These are future, not implemented.

### Main talking points

- Six phases with honest status; launch is planned
- Hosted now: app, Supabase Cloud, PostgreSQL (development project)
- Planned: Google Play and App Store
- Future ideas are separate from implemented features

### Transition

> Let me close with the main message and then show the app.

### If the instructor interrupts

**Question:** What is needed before a public launch?

**Suggested response:** A separate production backend, signed app builds, written agreements with centers, legal and privacy decisions, email delivery setup, and security checks. These are documented as open items, and I do not claim they are done.

---

## Slide 12: Conclusion and live demonstration

**Duration:** about 0:45

### Suggested script

To summarize: Thanawia has three pillars. Discover, book, organize.

It brings educational discovery, class booking and academic organization together in one mobile experience, backed by a relational database and server-enforced rules.

Now I will show the real app. After that, I am happy to answer questions, and I can open the technical appendix for any detail.

### Main talking points

- Discover, Book, Organize
- Verified outcomes: working app, hosted backend, server-enforced booking
- Move to live demo, then questions

### Transition

> Starting the live demonstration.

### If the instructor interrupts

**Question:** What would you improve next?

**Suggested response:** Finish the pending manual acceptance tests, prepare the production environment, run a pilot with a real center, and improve the booking experience based on feedback.

---

## Facts that must stay exact

- Hosted backend: a Supabase **development** project; migration history lists 1 to 54 (checked read-only on 9 Dec 2026); migration 55 (booking packages) is local only.
- Tests run on 9 Dec 2026: 2,339 Flutter tests passed across five suites, 65 skipped, 0 failed; `flutter analyze` reported no issues on the student app.
- 59 tables in the public schema, Row Level Security enabled on all.
- Real bookings are disabled; no production project, store release or online payment exists.
- Demo teachers and centers shown in the screenshots are fictional and labelled Demo.
