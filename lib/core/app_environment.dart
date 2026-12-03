/// Which Supabase project an app build is allowed to talk to, decided from the
/// build's own configuration before anything connects (Phase 8). Pure Dart:
/// every rule is a function of its inputs, so it is unit tested without a
/// device, and all four applications (student app and the three dashboards)
/// apply the same rules.
///
/// The two environments never share a project, credentials, accounts, signing
/// keys or storage. A build says which one it is with
/// `--dart-define=APP_ENV=development|production`; **a release build without
/// it refuses to start** (nothing silently becomes "development"), and a
/// production build refuses to start unless it names its own project
/// (`SUPABASE_PROJECT_REF`), that project is not a known development project,
/// and no development-only switch is set.
enum AppEnvironment { development, production }

/// What an application shows from the backend (decided by `CATALOG_MODE`).
///
/// * [real]: **the real catalog.** Fictional records (the demo fixtures that
///   stay in the development database for tests) are hidden everywhere: the
///   requests carry the header `x-thanawia-catalog: real`, the database leaves
///   fictional rows out (migration 38), and there is no simulation, no demo
///   bookings, no fictional study books. A backend that cannot be reached
///   gives an error or offline state, never demo content. This is what a
///   production build always uses, and what the owner uses while entering real
///   data on the development project ("real-catalog refinement"): it is **not**
///   a production release (the environment stays `development`).
/// * [fixtures]: the isolated testing configuration. Fictional fixtures are
///   shown, labelled "Demo", and the in-memory demo world is allowed when no
///   backend is configured. Never in a production or release build.
enum CatalogMode { real, fixtures }

/// The Supabase project references of the development project(s). A
/// production build can never point at one of these, and a development build
/// can only point at one of these (or at a local test API): so neither
/// environment can reach the other by a mistake in a configuration file.
const Set<String> developmentProjectRefs = {'aqrbdpgqtdbzohkoyzbb'};

/// Whether the prototype-only screens and strings (the fictional study books,
/// the simulated center-staff console, the demo account captions) are compiled
/// into this build at all. False in every release build, so the Dart compiler
/// removes them from the shipped program: they cannot be switched on by a
/// setting, only by building a debug or profile app. Widget tests run as
/// debug builds, so the runtime providers still decide there.
const bool prototypeFeaturesCompiledIn = !bool.fromEnvironment(
  'dart.vm.product',
);

/// What a build was given at compile time.
final class BuildConfiguration {
  const BuildConfiguration({
    required this.appEnv,
    required this.supabaseUrl,
    required this.publishableKey,
    required this.expectedProjectRef,
    required this.isReleaseBuild,
    this.catalogSource = 'auto',
    this.bookingSource = '',
    this.catalogRestUrl = '',
    this.devRestToken = '',
    this.devSignedInDemo = false,
    this.turnstileSiteKey = '',
    this.catalogMode = '',
  });

  /// `development`, `production` or empty (not given).
  final String appEnv;
  final String supabaseUrl;
  final String publishableKey;

  /// The project reference this build must be talking to (the part of the URL
  /// before `.supabase.co`). Required for production.
  final String expectedProjectRef;
  final bool isReleaseBuild;

  // Development-only switches. A production build must not carry any of them.
  final String catalogSource;
  final String bookingSource;
  final String catalogRestUrl;
  final String devRestToken;
  final bool devSignedInDemo;
  final String turnstileSiteKey;

  /// `real`, `fixtures` or empty (real when a backend is configured; the
  /// fictional fixtures must always be asked for explicitly).
  final String catalogMode;
}

/// The result of [verifyBuildConfiguration].
sealed class EnvironmentVerdict {
  const EnvironmentVerdict();
}

/// The build may start in [environment]. [useDemoFallback] is true only for a
/// non-release development build that asked for [CatalogMode.fixtures] and has
/// no Supabase configuration (the in-memory demo world for design work).
final class EnvironmentAccepted extends EnvironmentVerdict {
  const EnvironmentAccepted(
    this.environment, {
    this.useDemoFallback = false,
    this.catalogMode = CatalogMode.real,
  });

  final AppEnvironment environment;
  final bool useDemoFallback;
  final CatalogMode catalogMode;
}

/// The build must not start; [problems] say why, in words for the person who
/// built it (never shown to students as a raw list: see EnvironmentErrorApp).
final class EnvironmentRefused extends EnvironmentVerdict {
  const EnvironmentRefused(this.problems);

  final List<String> problems;
}

/// The project reference named by [url] (`https://<ref>.supabase.co`), or
/// `null` when the URL is not a hosted Supabase project address.
String? projectRefOf(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.scheme != 'https') return null;
  final host = uri.host;
  const suffix = '.supabase.co';
  if (!host.endsWith(suffix)) return null;
  final ref = host.substring(0, host.length - suffix.length);
  return ref.isEmpty || ref.contains('.') ? null : ref;
}

bool _isLocal(String url) {
  final uri = Uri.tryParse(url);
  return uri != null &&
      (uri.host == 'localhost' ||
          uri.host == '127.0.0.1' ||
          uri.host == '10.0.2.2');
}

/// Decides whether a build may start. See the library comment for the rules.
EnvironmentVerdict verifyBuildConfiguration(BuildConfiguration c) {
  final problems = <String>[];
  final env = switch (c.appEnv) {
    'production' => AppEnvironment.production,
    'development' => AppEnvironment.development,
    _ => null,
  };

  if (c.appEnv.isNotEmpty && env == null) {
    problems.add(
      'APP_ENV is "${c.appEnv}"; it must be "development" or "production".',
    );
  }
  if (c.catalogMode.isNotEmpty &&
      c.catalogMode != 'real' &&
      c.catalogMode != 'fixtures') {
    problems.add(
      'CATALOG_MODE is "${c.catalogMode}"; it must be "real" or "fixtures".',
    );
  }
  if (env == null && c.isReleaseBuild) {
    problems.add(
      'A release build must say which environment it is for: build it with '
      '--dart-define=APP_ENV=production (or development). It will not guess.',
    );
  }
  if (problems.isNotEmpty) return EnvironmentRefused(problems);

  final environment = env ?? AppEnvironment.development;
  // Project references are lower-case in every Supabase address.
  final expected = c.expectedProjectRef.trim().toLowerCase();
  final ref = projectRefOf(c.supabaseUrl);
  final hasBackend = c.supabaseUrl.isNotEmpty && c.publishableKey.isNotEmpty;

  if (environment == AppEnvironment.production) {
    if (!c.isReleaseBuild) {
      problems.add(
        'A production configuration only runs in a release build (debug '
        'builds are for development).',
      );
    }
    if (!hasBackend) {
      problems.add(
        'SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY are required. A production '
        'build never falls back to demo data or an in-memory backend.',
      );
    }
    if (expected.isEmpty) {
      problems.add(
        'SUPABASE_PROJECT_REF is required: the production project the build '
        'is meant for, so a wrong configuration file is caught.',
      );
    }
    if (hasBackend && ref == null) {
      problems.add('SUPABASE_URL is not a hosted Supabase project address.');
    }
    if (ref != null && developmentProjectRefs.contains(ref)) {
      problems.add(
        'SUPABASE_URL is a DEVELOPMENT project. A production build can never '
        'connect to it.',
      );
    }
    if (ref != null && expected.isNotEmpty && ref != expected) {
      problems.add(
        'SUPABASE_URL (project "$ref") is not the project this build expects '
        '("$expected").',
      );
    }
    if (expected.isNotEmpty && developmentProjectRefs.contains(expected)) {
      problems.add(
        'SUPABASE_PROJECT_REF names a development project; production needs '
        'its own.',
      );
    }
    void forbid(bool set, String name) {
      if (set) {
        problems.add(
          '$name is a development-only switch and must not be set in a '
          'production build.',
        );
      }
    }

    forbid(c.catalogMode == 'fixtures', 'CATALOG_MODE=fixtures');
    forbid(c.catalogSource == 'demo', 'CATALOG_SOURCE=demo');
    forbid(c.bookingSource == 'demo', 'BOOKING_SOURCE=demo');
    forbid(c.catalogRestUrl.isNotEmpty, 'CATALOG_REST_URL');
    forbid(c.devRestToken.isNotEmpty, 'DEV_REST_TOKEN');
    forbid(c.devSignedInDemo, 'DEV_SIGNED_IN_DEMO');
    return problems.isEmpty
        ? const EnvironmentAccepted(AppEnvironment.production)
        : EnvironmentRefused(problems);
  }

  // Development.
  if (expected.isNotEmpty && ref != null && ref != expected) {
    problems.add(
      'SUPABASE_URL (project "$ref") is not the project this build expects '
      '("$expected").',
    );
  }
  if (hasBackend && ref != null && !developmentProjectRefs.contains(ref)) {
    problems.add(
      'A development build can only connect to a known development project; '
      '"$ref" is not one. (A production project is reached only by a '
      'production build.)',
    );
  }
  if (hasBackend && ref == null && !_isLocal(c.supabaseUrl)) {
    problems.add(
      'SUPABASE_URL is neither a hosted Supabase project nor a local address.',
    );
  }
  if (c.isReleaseBuild && !hasBackend) {
    problems.add(
      'A release build needs SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY; '
      'release builds never use demo data.',
    );
  }
  final fixtures = c.catalogMode == 'fixtures';
  if (!hasBackend && !fixtures && !c.isReleaseBuild) {
    problems.add(
      'No backend is configured. Run with --dart-define-from-file='
      'env/development.json (the real-catalog configuration), or with '
      '--dart-define=CATALOG_MODE=fixtures for the isolated fictional-data '
      'configuration. The app never falls back to demo data by itself.',
    );
  }
  if (fixtures && c.isReleaseBuild) {
    problems.add('CATALOG_MODE=fixtures is not allowed in release builds.');
  }
  if (!fixtures &&
      (c.catalogSource == 'demo' ||
          c.bookingSource == 'demo' ||
          c.devSignedInDemo)) {
    problems.add(
      'CATALOG_SOURCE=demo, BOOKING_SOURCE=demo and DEV_SIGNED_IN_DEMO show '
      'fictional data, so they need CATALOG_MODE=fixtures.',
    );
  }
  if (c.isReleaseBuild &&
      (c.catalogSource == 'demo' ||
          c.bookingSource == 'demo' ||
          c.devSignedInDemo ||
          c.catalogRestUrl.isNotEmpty ||
          c.devRestToken.isNotEmpty)) {
    problems.add(
      'Development-only switches are not allowed in release builds.',
    );
  }
  if (problems.isNotEmpty) return EnvironmentRefused(problems);
  return EnvironmentAccepted(
    AppEnvironment.development,
    useDemoFallback: !hasBackend && fixtures,
    catalogMode: fixtures ? CatalogMode.fixtures : CatalogMode.real,
  );
}

/// The configuration this build was compiled with. Constants only: nothing
/// here can change at run time, and a production build's values are decided
/// by the file it is built with (`--dart-define-from-file=env/production.json`).
abstract final class BuildEnvironment {
  static const BuildConfiguration configuration = BuildConfiguration(
    appEnv: String.fromEnvironment('APP_ENV'),
    supabaseUrl: String.fromEnvironment('SUPABASE_URL'),
    publishableKey: String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
    expectedProjectRef: String.fromEnvironment('SUPABASE_PROJECT_REF'),
    isReleaseBuild: bool.fromEnvironment('dart.vm.product'),
    catalogSource: String.fromEnvironment(
      'CATALOG_SOURCE',
      defaultValue: 'auto',
    ),
    bookingSource: String.fromEnvironment('BOOKING_SOURCE'),
    catalogRestUrl: String.fromEnvironment('CATALOG_REST_URL'),
    devRestToken: String.fromEnvironment('DEV_REST_TOKEN'),
    devSignedInDemo: bool.fromEnvironment('DEV_SIGNED_IN_DEMO'),
    turnstileSiteKey: String.fromEnvironment('TURNSTILE_SITE_KEY'),
    catalogMode: String.fromEnvironment('CATALOG_MODE'),
  );

  /// True in a production build. A compile-time constant, so a production
  /// build leaves out the switches that create fictional records. (The database
  /// refuses them as well, migration 36: this only keeps the screens honest.)
  static const bool isProduction =
      String.fromEnvironment('APP_ENV') == 'production';

  /// Whether the tools that create or filter fictional records are offered: only
  /// in the isolated fixtures configuration (`CATALOG_MODE=fixtures`), never in
  /// the real catalog or a production build. A compile-time constant.
  static const bool fictionalToolsAvailable =
      String.fromEnvironment('CATALOG_MODE') == 'fixtures' &&
      String.fromEnvironment('APP_ENV') != 'production';

  /// The header that puts every request of a dashboard in real-catalog mode
  /// (fictional records hidden by the database, migration 38). Empty in the
  /// fixtures configuration.
  static Map<String, String> get catalogHeaders =>
      const String.fromEnvironment('CATALOG_MODE') == 'fixtures'
      ? const <String, String>{}
      : const {'x-thanawia-catalog': 'real'};

  /// Whether this build may start, decided once from [configuration].
  static EnvironmentVerdict get verdict =>
      verifyBuildConfiguration(configuration);
}
