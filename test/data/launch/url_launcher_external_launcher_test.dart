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
