# Code walkthrough

Open these files in VS Code in this order. Paths are relative to the repository root; line numbers checked on 9 Dec 2026 and may drift. No source file was modified for this presentation.

## 1. `lib/main.dart` and `lib/bootstrap.dart`
- **Purpose:** `main()` only calls `bootstrap()` (the composition root).
- **Key lines:** `bootstrap()` at `lib/bootstrap.dart:78`; `Supabase.initialize(...)` at `:156` with secure session storage and a PKCE verifier store; demo auth fallback only outside release builds.
- **Interacts with:** `lib/core/app_environment.dart` (refuses release builds without `APP_ENV`), provider overrides, `ThanawiaApp`.
- **Questions:** Why a composition root? Where does the key come from?
- **Simple explanation:** "This is where the app is wired together once. Screens never create Supabase clients."

## 2. `lib/app.dart` and `lib/routing/app_router.dart`
- **Purpose:** `ThanawiaApp` (`app.dart:12`) is a `ConsumerStatefulWidget` with an `AppLifecycleListener` (live updates only in the foreground). `appRouterProvider` (`app_router.dart:61`) builds go_router.
- **Key lines:** `redirect` at `:72` (reset-password, sign-in, study gate); `StatefulShellRoute.indexedStack` at `:133` for the four tabs; tab labels in `lib/routing/app_shell.dart:110-125`.
- **Questions:** How do deep links survive onboarding? Why a shell route?
- **Simple explanation:** "One redirect function decides where a user may be; each tab keeps its own history."

## 3. Authentication: `lib/data/auth/supabase_auth_repository.dart`
- **Key lines:** `restore()` `:113`; `signUp` `:242`; `signIn` `:303` (optional CAPTCHA, `signInWithPassword`, errors mapped to `AuthRefusal`); `signOut` `:378`; `deleteAccount` `:465`. Session storage: `lib/data/auth/secure_auth_storage.dart:95` (`SecureSessionStorage`).
- **Questions:** Where is the session stored? What happens offline?
- **Simple explanation:** "Supabase checks the password; the session lives in the phone's secure store."

## 4. Result type: `lib/core/result.dart`
- **Key lines:** `Result` `:4`; `Failure` `:42`; `NotFoundFailure` `:47`; `OfflineFailure` `:61`; `UnexpectedFailure` `:76`.
- **Simple explanation:** "Functions return success or a known failure instead of crashing."

## 5. State management: `lib/features/booking/presentation/booking_notifiers.dart`
- **Key lines:** `BookingReviewNotifier` `:320`; `request()` `:425` creates an idempotency key (`_key`, `:324`) and calls the repository. Other notifiers: `lib/features/explore/presentation/explore_notifier.dart:44`, `lib/features/schedule/presentation/schedule_notifier.dart:54`.
- **Simple explanation:** "The screen asks the Notifier; the Notifier asks the repository; the state flows back."

## 6. Repository interface and Supabase implementation
- `lib/data/booking/booking_repository.dart:18` (`BookingRepository`: `group`, `request`, `mine`, `get`, `cancel`).
- `lib/data/supabase/supabase_booking_repositories.dart:280` (`SupabaseBookingRepository`); `request` at `:390-411` calls the RPC `request_booking` and maps `requested` / `refused`.
- `lib/data/supabase/supabase_student_records.dart:45` (`guard`).
- **Questions:** Why RPC for writes? How are refusals shown?

## 7. Teacher discovery
- `lib/data/listings/supabase_listings_repository.dart:263` (`searchTeachers`), query helpers in `lib/data/listings/listing_query.dart`, matching in `listing_matching.dart`; screen `lib/features/explore/presentation/explore_screen.dart`.

## 8. Models and statuses: `lib/data/models/booking.dart`
- `BookingStatus` `:253` (pending, confirmed, rejected, canceled); `BookingView` `:257` adds awaiting, expired, completed (derived at read time).

## 9. Database: `supabase/migrations/20261126000006_registration_booking.sql`
- Tables `registrations` `:126`, `bookings` `:152`; unique partial indexes `registrations_one_active` and `bookings_one_active` (`:148`, `:174`); `booking_holds_seat` `:224`; `period_availability` `:235`; grants and policies `:695-740`.

## 10. Server booking functions: `supabase/migrations/20261126000007_registration_workflow.sql`
- `request_booking` `:573` (row lock `for update`, idempotent replay, registration/duplicate/overlap/seat checks, insert pending hold); `cancel_booking` `:675`; `decide_registration` `:738`; `decide_booking` `:886`; `cancel_booking_by_center` `:956`; `expire_holds` `:999`.
- **Simple explanation:** "Lock the period, check everything, then write. Nobody else can sneak in between."

## 11. Tests worth opening
- `supabase/tests/registration_booking_test.sql` (rolled-back SQL test).
- `supabase/local-postgres/concurrency_test.py` (`STUDENTS = 12`, `QUOTA = 3` at `:29-30`; `--no-lock` control).
- `test/data/booking/booking_rules_test.dart`, `test/journeys/prototype_journey_test.dart`, `test/policy/booking_isolation_test.dart`.

## If asked about migration 55
Booking packages (`supabase/migrations/20261209000055_booking_packages.sql`) are tested locally and **not applied** to the hosted project.
