import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import 'package:thanawia/app.dart';
import 'package:thanawia/design_system/fonts/inter_font_license.dart';

/// Composition root (ADR-001): the one place where the app is assembled.
///
/// Order matters:
/// 1. Bind Flutter, so plugins and assets are available.
/// 2. Install error handlers before anything else can fail.
/// 3. Register bundled licenses.
/// 4. Run the app inside the root [ProviderScope].
///
/// Infrastructure (clock, data-source choice, and later the Supabase client) is
/// created here and injected by overriding placeholder providers in [overrides].
/// Phase 3 adds the first of these with the demo repositories (Step 6).
Future<void> bootstrap({List<Override> overrides = const <Override>[]}) async {
  WidgetsFlutterBinding.ensureInitialized();
  _installErrorHandlers();
  registerInterFontLicense();

  runApp(ProviderScope(overrides: overrides, child: const ThanawiaApp()));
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
