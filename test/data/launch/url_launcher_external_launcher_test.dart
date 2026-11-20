import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/launch/url_launcher_external_launcher.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

// The real launcher's links and failure handling, with a recording function in
// place of the plugin: nothing here opens a dialer, WhatsApp or a browser. The
// numbers are fictional and live only in these tests.

const _number = '+12025550100';

class _Recorder {
  final List<(Uri, LaunchMode)> launches = [];
  bool handled = true;

  /// Called on every launch; set it to throw to simulate a platform error.
  void Function()? onLaunch;

  Future<bool> call(Uri url, {required LaunchMode mode}) async {
    launches.add((url, mode));
    onLaunch?.call();
    return handled;
  }
}

UrlLauncherExternalLauncher _launcher(_Recorder recorder) =>
    UrlLauncherExternalLauncher(launch: recorder.call);

void main() {
  group('Call', () {
    test(
      'opens the dialer with a tel: link and never places the call',
      () async {
        final recorder = _Recorder();
        final result = await _launcher(recorder).dial(_number);
        expect(result, isA<Ok<void>>());
        expect(recorder.launches, hasLength(1));
        final (url, mode) = recorder.launches.single;
        expect(url.toString(), 'tel:+12025550100');
        expect(url.scheme, 'tel');
        expect(mode, LaunchMode.externalApplication);
      },
    );

    test('a number is only ever one link: nothing else is added', () async {
      final recorder = _Recorder();
      await _launcher(recorder).dial(_number);
      final url = recorder.launches.single.$1;
      expect(url.hasQuery, isFalse);
      expect(url.hasFragment, isFalse);
      expect(url.host, isEmpty);
    });
  });

  group('WhatsApp', () {
    test('opens a chat with the number and **no message**', () async {
      final recorder = _Recorder();
      final result = await _launcher(recorder).openWhatsApp(_number);
      expect(result, isA<Ok<void>>());
      final (url, _) = recorder.launches.single;
      expect(url.toString(), 'https://wa.me/12025550100');
      expect(
        url.hasQuery,
        isFalse,
        reason: 'no ?text= means no prefilled text',
      );
      expect(url.queryParameters, isEmpty);
      expect(url.hasFragment, isFalse);
      expect(url.toString(), isNot(contains('text')));
    });

    test(
      'uses the non-browser application mode: no web page fallback',
      () async {
        final recorder = _Recorder();
        await _launcher(recorder).openWhatsApp(_number);
        expect(
          recorder.launches.single.$2,
          LaunchMode.externalNonBrowserApplication,
        );
      },
    );
  });

  group('Directions', () {
    const address = '12 Example St, Exampleville';

    test('asks for directions to the address with the documented maps link, '
        'not a place search', () async {
      final recorder = _Recorder();
      final result = await _launcher(recorder).openDirections(address);
      expect(result, isA<Ok<void>>());
      final (url, mode) = recorder.launches.single;
      expect(url.scheme, 'https');
      expect(url.host, 'www.google.com');
      expect(url.path, '/maps/dir/');
      expect(url.queryParameters, {
        'api': '1',
        'destination': address,
        'dir_action': 'navigate',
      });
      expect(url.hasFragment, isFalse);
      // A search link would be /maps/search/ or use query=; this is a route.
      expect(url.toString(), isNot(contains('/search')));
      expect(url.queryParameters.containsKey('query'), isFalse);
      expect(mode, LaunchMode.externalApplication);
    });

    test('the address is handed over exactly as recorded and cannot add '
        'parameters', () async {
      for (final tricky in [
        'A&B Street',
        '1 Main St&dir_action=other&destination=elsewhere',
        'Road #5',
        'Km 3, a=b?c',
        '50% Street',
        'شارع النيل، شبرا',
      ]) {
        final recorder = _Recorder();
        await _launcher(recorder).openDirections(tricky);
        final url = recorder.launches.single.$1;
        expect(url.queryParameters['destination'], tricky, reason: tricky);
        expect(url.queryParameters.keys.toSet(), {
          'api',
          'destination',
          'dir_action',
        }, reason: tricky);
        expect(url.hasFragment, isFalse, reason: tricky);
      }
    });

    test('the longest allowed address is handed over', () async {
      final recorder = _Recorder();
      final result = await _launcher(
        recorder,
      ).openDirections('a' * maxDestinationLength);
      expect(result, isA<Ok<void>>());
      expect(recorder.launches, hasLength(1));
    });

    group('an unusable destination is never turned into a link', () {
      final invalid = <String, String>{
        'empty': '',
        'spaces only': '   ',
        'a line break': '12 Example St\nPlease also open this',
        'a tab': '12\tExample St',
        'NUL': '12 Example\u0000St',
        'a delete character': '12 Example\u007fSt',
        'too long': 'a' * (maxDestinationLength + 1),
      };
      for (final entry in invalid.entries) {
        test(entry.key, () async {
          final recorder = _Recorder();
          expect(
            await _launcher(recorder).openDirections(entry.value),
            isA<Err<void>>(),
          );
          expect(recorder.launches, isEmpty);
        });
      }
    });

    test('no application can handle it (false) is a failure', () async {
      final recorder = _Recorder()..handled = false;
      expect(
        await _launcher(recorder).openDirections(address),
        isA<Err<void>>(),
      );
    });

    for (final thrower in <String, void Function()>{
      'PlatformException': () =>
          throw PlatformException(code: 'x', message: address),
      'ArgumentError': () => throw ArgumentError('bad $address'),
      'StateError': () => throw StateError('boom $address'),
    }.entries) {
      test('a thrown ${thrower.key} is a failure that does not carry the '
          'address', () async {
        final recorder = _Recorder()..onLaunch = thrower.value;
        final result = await _launcher(recorder).openDirections(address);
        expect(result, isA<Err<void>>());
        expect(result.toString(), isNot(contains('Exampleville')));
      });
    }
  });

  group('failures', () {
    for (final entry in {
      'Call': (UrlLauncherExternalLauncher l) => l.dial(_number),
      'WhatsApp': (UrlLauncherExternalLauncher l) => l.openWhatsApp(_number),
    }.entries) {
      test('${entry.key}: no application can handle it (false)', () async {
        final recorder = _Recorder()..handled = false;
        final result = await entry.value(_launcher(recorder));
        expect(result, isA<Err<void>>());
        expect(recorder.launches, hasLength(1));
      });

      for (final thrower in <String, void Function()>{
        'PlatformException': () => throw PlatformException(
          code: 'ACTIVITY_NOT_FOUND',
          message: _number,
        ),
        'ArgumentError': () => throw ArgumentError('bad $_number'),
        'StateError': () => throw StateError('boom $_number'),
        'UnsupportedError': () => throw UnsupportedError('nope'),
      }.entries) {
        test('${entry.key}: a thrown ${thrower.key} is a failure', () async {
          final recorder = _Recorder()..onLaunch = thrower.value;
          final result = await entry.value(_launcher(recorder));
          expect(result, isA<Err<void>>());
        });
      }

      test('${entry.key}: a failure never carries the number', () async {
        final recorder = _Recorder()
          ..onLaunch = () =>
              throw PlatformException(code: 'x', message: _number);
        final result = await entry.value(_launcher(recorder));
        expect(result.toString(), isNot(contains('202555')));
        final unhandled = _Recorder()..handled = false;
        expect(
          (await entry.value(_launcher(unhandled))).toString(),
          isNot(contains('202555')),
        );
      });
    }
  });

  group('invalid numbers are never turned into a link', () {
    const invalid = <String>[
      '',
      '12025550100',
      '+0123456789',
      '+1202555',
      '+12025550100123456',
      '+1 202 555 0100',
      '+1202555010a',
      '++12025550100',
      '+12025550100;rm',
      '+12025550100?text=hello',
      '+12025550100#x',
      'tel:+12025550100',
      ' +12025550100',
      '+12025550100\n',
    ];
    for (final value in invalid) {
      test('"${value.replaceAll('\n', r'\n')}" is refused by both', () async {
        final recorder = _Recorder();
        final launcher = _launcher(recorder);
        expect(await launcher.dial(value), isA<Err<void>>());
        expect(await launcher.openWhatsApp(value), isA<Err<void>>());
        expect(recorder.launches, isEmpty);
      });
    }
  });

  test(
    'the app never asks "can this be launched?" (canLaunchUrl is unused)',
    () {
      final offenders = <String>[];
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is File && entity.path.endsWith('.dart')) {
          // Comments may explain why it is not used; code may not call it.
          final code = entity
              .readAsLinesSync()
              .where((line) => !line.trimLeft().startsWith('//'))
              .join(' ');
          if (code.contains('canLaunchUrl')) offenders.add(entity.path);
        }
      }
      expect(offenders, isEmpty);
    },
  );
}
