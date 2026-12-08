import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show FlutterAuthClientOptions, PostgrestClient, Supabase;
import 'package:thanawia/app.dart';
import 'package:thanawia/core/app_environment.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/auth/auth_links.dart';
import 'package:thanawia/data/auth/auth_repository.dart';
import 'package:thanawia/data/auth/secure_auth_storage.dart';
import 'package:thanawia/data/auth/supabase_auth_repository.dart';
import 'package:thanawia/data/auth/supabase_config.dart';
import 'package:thanawia/data/booking/booking_repository.dart';
import 'package:thanawia/data/booking/class_access_repository.dart';
import 'package:thanawia/data/booking/group_directory_repository.dart';
import 'package:thanawia/data/booking/notifications_repository.dart';
import 'package:thanawia/data/booking/schedule_repository.dart';
import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/books/books_repository.dart';
import 'package:thanawia/data/catalog/area_cache.dart';
import 'package:thanawia/data/catalog/catalog_rows.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/catalog/study_reference.dart';
import 'package:thanawia/data/demo/demo_auth_repository.dart';
import 'package:thanawia/data/demo/demo_booking_providers.dart';
import 'package:thanawia/data/demo/demo_booking_repositories.dart';
import 'package:thanawia/data/demo/demo_booking_world.dart';
import 'package:thanawia/data/demo/demo_books_repository.dart';
import 'package:thanawia/data/demo/demo_listings_repository.dart';
import 'package:thanawia/data/demo/demo_staff_repositories.dart';
import 'package:thanawia/data/demo/demo_ticket_repository.dart';
import 'package:thanawia/data/demo/prototype_demo_data.dart';
import 'package:thanawia/data/history/lifecycle_history.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/launch/url_launcher_external_launcher.dart';
import 'package:thanawia/data/listings/class_booking_states.dart';
import 'package:thanawia/data/listings/listings_repository.dart';
import 'package:thanawia/data/listings/supabase_listings_repository.dart';
import 'package:thanawia/data/live/student_change_feed.dart';
import 'package:thanawia/data/models/account.dart';
import 'package:thanawia/data/models/area.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/profile/account_profile_repository.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/data/registration/registration_repository.dart';
import 'package:thanawia/data/supabase/supabase_booking_repositories.dart';
import 'package:thanawia/data/supabase/supabase_lifecycle_history.dart';
import 'package:thanawia/data/supabase/supabase_staff_repository.dart';
import 'package:thanawia/data/supabase/supabase_student_records.dart';
import 'package:thanawia/data/supabase/supabase_ticket_repository.dart';
import 'package:thanawia/data/ticket/ticket_repository.dart';
import 'package:thanawia/design_system/widgets/environment_error_app.dart';
import 'package:thanawia_brand/thanawia_brand.dart';

/// Composition root (ADR-001): the one place where the app is assembled.
///
/// Order matters:
/// 1. Bind Flutter, so plugins and assets are available.
/// 2. Install error handlers before anything else can fail.
/// 3. Register bundled licenses.
/// 4. Verify the build's environment (Phase 8): a release build must say
///    whether it is development or production, a production build must name
///    its own project and never carry a development switch. A build that
///    fails the check shows [EnvironmentErrorApp] and connects to nothing.
/// 5. Create infrastructure (clock, data source) and inject it by overriding
///    the placeholder providers.
/// 6. Run the app inside the root [ProviderScope].
///
/// **Release builds (development or production) use the real backend only.**
/// [kReleaseMode] is a compile-time constant, so every demo branch below is
/// removed from a release build, not merely switched off.
///
/// [overrides] are applied after the defaults (e.g. for manual testing).
Future<void> bootstrap({List<Override> overrides = const <Override>[]}) async {
  WidgetsFlutterBinding.ensureInitialized();
  _installErrorHandlers();
  registerThanawiaFontLicenses();

  final verdict = BuildEnvironment.verdict;
  if (verdict is EnvironmentRefused) {
    runApp(EnvironmentErrorApp(problems: verdict.problems));
    return;
  }

  // Accounts: the real backend when it is configured, in-memory accounts
  // otherwise. Created here, before the first screen, so a saved session is
  // restored and the app opens on the right screen.
  final mode = (verdict as EnvironmentAccepted).catalogMode;
  final auth = await _createAuthRepository(mode);

  // The areas and the education systems, grades and tracks are managed in the
  // database (Admin Dashboard), so with a backend the app reads them from it and
  // keeps the last copy on the device for the moments it is offline.
  final hasBackend =
      SupabaseConfig.isConfigured || SupabaseConfig.catalogRestUrl.isNotEmpty;
  final AreaCache areaCache = hasBackend
      ? PreferencesAreaCache(SharedPreferencesAsync())
      : const NoAreaCache();
  final List<Area> cachedAreas = await areaCache.load();
  final StudyReferenceCache referenceCache = hasBackend
      ? PreferencesStudyReferenceCache(SharedPreferencesAsync())
      : const NoStudyReferenceCache();
  final StudyReference? cachedReference = await referenceCache.load();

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
          (ref) => AccountProfileRepository(
            ref.watch(authRepositoryProvider),
            catalog: () => ref.read(studyCatalogProvider),
          ),
        ),
        catalogModeProvider.overrideWithValue(mode),
        dynamicAreasProvider.overrideWithValue(hasBackend),
        areaCacheProvider.overrideWithValue(areaCache),
        cachedAreasProvider.overrideWithValue(cachedAreas),
        if (hasBackend)
          studyReferenceRepositoryProvider.overrideWith(
            (ref) => _createStudyReferenceRepository(mode),
          ),
        studyReferenceCacheProvider.overrideWithValue(referenceCache),
        cachedStudyReferenceProvider.overrideWithValue(cachedReference),
        ..._dataSourceOverrides(mode),
        ...overrides,
      ],
      child: const ThanawiaApp(),
    ),
  );
}

/// The accounts repository: Supabase when `SUPABASE_URL` and
/// `SUPABASE_PUBLISHABLE_KEY` were given to the build, in-memory otherwise.
Future<AuthRepository> _createAuthRepository(CatalogMode mode) async {
  if (SupabaseConfig.isConfigured) {
    // The session and the PKCE verifiers live in the platform's secure store
    // (Android Keystore, iOS Keychain), never in plain shared preferences; only
    // our own redirect links are treated as sign-in links.
    const store = FlutterSecretStore();
    await Supabase.initialize(
      url: SupabaseConfig.url,
      publishableKey: SupabaseConfig.publishableKey,
      // Real-catalog mode asks the database to leave fictional records out of
      // everything this app reads (migration 38). The header can only hide.
      headers: _catalogHeaders(mode),
      authOptions: FlutterAuthClientOptions(
        localStorage: SecureSessionStorage(store),
        pkceAsyncStorage: const SecureCodeVerifierStorage(store),
        detectSessionInUriPredicate: isAuthCallbackUri,
      ),
    );
    // Older builds saved the session in a plain file: delete it (no migration).
    await removeLegacyPlainSession();
    final repository = SupabaseAuthRepository(
      Supabase.instance.client,
      profileStore: store,
    );
    await repository.restore();
    return repository;
  }
  if (kReleaseMode) {
    // Unreachable in practice (the environment check refuses a release build
    // without a backend); it also removes the demo accounts below from release
    // builds.
    throw StateError('A release build needs a Supabase configuration.');
  }
  debugPrint(
    'No Supabase configuration: accounts are in memory and are lost when the '
    'app closes. Run with --dart-define-from-file=env/supabase.json.',
  );
  // Development convenience (never in release builds, which refuse to start with
  // demo data): start the in-memory demo student already signed in, so the
  // catalog screens can be reached without filling in the sign-up form.
  if (const bool.fromEnvironment('DEV_SIGNED_IN_DEMO') && !kReleaseMode) {
    return DemoAuthRepository(
      clock: const SystemClock(),
      signedIn: StudentAccount(
        // The same id as the development student in the local test database
        // (supabase/local-postgres/dev_demo_journey.py), so the token, the
        // database row and this account are one person.
        id: devStudentId,
        email: 'demo.student@example.test',
        firstName: 'Mariam',
        secondName: 'Adel',
        lastName: 'Hassan',
        dateOfBirth: CalendarDate(2010, 5, 3),
        study: const StudentPreferences(
          areaId: shoubraArea,
          gradeId: secondary3,
          systemChoice: DecidedSystem(thanaweyaAmma),
          trackId: taScience,
        ),
      ),
    );
  }
  return DemoAuthRepository(clock: const SystemClock());
}

/// The fixed id of the development student (local test database only).
const String devStudentId = '00000000-0000-4000-8000-00000000d001';

/// The header that puts a request in real-catalog mode (see [CatalogMode]).
Map<String, String> _catalogHeaders(CatalogMode mode) => {
  if (mode == CatalogMode.real) 'x-thanawia-catalog': 'real',
};

/// The database REST client for the student's own records: the signed-in
/// Supabase session, or (development only) the local test API with the
/// development student's token. `null` when neither exists.
PostgrestClient? _studentRest(CatalogMode mode) {
  if (SupabaseConfig.catalogRestUrl.isNotEmpty && !kReleaseMode) {
    const token = SupabaseConfig.devRestToken;
    return PostgrestClient(
      SupabaseConfig.catalogRestUrl,
      headers: {
        if (token.isNotEmpty) 'Authorization': 'Bearer $token',
        ..._catalogHeaders(mode),
      },
    );
  }
  if (SupabaseConfig.isConfigured) return Supabase.instance.client.rest;
  return null;
}

/// Reads the education systems, grades and tracks from the same database as the
/// catalog. `null` for the fictional fixtures, which use the bundled lists.
StudyReferenceRepository? _createStudyReferenceRepository(CatalogMode mode) {
  if (kReleaseMode) {
    return SupabaseStudyReferenceRepository(Supabase.instance.client.rest);
  }
  if (mode == CatalogMode.fixtures && SupabaseConfig.catalogSource == 'demo') {
    return null;
  }
  if (SupabaseConfig.catalogRestUrl.isNotEmpty) {
    return SupabaseStudyReferenceRepository(
      PostgrestClient(
        SupabaseConfig.catalogRestUrl,
        headers: _catalogHeaders(mode),
      ),
    );
  }
  if (SupabaseConfig.isConfigured) {
    return SupabaseStudyReferenceRepository(Supabase.instance.client.rest);
  }
  return null;
}

/// The catalog repository: Supabase (or a development REST address) when
/// configured, the demo data otherwise. Which one is in use is printed once.
ListingsRepository _createListingsRepository(Clock clock, CatalogMode mode) {
  if (kReleaseMode) {
    // Release builds read the published catalog from the hosted project only.
    return SupabaseListingsRepository(
      source: SupabaseCatalogSource(Supabase.instance.client.rest),
      clock: clock,
      images: const CatalogImageUrls(SupabaseConfig.url),
    );
  }
  DemoListingsRepository demo() =>
      DemoListingsRepository(clock: clock, data: prototypeDemoData());
  // The fictional catalog only exists in the isolated fixtures configuration.
  if (mode == CatalogMode.fixtures && SupabaseConfig.catalogSource == 'demo') {
    debugPrint('Catalog: fictional demo data (CATALOG_SOURCE=demo).');
    return demo();
  }
  if (SupabaseConfig.catalogRestUrl.isNotEmpty) {
    debugPrint(
      'Catalog: database REST API at ${SupabaseConfig.catalogRestUrl}.',
    );
    return SupabaseListingsRepository(
      source: SupabaseCatalogSource(
        PostgrestClient(
          SupabaseConfig.catalogRestUrl,
          headers: _catalogHeaders(mode),
        ),
      ),
      clock: clock,
    );
  }
  if (SupabaseConfig.isConfigured) {
    debugPrint('Catalog: Supabase database.');
    return SupabaseListingsRepository(
      source: SupabaseCatalogSource(Supabase.instance.client.rest),
      clock: clock,
      images: const CatalogImageUrls(SupabaseConfig.url),
    );
  }
  if (mode != CatalogMode.fixtures) {
    // Unreachable: the environment check refuses a build with no backend unless
    // it asked for the fixtures configuration.
    throw StateError('The real catalog needs a backend.');
  }
  debugPrint('Catalog: fictional demo data (fixtures, no Supabase).');
  return demo();
}

/// Chooses the repositories. Screens never know which data source is used.
///
/// - **Debug and profile builds:** the fictional demo data (labelled "Demo")
///   unless a backend is configured.
/// - **Release builds** (development or production environment): the hosted
///   backend only (DS-9, PRD FR-13). No demo data, no simulation, no books,
///   no center-staff console. Because [kReleaseMode] is a compile-time
///   constant, the demo branch below is left out of release builds entirely.
List<Override> _dataSourceOverrides(CatalogMode mode) {
  // The real catalog (and every release build) uses the backend for everything:
  // no simulation, no fictional records, no fictional study books.
  if (kReleaseMode || mode == CatalogMode.real) return _backendOverrides(mode);
  return [
    // Teachers, centers and offerings: the real database when Supabase is
    // configured (published records only, enforced by row level security), the
    // fictional demo data otherwise or when CATALOG_SOURCE=demo.
    listingsRepositoryProvider.overrideWith(
      (ref) => _createListingsRepository(ref.watch(clockProvider), mode),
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
    ..._bookingOverrides(mode),
    if (prototypeFeaturesCompiledIn)
      booksRepositoryProvider.overrideWithValue(const DemoBooksRepository()),
  ];
}

/// The real-catalog and release data source: the backend for everything. The
/// study books (a fictional prototype with no backend table) are switched off.
List<Override> _backendOverrides(CatalogMode mode) {
  return [
    listingsRepositoryProvider.overrideWith(
      (ref) => _createListingsRepository(ref.watch(clockProvider), mode),
    ),
    booksEnabledProvider.overrideWithValue(false),
    // Whether each listed class takes bookings is the server's answer.
    classBookingStatesProvider.overrideWith((ref) {
      final rest = _studentRest(mode);
      return (teacherId) async {
        if (rest == null) return const {};
        try {
          return classBookingStatesFrom(
            await rest.rpc<Object?>(
              'class_booking_states',
              params: {'p_teacher_id': teacherId.value},
            ),
          );
        } on Object {
          // Not known (offline, or the database update is not applied).
          return const {};
        }
      };
    }),
    ..._bookingOverrides(mode),
  ];
}

/// Registration, booking, Schedule, notifications, group names and the
/// center console: the database functions with BOOKING_SOURCE=server (and a
/// database to reach), the labelled local simulation otherwise.
List<Override> _bookingOverrides(CatalogMode mode) {
  final serverBooking =
      kReleaseMode ||
      mode == CatalogMode.real ||
      SupabaseConfig.bookingSource == 'server';
  final rest = serverBooking ? _studentRest(mode) : null;
  if (rest == null) {
    if (kReleaseMode || mode == CatalogMode.real) {
      throw StateError('A real build needs a backend configuration.');
    }
    return [
      registrationRepositoryProvider.overrideWith(
        (ref) =>
            DemoRegistrationRepository(ref.watch(demoBookingWorldProvider)),
      ),
      bookingRepositoryProvider.overrideWith(
        (ref) => DemoBookingRepository(ref.watch(demoBookingWorldProvider)),
      ),
      scheduleRepositoryProvider.overrideWith(
        (ref) => DemoScheduleRepository(ref.watch(demoBookingWorldProvider)),
      ),
      ticketRepositoryProvider.overrideWith(
        (ref) => DemoTicketRepository(ref.watch(demoBookingWorldProvider)),
      ),
      // Prototype: the group names, the in-app notification feed and the
      // simulated center-staff console, over the same world.
      groupDirectoryRepositoryProvider.overrideWith(
        (ref) =>
            DemoGroupDirectoryRepository(ref.watch(demoBookingWorldProvider)),
      ),
      notificationsRepositoryProvider.overrideWith(
        (ref) =>
            DemoNotificationsRepository(ref.watch(demoBookingWorldProvider)),
      ),
      staffRepositoryProvider.overrideWith(
        (ref) => DemoStaffRepository(ref.watch(demoBookingWorldProvider)),
      ),
      // The simulation keeps no server history; the pages show none.
      lifecycleHistoryRepositoryProvider.overrideWithValue(
        const NoLifecycleHistoryRepository(),
      ),
    ];
  }
  debugPrint(
    'Registration and booking: database functions (BOOKING_SOURCE=server).',
  );
  StudentRecords records(Ref ref) => StudentRecords(
    rest: rest,
    clock: ref.watch(clockProvider),
    studentId: () => ref.read(authRepositoryProvider).current?.id,
  );
  return [
    bookingBackendProvider.overrideWithValue(BookingBackend.database),
    registrationRepositoryProvider.overrideWith(
      (ref) => SupabaseRegistrationRepository(
        records(ref),
        catalog: () => ref.read(studyCatalogProvider),
      ),
    ),
    bookingRepositoryProvider.overrideWith(
      (ref) => SupabaseBookingRepository(records(ref)),
    ),
    lifecycleHistoryRepositoryProvider.overrideWith(
      (ref) => SupabaseLifecycleHistoryRepository(records(ref)),
    ),
    // Live updates over Supabase Realtime (Phase 7D); not for the local
    // development REST API, which has no Realtime.
    if (SupabaseConfig.isConfigured && SupabaseConfig.catalogRestUrl.isEmpty)
      studentChangeFeedProvider.overrideWithValue(
        SupabaseStudentChangeFeed(Supabase.instance.client),
      ),
    scheduleRepositoryProvider.overrideWith(
      (ref) => SupabaseScheduleRepository(records(ref)),
    ),
    ticketRepositoryProvider.overrideWith(
      (ref) => SupabaseTicketRepository(records(ref)),
    ),
    classAccessProvider.overrideWith((ref) {
      final store = records(ref);
      return (bookingId) async {
        try {
          return ClassAccess.fromAnswer(
            await store.call('my_class_access', {
              'p_booking_id': bookingId.value,
            }),
          );
        } on Object {
          return null;
        }
      };
    }),
    groupDirectoryRepositoryProvider.overrideWith(
      (ref) => SupabaseGroupDirectoryRepository(rest),
    ),
    notificationsRepositoryProvider.overrideWith(
      (ref) => SupabaseNotificationsRepository(
        records(ref),
        ref.watch(groupDirectoryRepositoryProvider),
      ),
    ),
    staffRepositoryProvider.overrideWith(
      (ref) => SupabaseStaffRepository(
        rest: rest,
        clock: ref.watch(clockProvider),
        accountId: () => ref.read(authRepositoryProvider).current?.id,
        groups: ref.watch(groupDirectoryRepositoryProvider),
      ),
    ),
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
