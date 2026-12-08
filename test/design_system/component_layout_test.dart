import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_fonts.dart';
import 'component_gallery.dart';

// Every shared component at 320 / 360 / 393 dp × 100 / 130 / 200% text:
// no overflow or layout errors, ≥ 48-dp tap targets, labels on every tap
// target, and readable text contrast.

/// A tall screen at 1:1 pixel ratio, so the whole gallery is built at once.
void _setScreen(WidgetTester tester, double width, double scale) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 7000);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

void main() {
  setUpAll(loadBrandFonts);

  const widths = [320.0, 360.0, 393.0];
  const scales = [1.0, 1.3, 2.0];

  for (final width in widths) {
    for (final scale in scales) {
      final size = '${width.round()} dp, ${(scale * 100).round()}% text';

      testWidgets('all components lay out without overflow at $size', (
        tester,
      ) async {
        _setScreen(tester, width, scale);
        await tester.pumpWidget(componentGalleryApp());
        await tester.pump();
        expect(tester.takeException(), isNull);
        // The last component was built, so the whole gallery was checked.
        expect(find.text('Directions'), findsWidgets);
      });

      testWidgets('tap targets and labels meet the guidelines at $size', (
        tester,
      ) async {
        _setScreen(tester, width, scale);
        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(componentGalleryApp());
        await tester.pump();
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        semantics.dispose();
      });
    }
  }

  for (final width in widths) {
    testWidgets('text contrast meets WCAG AA at ${width.round()} dp', (
      tester,
    ) async {
      _setScreen(tester, width, 1);
      await tester.pumpWidget(componentGalleryApp(includeDisabled: false));
      await tester.pump();
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  }
}
