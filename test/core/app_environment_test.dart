import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/app_environment.dart';

const _devUrl = 'https://aqrbdpgqtdbzohkoyzbb.supabase.co';
const _prodUrl = 'https://prodprojectref000000.supabase.co';
const _key = 'sb_publishable_example';

BuildConfiguration _config({
  String appEnv = '',
  String url = '',
  String key = '',
  String ref = '',
  bool release = false,
  String catalogSource = 'auto',
  String bookingSource = '',
  String catalogRestUrl = '',
  String devRestToken = '',
  bool devSignedInDemo = false,
}) => BuildConfiguration(
  appEnv: appEnv,
  supabaseUrl: url,
  publishableKey: key,
  expectedProjectRef: ref,
  isReleaseBuild: release,
  catalogSource: catalogSource,
  bookingSource: bookingSource,
  catalogRestUrl: catalogRestUrl,
  devRestToken: devRestToken,
  devSignedInDemo: devSignedInDemo,
);

List<String> _problems(BuildConfiguration c) {
  final v = verifyBuildConfiguration(c);
  expect(v, isA<EnvironmentRefused>());
  return (v as EnvironmentRefused).problems;
}

void main() {
  group('projectRefOf', () {
    test('reads the reference of a hosted project', () {
      expect(projectRefOf(_devUrl), 'aqrbdpgqtdbzohkoyzbb');
    });

    test('is null for other addresses', () {
      expect(projectRefOf('http://abc.supabase.co'), isNull);
      expect(projectRefOf('https://example.com'), isNull);
      expect(projectRefOf('https://a.b.supabase.co'), isNull);
      expect(projectRefOf(''), isNull);
    });
  });

  group('development', () {
    test('a debug build with no backend uses the demo fallback', () {
      final v = verifyBuildConfiguration(_config());
      expect(v, isA<EnvironmentAccepted>());
      final accepted = v as EnvironmentAccepted;
      expect(accepted.environment, AppEnvironment.development);
      expect(accepted.useDemoFallback, isTrue);
    });

    test('a debug build on the development project is accepted', () {
      final v = verifyBuildConfiguration(
        _config(appEnv: 'development', url: _devUrl, key: _key),
      );
      expect(v, isA<EnvironmentAccepted>());
      expect((v as EnvironmentAccepted).useDemoFallback, isFalse);
    });

    test('a local test API is accepted', () {
      final v = verifyBuildConfiguration(
        _config(url: 'http://10.0.2.2:54321', key: _key),
      );
      expect(v, isA<EnvironmentAccepted>());
    });

    test('a development build never reaches a non-development project', () {
      final p = _problems(
        _config(appEnv: 'development', url: _prodUrl, key: _key),
      );
      expect(p.join(), contains('known development project'));
    });

    test('a development build refuses an unknown address', () {
      expect(
        _problems(_config(url: 'https://example.com', key: _key)),
        isNotEmpty,
      );
    });

    test('a reference that does not match the URL is refused', () {
      expect(
        _problems(_config(url: _devUrl, key: _key, ref: 'other')),
        isNotEmpty,
      );
    });

    test('an unknown APP_ENV is refused', () {
      expect(_problems(_config(appEnv: 'staging')).join(), contains('APP_ENV'));
    });
  });

  group('release builds', () {
    test('without APP_ENV they refuse to start', () {
      final p = _problems(_config(release: true, url: _devUrl, key: _key));
      expect(p.join(), contains('APP_ENV'));
    });

    test(
      'a development release build needs a backend and no demo switches',
      () {
        expect(
          _problems(_config(appEnv: 'development', release: true)),
          isNotEmpty,
        );
        expect(
          _problems(
            _config(
              appEnv: 'development',
              release: true,
              url: _devUrl,
              key: _key,
              bookingSource: 'demo',
            ),
          ),
          isNotEmpty,
        );
      },
    );
  });

  group('production', () {
    BuildConfiguration good({
      String url = _prodUrl,
      String ref = 'prodprojectref000000',
      bool release = true,
      String catalogSource = 'auto',
      String bookingSource = '',
      String catalogRestUrl = '',
      String devRestToken = '',
      bool devSignedInDemo = false,
      String key = _key,
    }) => _config(
      appEnv: 'production',
      url: url,
      key: key,
      ref: ref,
      release: release,
      catalogSource: catalogSource,
      bookingSource: bookingSource,
      catalogRestUrl: catalogRestUrl,
      devRestToken: devRestToken,
      devSignedInDemo: devSignedInDemo,
    );

    test('a complete production release build is accepted', () {
      final v = verifyBuildConfiguration(good());
      expect(v, isA<EnvironmentAccepted>());
      final accepted = v as EnvironmentAccepted;
      expect(accepted.environment, AppEnvironment.production);
      expect(accepted.useDemoFallback, isFalse);
    });

    test('server booking is allowed', () {
      expect(
        verifyBuildConfiguration(good(bookingSource: 'server')),
        isA<EnvironmentAccepted>(),
      );
    });

    test('the development project is refused, even when named as expected', () {
      final p = _problems(good(url: _devUrl, ref: 'aqrbdpgqtdbzohkoyzbb'));
      expect(p.join(), contains('DEVELOPMENT project'));
    });

    test('a missing project reference is refused', () {
      expect(_problems(good(ref: '')).join(), contains('SUPABASE_PROJECT_REF'));
    });

    test('a URL that differs from the expected project is refused', () {
      expect(
        _problems(good(ref: 'someotherproject')).join(),
        contains('expects'),
      );
    });

    test('a missing backend is refused: never a demo fallback', () {
      expect(_problems(good(url: '', key: '')).join(), contains('demo'));
    });

    test('a non-release production build is refused', () {
      expect(_problems(good(release: false)).join(), contains('release build'));
    });

    test('every development-only switch is refused', () {
      for (final c in [
        good(catalogSource: 'demo'),
        good(bookingSource: 'demo'),
        good(catalogRestUrl: 'http://localhost:3000'),
        good(devRestToken: 'token'),
        good(devSignedInDemo: true),
      ]) {
        expect(
          _problems(c).join(),
          contains('development-only switch'),
          reason: 'switch must be refused',
        );
      }
    });
  });
}
