import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import 'package:thanawia/app.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/data/booking/booking_repository.dart';
import 'package:thanawia/data/booking/schedule_repository.dart';
import 'package:thanawia/data/demo/demo_booking_providers.dart';
import 'package:thanawia/data/demo/demo_booking_repositories.dart';
import 'package:thanawia/data/demo/demo_booking_world.dart';
import 'package:thanawia/data/demo/demo_listings_repository.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/launch/url_launcher_external_launcher.dart';
import 'package:thanawia/data/listings/listings_repository.dart';
import 'package:thanawia/data/profile/device_profile_repository.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/data/profile/study_storage.dart';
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

  runApp(
    ProviderScope(
      overrides: [
        clockProvider.overrideWithValue(const SystemClock()),
        externalLauncherProvider.overrideWithValue(
          const UrlLauncherExternalLauncher(),
        ),
        // The student's own study details live on the device in every build:
        // they are not demo data.
        profileRepositoryProvider.overrideWith(
          (ref) =>
              DeviceProfileRepository(storage: SharedPreferencesStudyStorage()),
        ),
        ..._dataSourceOverrides(),
        ...overrides,
      ],
      child: const ThanawiaApp(),
    ),
  );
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
      (ref) => DemoListingsRepository(clock: ref.watch(clockProvider)),
    ),
    demoDataActiveProvider.overrideWithValue(true),
    // The labelled local simulation of registration, booking and Schedule
    // (plan section 10): one in-memory world behind the three Demo repositories.
    // It sends nothing anywhere and is left out of release builds with the rest
    // of this branch.
    demoBookingWorldProvider.overrideWith(
      (ref) => DemoBookingWorld(clock: ref.watch(clockProvider)),
    ),
    registrationRepositoryProvider.overrideWith(
      (ref) => DemoRegistrationRepository(ref.watch(demoBookingWorldProvider)),
    ),
    bookingRepositoryProvider.overrideWith(
      (ref) => DemoBookingRepository(ref.watch(demoBookingWorldProvider)),
    ),
    scheduleRepositoryProvider.overrideWith(
      (ref) => DemoScheduleRepository(ref.watch(demoBookingWorldProvider)),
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
