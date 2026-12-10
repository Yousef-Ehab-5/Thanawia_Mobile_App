# Thanawia: project overview

Status: verified against the repository and the hosted development schema on 9 Dec 2026.
Evidence key: `PRD` = docs/documents/PRD.md, `CLAUDE` = CLAUDE.md, `code` = source tree, `db` = hosted development project (read-only inspection).

## Vision and problem
Thanawia is a mobile app for Egyptian secondary-school students and their parents to find teachers and educational centers, compare branches, schedules and prices, register for the academic year and book a place in a class that the center confirms (PRD §1). The problems it addresses (PRD §2): information scattered across Facebook pages, WhatsApp groups and word of mouth; no clear view of where and when a teacher teaches or what it costs; comparing options takes many calls; study materials are a separate errand.

## Solution
One Flutter app (Android and iOS targets) on one Supabase backend, plus three Flutter Web dashboards for centers, teachers and administrators. Rules (seat availability, status changes, authorization) are enforced in PostgreSQL, not in the app.

## Target users and market
- **Students** own accounts, registrations and bookings (PRD §4).
- **Parents** use discovery; there is no parent account type. Parent-managed accounts are deferred.
- **Teachers and centers** use the dashboards. Egypt; pilot area Shoubra (Cairo) and Shoubra El Kheima (PRD §3). English UI only in V1.

## Educational systems and grades
Seen in the running app (demo data): Thanaweya Amma and Egyptian Baccalaureate; Secondary 1, 2 and 3; tracks such as Scientific and Literary. The hosted reference tables (education_systems, grades, academic_tracks, subjects) hold the authoritative lists; their contents were not enumerated for this package.

## What the student app does (verified in code and seen running)
Accounts and study profile; Home, Explore (search, subject, grade, area, mode, price filters); teacher profile with classes and prices; centers and branches; annual center registration; booking packages (session, month, term, year) with a held seat; staff confirmation; Schedule of confirmed lectures; QR ticket; in-app notifications; profile, study preferences, sign out, delete account.

## Business value (intended, not measured)
Students and parents: simpler discovery, transparent class information, convenient booking requests, better organization. Teachers and centers: more digital visibility, simpler registration, organized bookings, improved accessibility. No usage or revenue data exists.

## Differentiation
Branch-level information in one place; booking that is confirmed by the center rather than assumed; server-enforced seat integrity; no online payments (cash receipts are recorded by centers); one backend for four interfaces.

## Current status
Implemented and integrated on a development Supabase project: the student app and three dashboards. Not done: production project, store listings, public launch. Real registration and booking are gated per center and class; on the development project the platform switch reads ON, one class has a booking authorization and no center has opened annual registration (observed 9 Dec 2026). See `05_infographic_references/implementation_status.md`.

## Future enhancements (not delivered)
Production environment and store release; written agreements and wider center coverage; Arabic UI; parent-managed accounts; online payments, ratings and reviews are explicitly out of scope today.
