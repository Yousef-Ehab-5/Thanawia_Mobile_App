import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/design_system/tokens/app_typography.dart';
import 'package:thanawia_brand/thanawia_brand.dart';

void main() {
  // Brand Identity V1.0: the only size / line height pairs of the manual.
  const steps = {
    (32, 40),
    (24, 32),
    (18, 26),
    (16, 24),
    (14, 20),
    (13, 18),
    (12, 16),
  };

  // (size, line height, weight) per role.
  final scale = <String, (TextStyle, int, int, FontWeight)>{
    'hero': (AppTypography.hero, 32, 40, FontWeight.w600),
    'display': (AppTypography.display, 24, 32, FontWeight.w600),
    'brand': (AppTypography.brand, 18, 26, FontWeight.w600),
    'titleLarge': (AppTypography.titleLarge, 18, 26, FontWeight.w600),
    'titleMedium': (AppTypography.titleMedium, 16, 24, FontWeight.w600),
    'bodyLarge': (AppTypography.bodyLarge, 16, 24, FontWeight.w400),
    'bodyMedium': (AppTypography.bodyMedium, 14, 20, FontWeight.w400),
    'labelLarge': (AppTypography.labelLarge, 16, 24, FontWeight.w500),
    'labelMedium': (AppTypography.labelMedium, 14, 20, FontWeight.w500),
    'label': (AppTypography.label, 13, 18, FontWeight.w500),
    'caption': (AppTypography.caption, 12, 16, FontWeight.w400),
    'button': (AppTypography.button, 16, 24, FontWeight.w600),
    'price': (AppTypography.price, 16, 24, FontWeight.w600),
    'priceLarge': (AppTypography.priceLarge, 18, 26, FontWeight.w600),
  };

  for (final entry in scale.entries) {
    test('${entry.key} is a step of the brand type scale', () {
      final (style, size, lineHeight, weight) = entry.value;
      expect(style.fontFamily, ThanawiaFonts.latin);
      expect(style.fontFamilyFallback, [ThanawiaFonts.arabic]);
      expect(style.fontSize, size);
      expect(style.fontSize! * style.height!, closeTo(lineHeight, 0.001));
      expect(style.fontWeight, weight);
      expect(style.letterSpacing, 0);
      expect(steps, contains((size, lineHeight)));
    });
  }
}
