import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Phase B isolation rules (ADR-001 amendment A1.3, plan §10, CLAUDE.md rules 2
// and 10), enforced by reading the source:
//
// - the demo registration, booking and Schedule simulation imports no network,
//   backend, launcher, storage or notification code, so it cannot send anything,
//   collect money or notify anyone;
// - the domain models, rules and repository interfaces are pure (no Flutter
//   widgets, no I/O);
// - nothing outside the demo folder, the composition root and tests can reach the
//   demo world, and the composition root only wires it in the demo branch that
//   release builds leave out;
// - nothing in lib/ offers payments, favorites or a bookmark.

List<File> _dartFiles(String folder) => Directory(folder)
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .toList();

String _read(File f) => f.readAsStringSync();

List<String> _imports(String source) => [
  for (final m in RegExp(
    r'''^(?:import|export|part)\s+['"]([^'"]+)['"]''',
    multiLine: true,
  ).allMatches(source))
    m.group(1)!,
];

/// Code that can reach the outside world or the user's device.
const _outside = [
  'dart:io',
  'dart:html',
  'dart:ffi',
  'dart:isolate',
  'package:http',
  'package:dio',
  'package:supabase',
  'package:firebase',
  'package:flutter_local_notifications',
  'package:url_launcher',
  'package:shared_preferences',
  'package:path_provider',
  'package:thanawia/data/launch/',
];

bool _isOutside(String import) => _outside.any(import.startsWith);

void main() {
  final demoBooking = [
    File('lib/data/demo/demo_booking_world.dart'),
    File('lib/data/demo/demo_booking_repositories.dart'),
    File('lib/data/demo/demo_booking_providers.dart'),
  ];

  group('the demo simulation can send nothing', () {
    for (final file in demoBooking) {
      test(
        '${file.path} imports no network, backend, storage or notification code',
        () {
          for (final import in _imports(_read(file))) {
            expect(
              _isOutside(import),
              isFalse,
              reason: '${file.path} imports $import',
            );
          }
        },
      );
    }

    test('it never reads the real time or a random source', () {
      for (final file in demoBooking) {
        final source = _read(file);
        expect(source.contains('DateTime.now('), isFalse, reason: file.path);
        expect(source.contains('Random('), isFalse, reason: file.path);
      }
    });

    test('it has no payment concept and no "paid" wording', () {
      for (final file in demoBooking) {
        // Code only: the header comments explain what the simulation never does.
        final source = _read(file)
            .split(RegExp(r'\r?\n'))
            .where((line) => !line.trimLeft().startsWith('//'))
            .join(' ')
            .toLowerCase();
        for (final word in [
          'payment',
          'checkout',
          'card number',
          'stripe',
          'paymob',
        ]) {
          expect(source.contains(word), isFalse, reason: '${file.path}: $word');
        }
      }
    });

    test('it calls the demo guard, so release builds refuse it', () {
      expect(_read(demoBooking.first), contains('ensureDemoDataAllowed'));
    });
  });

  group('the domain is pure', () {
    final pure = [
      ..._dartFiles(
        'lib/data/booking',
      ).where((f) => !f.path.endsWith('_repository.dart')),
      ..._dartFiles(
        'lib/data/registration',
      ).where((f) => !f.path.endsWith('_repository.dart')),
      File('lib/data/models/booking.dart'),
      File('lib/data/models/registration.dart'),
    ];

    test('models and rules import no Flutter, Riverpod or I/O', () {
      expect(pure, isNotEmpty);
      for (final file in pure) {
        for (final import in _imports(_read(file))) {
          expect(
            import.startsWith('package:flutter') ||
                import.startsWith('package:flutter_riverpod') ||
                _isOutside(import),
            isFalse,
            reason: '${file.path} imports $import',
          );
        }
      }
    });

    test('rules and models do not read the clock; the caller passes it', () {
      for (final file in pure) {
        expect(
          _read(file).contains('DateTime.now('),
          isFalse,
          reason: file.path,
        );
      }
    });

    test('repository interfaces import only Riverpod, core and data', () {
      final interfaces = [
        File('lib/data/registration/registration_repository.dart'),
        File('lib/data/booking/booking_repository.dart'),
        File('lib/data/booking/schedule_repository.dart'),
      ];
      for (final file in interfaces) {
        for (final import in _imports(_read(file))) {
          final allowed =
              import == 'package:flutter_riverpod/flutter_riverpod.dart' ||
              import.startsWith('package:thanawia/core/') ||
              import.startsWith('package:thanawia/data/');
          expect(allowed, isTrue, reason: '${file.path} imports $import');
          expect(
            _isOutside(import),
            isFalse,
            reason: '${file.path} imports $import',
          );
        }
      }
    });
  });

  group('the demo world is reachable only where demo builds are', () {
    test('nothing outside lib/data/demo and bootstrap.dart uses it', () {
      final holders = {'lib/data/demo/', 'lib/bootstrap.dart'};
      for (final file in _dartFiles('lib')) {
        final path = file.path.replaceAll(r'\', '/');
        if (holders.any(path.startsWith)) continue;
        final source = _read(file);
        expect(source.contains('DemoBookingWorld'), isFalse, reason: path);
        expect(
          source.contains('demoBookingWorldProvider'),
          isFalse,
          reason: path,
        );
      }
    });

    test(
      'the composition root wires the demo world only after the release guard',
      () {
        final source = _read(File('lib/bootstrap.dart'));
        final guard = source.indexOf('throw StateError');
        expect(guard, isNonNegative);
        for (final name in [
          'DemoBookingWorld(',
          'demoBookingWorldProvider.overrideWith',
        ]) {
          final at = source.indexOf(name);
          expect(at, isNonNegative, reason: name);
          expect(
            at,
            greaterThan(guard),
            reason: '$name must come after the release guard',
          );
          expect(
            source.indexOf(name, at + 1),
            -1,
            reason: '$name appears once',
          );
        }
      },
    );
  });

  group('removed from the product', () {
    test(
      'no Saved screen, favorites repository or bookmark control is added',
      () {
        for (final file
            in _dartFiles('lib/data/registration') +
                _dartFiles('lib/data/booking')) {
          final source = _read(file).toLowerCase();
          expect(source.contains('favorite'), isFalse, reason: file.path);
          expect(source.contains('bookmark'), isFalse, reason: file.path);
        }
      },
    );
  });
}
