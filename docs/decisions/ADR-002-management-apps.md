# ADR-002: Management applications (Center, Teacher, Admin dashboards)

| | |
|---|---|
| Date | 27 Nov 2026 |
| Status | Accepted (owner instruction of 27 Nov 2026: build the three dashboards in Flutter Web on the existing Supabase backend) |
| Supersedes | the "portals postponed" priority of 26 Nov 2026; extends ADR-001 |

## Decision

1. **One repository, separate applications.** The student app stays where it is (repository root, package `thanawia`, Android and iOS only). Each dashboard is its own Flutter project under `apps/` with the **web** platform only: `apps/center_dashboard` now, `apps/teacher_dashboard` and `apps/admin_dashboard` in their phases.
2. **Reuse by path dependency, extract later.** A dashboard depends on the root package (`thanawia: path: ../..`) and reuses its domain models, `core/`, the Supabase repositories (`lib/data/supabase/`), the booking server codes, the display formatters and the design system. Nothing in the student app moved, so its behaviour and tests are untouched. When a second dashboard needs the same pieces, they are extracted into `packages/` (`thanawia_core`, `thanawia_data`, `thanawia_design`) in a separate, test-guarded step.
3. **One backend, one booking engine.** Dashboards call the same server functions as the student app (`request_booking`, `decide_booking`, `cancel_booking_by_center`, `decide_registration`, `return_registration_for_correction`, ...). No dashboard writes a status column; every decision is re-checked on the server (grant, status, version, seats, holds).
4. **Authorization comes from `role_grants`.** Center dashboards use active `center_owner` / `center_staff` grants (the same table `is_center_member()` reads); teachers use `teacher`; administrators `thanawia_admin`. Grants are created by administrators through audited server functions (Admin phase), never by sign-up or client code.
5. **Fonts:** a dashboard registers the student app's Inter files at start with `FontLoader` (they are bundled with the `thanawia` package), so no font file is copied.
6. **Sync:** the Center Dashboard reads the console again every 20 seconds and after each decision. **Amended 27 Nov 2026 (Phase 4E):** migration 11 adds `bookings` and `registrations` to the `supabase_realtime` publication; the dashboard listens (Realtime applies RLS, so a center hears only its own rows), treats each event only as a signal to read the console again through the usual functions, and slows polling to every 60 seconds while connected. Polling at 20 seconds remains the fallback when the connection is lost.

**Amended 28 Nov 2026 (Phase 5, Teacher Dashboard):**
- Decision 2 applied: the pieces both dashboards need (sign-in screen, page layout, brand mark, fonts, image picking, load failures) are in `packages/thanawia_dashboard_kit`; the Center Dashboard's tests passed unchanged after the move.
- Teachers read through SECURITY DEFINER functions that check an active `teacher` grant (migration 15): classes, schedule (period sessions with `session_changes`), roster (confirmed bookings of their own groups, minimum fields), centers, profile, overview, report, notifications. Affiliation decisions reuse `decide_teacher_assignment`. No second booking, schedule or affiliation system.
- Teacher sync: triggers write `teacher_events` (no student data; readable by that teacher only) and the table is in `supabase_realtime`. The Teacher Dashboard listens to its own rows as a signal and reads again; polling every 20 seconds (60 while live) is the fallback. Teachers are never subscribed to `bookings`.

## Consequences

- Web builds include the root package's assets that the dashboard does not use (demo images, about 1 MB); acceptable until the packages are extracted.
- Strings in the dashboards are English literals for now (the student app's l10n is app-specific); they move to an ARB when a second language is in scope.
- `flutter analyze` at the repository root also analyzes `apps/`; each app runs its own `flutter test`.
