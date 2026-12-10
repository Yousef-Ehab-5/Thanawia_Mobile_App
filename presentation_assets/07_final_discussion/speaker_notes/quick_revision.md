# Quick revision (read 10 minutes before)

**One minute:** Thanawia is a Flutter app (Android and iOS) that helps Egyptian secondary-school students find teachers and centers, compare classes, register, book and follow a schedule. Supabase (PostgreSQL, Auth, Realtime) is the backend; booking rules run in database functions. It is a prototype on a development backend; real bookings are disabled.

**Features:** Home | Explore | Schedule | Profile; sign-up with study details; teacher and center discovery; annual registration; class booking with seat holds; schedule with QR ticket; account deletion.

**Architecture:** feature-first MVVM, Riverpod 3 Notifiers, repository interfaces (Demo and Supabase), `Result<T>`, bootstrap = composition root. Not Clean Architecture or BLoC.

**Data flow:** View, Notifier, Repository, supabase_flutter (PostgREST reads, RPC writes), PostgreSQL function, tables.

**Database:** 59 tables, RLS on all. centers 1-N branches 1-N offerings (classes) 1-N booking_periods 1-N period_sessions; teachers N-M centers (affiliations); registrations (student, center, year); bookings (student, period).

**Registration vs booking:** registration = yearly record at a center; booking = one class period. Both pending until staff decide.

**Overbooking:** `request_booking` locks the period row, checks, inserts a pending hold; unique partial indexes and idempotency key; expired holds excluded at read time; `decide_booking` re-checks seats.

**AuthN vs AuthZ:** Supabase Auth proves identity; `role_grants` + policies + functions decide access. **RLS:** row policies per table; students see only their own rows. Public key is safe because of RLS; no write grants on status tables.

**Why:** Flutter = one codebase (+3 web dashboards); Supabase = PostgreSQL + Auth + RLS; PostgreSQL = relational integrity. Retrospective justifications for Flutter/Supabase; ADR-001 documents the architecture.

**Challenges:** overbooking, hold expiry at read time, server-side gate (finding 85, migration 39).

**Status (9 Dec 2026):** tests 2,339 passed, 65 skipped, 0 failed; analyzer clean; hosted history 1 to 54; migration 55 local only; no production, no store release, no online payment, no push notifications.

**Planned:** production launch, marketplace, more centers and teachers, booking improvements.

**Top 20 questions:** why this problem; target users; difference from WhatsApp; limitations; monetization (undefined); Flutter vs native; navigation; state management; async; backend communication; architecture name; why repositories; where validation runs; Supabase vs Firebase; RLS; transaction; last-seat race; duplicate bookings; cancellation; can the client be bypassed. Answers: `discussion_preparation/technical_questions_and_answers.md`.
