import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia/design_system/widgets/app_subject.dart';

import '../helpers/app_fonts.dart';
import '../helpers/screen_size.dart';

// Subject icons are chosen by the key stored with the subject, so a new subject
// in the data needs no change to a screen.

void main() {
  setUpAll(loadBrandFonts);

  group('AppSubjectGlyph.fromKey', () {
    test('every known key maps to its own glyph', () {
      expect(AppSubjectGlyph.fromKey('atom'), AppSubjectGlyph.physics);
      expect(AppSubjectGlyph.fromKey('flask'), AppSubjectGlyph.chemistry);
      expect(AppSubjectGlyph.fromKey('calculator'), AppSubjectGlyph.math);
      expect(AppSubjectGlyph.fromKey('book'), AppSubjectGlyph.english);
      expect(AppSubjectGlyph.fromKey('quill'), AppSubjectGlyph.arabic);
      expect(AppSubjectGlyph.fromKey('microscope'), AppSubjectGlyph.biology);
    });

    test('a missing or unknown key gives the neutral icon', () {
      expect(AppSubjectGlyph.fromKey(null), AppSubjectGlyph.other);
      expect(AppSubjectGlyph.fromKey(''), AppSubjectGlyph.other);
      expect(AppSubjectGlyph.fromKey('not-a-key'), AppSubjectGlyph.other);
    });

    test('keys are unique', () {
      final keys = [
        for (final g in AppSubjectGlyph.values)
          if (g.key != null) g.key,
      ];
      expect(keys.toSet(), hasLength(keys.length));
    });
  });

  group('AppSubjectTile', () {
    Widget tile(String label, AppSubjectGlyph glyph) => MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: Center(
          child: AppSubjectTile(glyph: glyph, label: label, onTap: () {}),
        ),
      ),
    );

    for (final (label, glyph, icon) in [
      ('Arabic', AppSubjectGlyph.arabic, Icons.history_edu_outlined),
      ('Biology', AppSubjectGlyph.biology, Icons.biotech_outlined),
    ]) {
      testWidgets('$label shows its icon above the label', (tester) async {
        setPhoneScreen(tester, widthDp: 393);
        await tester.pumpWidget(tile(label, glyph));
        expect(find.byIcon(icon), findsOneWidget);
        expect(
          tester.getRect(find.byIcon(icon)).bottom,
          lessThan(tester.getRect(find.text(label)).top),
        );
      });
    }

    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('"Chemistry" stays one word-whole line with 8 dp padding at '
          '${(scale * 100).round()}% text', (tester) async {
        setPhoneScreen(tester, widthDp: 320, textScale: scale);
        await tester.pumpWidget(tile('Chemistry', AppSubjectGlyph.chemistry));
        final label = tester.getSize(find.text('Chemistry'));
        final tileSize = tester.getSize(find.byType(AppSubjectTile));
        expect(label.width + 16, lessThanOrEqualTo(tileSize.width + 0.5));
        expect(tileSize.height, greaterThanOrEqualTo(48));
        expect(tester.takeException(), isNull);
      });
    }
  });
}
