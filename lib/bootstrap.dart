import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:supabase_flutter/supabase_flutter.dart'
    show FlutterAuthClientOptions, Supabase;

import 'package:thanawia/app.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/data/auth/auth_links.dart';
import 'package:thanawia/data/auth/auth_repository.dart';
import 'package:thanawia/data/auth/secure_auth_storage.dart';
import 'package:thanawia/data/auth/supabase_auth_repository.dart';
import 'package:thanawia/data/auth/supabase_config.dart';
import 'package:thanawia/data/booking/booking_repository.dart';
import 'package:thanawia/data/booking/group_directory_repository.dart';
import 'package:thanawia/data/booking/notifications_repository.dart';
import 'package:thanawia/data/booking/schedule_repository.dart';
import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/books/books_repository.dart';
import 'package:thanawia/data/demo/demo_auth_repository.dart';
import 'package:thanawia/data/demo/demo_booking_providers.dart';
import 'package:thanawia/data/demo/demo_booking_repositories.dart';
import 'package:thanawia/data/demo/demo_booking_world.dart';
import 'package:thanawia/data/demo/demo_books_repository.dart';
import 'package:thanawia/data/demo/demo_listings_repository.dart';
import 'package:thanawia/data/demo/demo_staff_repositories.dart';
import 'package:thanawia/data/demo/prototype_demo_data.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/launch/url_launcher_external_launcher.dart';
import 'package:thanawia/data/listings/listings_repository.dart';
import 'package:thanawia/data/profile/account_profile_repository.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/data/registration/registration_repository.dart';
import 'package:thanawia/design_system/fonts/inter_font_license.dart';

/// Composition root (ADR-001): the one place where the app is assembled.
///
/// Order matters:
/// 1. Bind Flutter, so plugins and assets are available.
/// 2. Install error handlers before anything else can fail.
/// 3. Register bundled licenses.
/// 4. Create infrastructure (clock, data source) and inject it by overriding
///    the placeholder providers.
/// 5. Run the app inside the root [ProviderScope].
///
/// [overrides] are applied after the defaults (e.g. for manual testing).
Future<void> bootstrap({List<Override> overrides = const <Override>[]}) async {
  WidgetsFlutterBinding.ensureInitialized();
  _installErrorHandlers();
  registerInterFontLicense();

  // Accounts: the real backend when it is configured, in-memory accounts
  // otherwise. Created here, before the first screen, so a saved session is
  // restored and the app opens on the right screen.
  final auth = await _createAuthRepository();

  runApp(
    ProviderScope(
      overrides: [
        clockProvider.overrideWithValue(const SystemClock()),
        externalLauncherProvider.overrideWithValue(
          const UrlLauncherExternalLauncher(),
        ),
        authRepositoryProvider.overrideWithValue(auth),
        // Nobody gets past sign-in and create-account until signed in.
        authRequiredProvider.overrideWithValue(true),
        // The study details are the signed-in student's profile (a row in the
        // database with the real backend), and they reload for another student.
        accountScopeProvider.overrideWith(
          (ref) => ref.watch(currentAccountProvider)?.id,
        ),
        profileRepositoryProvider.overrideWith(
          (ref) => AccountProfileRepository(ref.watch(authRepositoryProvider)),
        ),
        ..._dataSourceOverrides(),
        ...overrides,
      ],
      child: const ThanawiaApp(),
    ),
  );
}

/// The accounts repository: Supabase when `SUPABASE_URL` and
/// `SUPABASE_PUBLISHABLE_KEY` were given to the build, in-memory otherwise.
Future<AuthRepository> _createAuthRepository() async {
  if (SupabaseConfig.isConfigured) {
    // The session and the PKCE verifiers live in the platform's secure store
    // (Android Keystore, iOS Keychain), never in plain shared preferences; only
    // our own redirect links are treated as sign-in links.
    const store = FlutterSecretStore();
    await Supabase.initialize(
      url: SupabaseConfig.url,
      publishableKey: SupabaseConfig.publishableKey,
      authOptions: FlutterAuthClientOptions(
        localStorage: SecureSessionStorage(store),
        pkceAsyncStorage: const SecureCodeVerifierStorage(store),
        detectSessionInUriPredicate: isAuthCallbackUri,
      ),
    );
    // Older builds saved the session in a plain file: delete it (no migration).
    await removeLegacyPlainSession();
    final repository = SupabaseAuthRepository(Supabase.instance.client);
    await repository.restore();
    return repository;
  }
  debugPrint(
    'No Supabase configuration: accounts are in memory and are lost when the '
    'app closes. Run with --dart-define-from-file=env/supabase.json.',
  );
  return DemoAuthRepository(clock: const SystemClock());
}

/// Chooses the repositories. Screens never know which data source is used.
///
/// - **Debug and profile builds:** the fictional demo data (labelled "Demo").
/// - **Release builds:** demo data is never allowed (DS-9, PRD FR-13). The
///   production (Supabase) repositories arrive in Phase 7; until then a release
///   build refuses to start. Because [kReleaseMode] is a compile-time
///   constant, the demo branch below is left out of release builds entirely.
List<Override> _dataSourceOverrides() {
  if (kReleaseMode) {
    throw StateError(
      'No production data source yet (Phase 7). Release builds never use '
      'demo data (DS-9).',
    );
  }
  return [
    listingsRepositoryProvider.overrideWith(
      (ref) => DemoListingsRepository(
        clock: ref.watch(clockProvider),
        data: prototypeDemoData(),
      ),
    ),
    demoDataActiveProvider.overrideWithValue(true),
    // The labelled local simulation of registration, booking and Schedule
    // (plan section 10): one in-memory world behind the three Demo repositories.
    // It sends nothing anywhere and is left out of release builds with the rest
    // of this branch.
    demoBookingWorldProvider.overrideWith((ref) {
      final world = DemoBookingWorld(
        clock: ref.watch(clockProvider),
        data: prototypeDemoData(),
      );
      // The simulated registrations and bookings belong to one student. When
      // another account signs in (or out) they start over, so one account's
      // simulated records are never shown to the next one on the same phone.
      ref.listen<String?>(accountScopeProvider, (previous, next) {
        if (previous == next) return;
        world.reset();
        ref.read(dataRevisionProvider.notifier).changed();
      });
      return world;
    }),
    registrationRepositoryProvider.overrideWith(
      (ref) => DemoRegistrationRepository(ref.watch(demoBookingWorldProvider)),
    ),
    bookingRepositoryProvider.overrideWith(
      (ref) => DemoBookingRepository(ref.watch(demoBookingWorldProvider)),
    ),
    scheduleRepositoryProvider.overrideWith(
      (ref) => DemoScheduleRepository(ref.watch(demoBookingWorldProvider)),
    ),
    // Prototype: the group names, the in-app notification feed and the
    // simulated center-staff console, over the same world.
    groupDirectoryRepositoryProvider.overrideWith(
      (ref) =>
          DemoGroupDirectoryRepository(ref.watch(demoBookingWorldProvider)),
    ),
    notificationsRepositoryProvider.overrideWith(
      (ref) => DemoNotificationsRepository(ref.watch(demoBookingWorldProvider)),
    ),
    staffRepositoryProvider.overrideWith(
      (ref) => DemoStaffRepository(ref.watch(demoBookingWorldProvider)),
    ),
    booksRepositoryProvider.overrideWithValue(const DemoBooksRepository()),
  ];
}

/// Catches errors from the framework and from asynchronous code.
///
/// Errors are printed in debug and profile builds. Crash reporting is added in
/// Phase 11 (pre-release testing); it plugs in here.
void _installErrorHandlers() {
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    _reportError(details.exception, details.stack);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    _reportError(error, stack);
    return true;
  };
}

void _reportError(Object error, StackTrace? stack) {
  debugPrint('Unhandled error: $error');
  if (stack != null) {
    debugPrintStack(stackTrace: stack);
  }
}
