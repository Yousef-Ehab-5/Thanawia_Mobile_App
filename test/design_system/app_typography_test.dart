import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/design_system/tokens/app_typography.dart';

void main() {
  // Design system §2: (size, line height, weight, letter spacing).
  final scale = <String, (TextStyle, double, double, FontWeight, double)>{
    'display': (AppTypography.display, 28, 36, FontWeight.w800, -0.4),
    'brand': (AppTypography.brand, 22, 28, FontWeight.w800, -0.3),
    'titleLarge': (AppTypography.titleLarge, 20, 28, FontWeight.w700, -0.2),
    'titleMedium': (AppTypography.titleMedium, 18, 24, FontWeight.w700, -0.1),
    'bodyLarge': (AppTypography.bodyLarge, 16, 24, FontWeight.w400, 0),
    'bodyMedium': (AppTypography.bodyMedium, 14, 20, FontWeight.w400, 0),
    'labelLarge': (AppTypography.labelLarge, 16, 24, FontWeight.w600, 0),
    'labelMedium': (AppTypography.labelMedium, 14, 20, FontWeight.w600, 0),
    'caption': (AppTypography.caption, 12, 16, FontWeight.w500, 0.1),
    'button': (AppTypography.button, 18, 24, FontWeight.w700, 0),
    'price': (AppTypography.price, 16, 24, FontWeight.w700, 0),
    'priceLarge': (AppTypography.priceLarge, 18, 24, FontWeight.w700, 0),
  };

  for (final entry in scale.entries) {
    test('${entry.key} matches the approved type scale', () {
      final (style, size, lineHeight, weight, spacing) = entry.value;
      expect(style.fontFamily, 'Inter');
      expect(style.fontSize, size);
      expect(style.fontSize! * style.height!, closeTo(lineHeight, 0.001));
      expect(style.fontWeight, weight);
      expect(style.letterSpacing, spacing);
      // Line heights sit on a 4-dp baseline.
      expect(lineHeight % 4, 0);
    });
  }
}
