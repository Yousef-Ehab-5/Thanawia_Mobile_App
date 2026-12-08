import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/routing/app_router.dart';
import 'package:thanawia/routing/route_not_found_page.dart';

import '../helpers/app_fonts.dart';
import '../helpers/app_harness.dart';
import '../helpers/screen_size.dart';

// Policy tests for the test-only launcher harness (tool/launcher_harness,
// addendum §7.1, A-8). They fail the build if production code could reach the
// harness, if the harness could place a call or send a message, or if it grew
// beyond what it is allowed to touch.

const _harness = 'tool/launcher_harness/main.dart';
const _marker = 'THANAWIA_LAUNCHER_HARNESS_MARKER_7f3c91';

List<File> _dartFiles(String directory) => [
  for (final entity in Directory(directory).listSync(recursive: true))
    if (entity is File && entity.path.endsWith('.dart')) entity,
];

String _code(File file) => file
    .readAsLinesSync()
    .where((line) => !line.trimLeft().startsWith('//'))
    .join(' ');

Iterable<String> _directives(File file) => file
    .readAsLinesSync()
    .map((line) => line.trim())
    .where(
      (line) =>
          line.startsWith('import ') ||
          line.startsWith('export ') ||
          line.startsWith('part '),
    );

void main() {
  setUpAll(loadBrandFonts);

  group('production code cannot reach the harness', () {
    test('nothing under lib/ imports, exports or parts anything in tool/', () {
      final offenders = <String>[];
      for (final file in _dartFiles('lib')) {
        for (final directive in _directives(file)) {
          if (directive.contains('tool/') ||
              directive.contains('launcher_harness')) {
            offenders.add('${file.path}: $directive');
          }
        }
      }
      expect(offenders, isEmpty);
    });

    test('the harness marker string is nowhere under lib/', () {
      final offenders = [
        for (final file in _dartFiles('lib'))
          if (file.readAsStringSync().contains(_marker)) file.path,
      ];
      expect(offenders, isEmpty);
    });

    test('the app entrypoint and composition root do not mention it', () {
      for (final path in [
        'lib/main.dart',
        'lib/bootstrap.dart',
        'lib/app.dart',
      ]) {
        final text = File(path).readAsStringSync();
        expect(text, isNot(contains('harness')), reason: path);
        expect(text, isNot(contains('tool/')), reason: path);
      }
    });

    test('pubspec.yaml lists nothing from tool/ as an asset', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, isNot(contains('tool/')));
      expect(pubspec, isNot(contains('launcher_harness')));
    });

    testWidgets('no route of the app leads to it', (tester) async {
      setPhoneScreen(tester, widthDp: 393, heightDp: 800);
      final container = await startThanawia(tester);
      final router = container.read(appRouterProvider);
      for (final path in [
        '/launcher_harness',
        '/launcher-harness',
        '/harness',
        '/tool/launcher_harness',
      ]) {
        router.go(path);
        await tester.pumpAndSettle();
        expect(find.byType(RouteNotFoundPage), findsOneWidget, reason: path);
        expect(find.textContaining('harness'), findsNothing, reason: path);
      }
    });
  });

  group('the harness itself stays inside its limits', () {
    final file = File(_harness);

    test('it exists and carries the marker (so the release check has a '
        'control)', () {
      expect(file.existsSync(), isTrue);
      expect(file.readAsStringSync(), contains(_marker));
    });

    test('it imports only Flutter, the result type and the launcher', () {
      expect(_directives(file).toList(), [
        "import 'package:flutter/material.dart';",
        "import 'package:thanawia/core/result.dart';",
        "import 'package:thanawia/data/launch/external_launcher.dart';",
        "import 'package:thanawia/data/launch/url_launcher_external_launcher.dart';",
      ]);
    });

    test('no demo data, repository, listing or contact channel is touched', () {
      final code = _code(file);
      for (final forbidden in [
        'demo',
        'Demo',
        'isDemo',
        'Repository',
        'Listing',
        'ContactChannel',
        'Teacher',
        'Branch',
        'Provider',
        'ProviderScope',
      ]) {
        expect(code, isNot(contains(forbidden)), reason: forbidden);
      }
    });

    test('it goes through the real ExternalLauncher, never the plugin', () {
      final code = _code(file);
      expect(code, isNot(contains('url_launcher.dart')));
      expect(code, isNot(contains('launchUrl')));
      expect(code, isNot(contains('canLaunchUrl')));
    });

    test('it cannot send or call: no message text, SMS or call permission '
        'wording', () {
      final code = _code(file);
      for (final forbidden in [
        'text=',
        'sms',
        'SMS',
        'CALL_PHONE',
        'SEND_SMS',
        'tel:',
        'mailto:',
        'Intent',
      ]) {
        expect(code, isNot(contains(forbidden)), reason: forbidden);
      }
    });

    test('the only address in it is the made-up one', () {
      final text = file.readAsStringSync();
      expect(text, contains("'1 Example Street, Exampleville'"));
      expect(RegExp(r"harnessAddress = '").allMatches(text), hasLength(1));
    });

    test('the only phone number in it is the fictional reserved one', () {
      final numbers = RegExp(
        r'\+\d{8,15}',
      ).allMatches(file.readAsStringSync()).map((m) => m.group(0)).toSet();
      expect(numbers, {'+12025550100'});
    });
  });

  group('the app asks the platform for no calling or messaging power', () {
    test('no Android manifest requests a call or SMS permission', () {
      final manifests = [
        for (final entity in Directory('android').listSync(recursive: true))
          if (entity is File &&
              entity.path.endsWith('AndroidManifest.xml') &&
              !entity.path.contains('build'))
            entity,
      ];
      expect(manifests, isNotEmpty);
      for (final manifest in manifests) {
        final text = manifest.readAsStringSync();
        for (final permission in [
          'CALL_PHONE',
          'CALL_PRIVILEGED',
          'SEND_SMS',
          'READ_PHONE_STATE',
          'READ_CONTACTS',
        ]) {
          expect(text, isNot(contains(permission)), reason: manifest.path);
        }
      }
    });

    test('no package-visibility or scheme entries exist for canLaunchUrl', () {
      final manifest = File(
        'android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();
      // No package-visibility entries for schemes (`<queries>` is for outbound
      // canLaunchUrl checks, which the app never makes).
      final queries = RegExp(
        r'<queries>.*?</queries>',
        dotAll: true,
      ).allMatches(manifest).map((m) => m.group(0)!).join();
      expect(queries, isNot(contains('android:scheme')));
      // The only scheme in the manifest is the app's own, inbound sign-in link
      // (an intent filter, not a visibility entry): thanawia://auth-callback.
      final schemes = RegExp(
        r'android:scheme="([^"]+)"',
      ).allMatches(manifest).map((m) => m.group(1)).toList();
      expect(schemes, ['thanawia']);
      final plist = File('ios/Runner/Info.plist').readAsStringSync();
      expect(plist, isNot(contains('LSApplicationQueriesSchemes')));
    });
  });
}
