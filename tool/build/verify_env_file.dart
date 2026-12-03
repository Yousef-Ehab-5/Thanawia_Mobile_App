// Checks a build configuration file with the SAME rules the apps apply when
// they start (lib/core/app_environment.dart), before a build is made:
//
//   dart run tool/build/verify_env_file.dart env/production.json
//   dart run tool/build/verify_env_file.dart env/development.json --debug-build
//
// A file for a release build is checked as a release build (the default). It
// prints every problem and exits with 1 when the configuration would be
// refused at start-up. It reads the file only: it connects to nothing and
// never prints a key.

import 'dart:convert';
import 'dart:io';

// The rules file is pure Dart; a relative import lets `dart run` use it without
// resolving the Flutter package.
// ignore: avoid_relative_lib_imports
import '../../lib/core/app_environment.dart';

void main(List<String> args) {
  final paths = args.where((a) => !a.startsWith('--')).toList();
  if (paths.length != 1) {
    stderr.writeln(
      'usage: dart run tool/build/verify_env_file.dart <file.json> [--debug-build]',
    );
    exit(64);
  }
  final file = File(paths.single);
  if (!file.existsSync()) {
    stderr.writeln('${paths.single} does not exist.');
    exit(1);
  }
  final Object? decoded;
  try {
    decoded = jsonDecode(file.readAsStringSync());
  } on FormatException catch (e) {
    stderr.writeln('${paths.single} is not valid JSON: ${e.message}');
    exit(1);
  }
  if (decoded is! Map<String, dynamic>) {
    stderr.writeln('${paths.single} must hold one JSON object.');
    exit(1);
  }
  final config = decoded;
  String text(String key) => (config[key] ?? '').toString();

  final verdict = verifyBuildConfiguration(
    BuildConfiguration(
      appEnv: text('APP_ENV'),
      supabaseUrl: text('SUPABASE_URL'),
      publishableKey: text('SUPABASE_PUBLISHABLE_KEY'),
      expectedProjectRef: text('SUPABASE_PROJECT_REF'),
      isReleaseBuild: !args.contains('--debug-build'),
      catalogSource: config.containsKey('CATALOG_SOURCE')
          ? text('CATALOG_SOURCE')
          : 'auto',
      bookingSource: text('BOOKING_SOURCE'),
      catalogRestUrl: text('CATALOG_REST_URL'),
      devRestToken: text('DEV_REST_TOKEN'),
      devSignedInDemo: text('DEV_SIGNED_IN_DEMO') == 'true',
      turnstileSiteKey: text('TURNSTILE_SITE_KEY'),
      catalogMode: text('CATALOG_MODE'),
    ),
  );
  switch (verdict) {
    case EnvironmentAccepted(:final environment):
      stdout.writeln(
        'OK: ${paths.single} is a valid ${environment.name} configuration.',
      );
    case EnvironmentRefused(:final problems):
      stderr.writeln('REFUSED: ${paths.single}');
      for (final p in problems) {
        stderr.writeln('  - $p');
      }
      exit(1);
  }
}
