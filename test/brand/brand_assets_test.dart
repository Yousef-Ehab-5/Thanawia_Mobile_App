import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia_brand/thanawia_brand.dart';

/// Brand Identity V1.0: the shipped files are the manual's, untouched, and the
/// old book mark does not come back.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final manual = File(
    'app_identity/Thanawia brand identity.html',
  ).readAsStringSync();
  final line = manual.split('\n').firstWhere((l) => l.contains('const A='));
  final from = line.indexOf('{', line.indexOf('const A='));
  final assets =
      jsonDecode(line.substring(from, _closingBrace(line, from) + 1))
          as Map<String, dynamic>;
  final record =
      jsonDecode(File('brand/manifest.json').readAsStringSync())
          as Map<String, dynamic>;
  final files = (record['files'] as Map<String, dynamic>)
      .cast<String, String>();

  test('every SVG is the manual\'s source, byte for byte', () {
    var checked = 0;
    for (final MapEntry(:key, :value) in assets.entries) {
      final path = key.startsWith('assets/brand/svg/')
          ? 'packages/thanawia_brand/assets/svg/'
                '${key.substring('assets/brand/svg/'.length)}'
          : 'brand/svg/${key.replaceFirst('assets/brand/', '')}';
      expect(File(path).readAsStringSync(), value, reason: path);
      checked++;
    }
    expect(checked, 44);
  });

  test('every generated file matches the manifest', () {
    expect(files.length, greaterThan(150));
    for (final MapEntry(:key, :value) in files.entries) {
      expect(
        sha256.convert(File(key).readAsBytesSync()).toString(),
        value,
        reason: '$key was edited by hand; run the brand generator',
      );
    }
  });

  test('the logo files load from the bundle', () async {
    for (final layout in ThanawiaLogoLayout.values) {
      for (final language in ThanawiaLogoLanguage.values) {
        for (final tone in ThanawiaLogoTone.values) {
          final logo = ThanawiaLogo(
            width: 200,
            layout: layout,
            language: language,
          );
          final key = 'packages/thanawia_brand/${logo.assetFor(tone)}';
          final svg = await rootBundle.loadString(key);
          final box = RegExp(
            'viewBox="([^"]+)"',
          ).firstMatch(svg)!.group(1)!.split(' ').map(double.parse).toList();
          expect(
            logo.aspectRatio,
            closeTo(box[2] / box[3], 0.001),
            reason: key,
          );
        }
      }
    }
  });

  test('tiny symbols use the small-size drawing', () {
    expect(
      const ThanawiaLogo.symbol(width: 24).assetFor(ThanawiaLogoTone.light),
      contains('symbol_small_light'),
    );
    expect(
      const ThanawiaLogo.symbol(width: 32).assetFor(ThanawiaLogoTone.dark),
      contains('thanawia_symbol_dark'),
    );
  });

  testWidgets('the logo is named, and never mirrored right to left', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Center(child: ThanawiaLogo.symbol(width: 40)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Thanawia'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ThanawiaLogo),
        matching: find.byType(Transform),
      ),
      findsNothing,
    );
    handle.dispose();
  });

  test('a smaller logo than the manual allows is refused', () {
    expect(ThanawiaLogoLayout.horizontal.minWidth, 96);
    expect(ThanawiaLogoLayout.vertical.minWidth, 64);
    expect(ThanawiaLogoLayout.wordmark.minWidth, 72);
    expect(ThanawiaLogoLayout.symbol.minWidth, 16);
  });

  test('the old book mark and Inter do not come back', () {
    // Book icons that remain are content icons (a subject, study books), never
    // the brand.
    const brandFiles = [
      'lib/features/home/presentation/home_screen.dart',
      'lib/features/auth/presentation/sign_in_screen.dart',
      'packages/thanawia_dashboard_kit/lib/brand_mark.dart',
      'packages/thanawia_dashboard_kit/lib/sign_in_screen.dart',
      'apps/center_dashboard/lib/features/shell/dashboard_shell.dart',
      'apps/teacher_dashboard/lib/features/shell/teacher_shell.dart',
      'apps/admin_dashboard/lib/features/shell/admin_shell.dart',
    ];
    for (final path in brandFiles) {
      expect(
        File(path).readAsStringSync(),
        isNot(contains('menu_book')),
        reason: path,
      );
    }
    final sources = [
      for (final root in ['lib', 'packages', 'apps'])
        for (final f in Directory(root).listSync(recursive: true))
          if (f is File &&
              (f.path.endsWith('.dart') || f.path.endsWith('pubspec.yaml')) &&
              !f.path.contains('build') &&
              !f.path.contains('.dart_tool'))
            f,
    ];
    expect(sources.length, greaterThan(200));
    final old = RegExp(
      r"'Inter'|fonts/inter|0xFF2563EB|0xFF142B4A",
      caseSensitive: false,
    );
    for (final f in sources) {
      expect(old.hasMatch(f.readAsStringSync()), isFalse, reason: f.path);
    }
  });

  test('web shells carry the brand favicon, title and colors', () {
    for (final (app, role) in [
      ('admin', 'Admin'),
      ('center', 'Center'),
      ('teacher', 'Teacher'),
    ]) {
      final web = 'apps/${app}_dashboard/web';
      final index = File('$web/index.html').readAsStringSync();
      expect(index, contains('<title>$role Dashboard · Thanawia</title>'));
      expect(index, contains('favicon.svg'));
      final manifest =
          jsonDecode(File('$web/manifest.json').readAsStringSync())
              as Map<String, dynamic>;
      expect(manifest['theme_color'], '#0C1B44');
      expect(manifest['background_color'], '#0C1B44');
      expect(
        File('$web/favicon.svg').readAsStringSync(),
        assets['web/favicon.svg'],
      );
    }
  });
}

/// The index of the brace closing the one at [open], skipping strings.
int _closingBrace(String text, int open) {
  var depth = 0;
  var inString = false;
  for (var i = open; i < text.length; i++) {
    final c = text[i];
    if (inString) {
      if (c == r'\') {
        i++;
      } else if (c == '"') {
        inString = false;
      }
    } else if (c == '"') {
      inString = true;
    } else if (c == '{') {
      depth++;
    } else if (c == '}' && --depth == 0) {
      return i;
    }
  }
  throw StateError('unbalanced');
}
