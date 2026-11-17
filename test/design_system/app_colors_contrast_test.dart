import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/design_system/tokens/app_colors.dart';

/// WCAG 2.1 contrast ratio between two opaque colors.
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  // Design system §1.3: text pairs that are used must reach 4.5:1 (normal text).
  final usedPairs = <String, (Color, Color)>{
    'navy on surface': (AppColors.navy, AppColors.surface),
    'navy on neutral': (AppColors.navy, AppColors.neutral),
    'navy on primarySoft': (AppColors.navy, AppColors.primarySoft),
    'textSecondary on surface': (AppColors.textSecondary, AppColors.surface),
    'textSecondary on neutral': (AppColors.textSecondary, AppColors.neutral),
    'primary on surface': (AppColors.primary, AppColors.surface),
    'primary on neutral': (AppColors.primary, AppColors.neutral),
    'primary on primarySoft': (AppColors.primary, AppColors.primarySoft),
    'surface on primary': (AppColors.surface, AppColors.primary),
    'surface on primaryPressed': (AppColors.surface, AppColors.primaryPressed),
    'error on surface': (AppColors.error, AppColors.surface),
    'success on surface': (AppColors.success, AppColors.surface),
    'warning on surface': (AppColors.warning, AppColors.surface),
    'surface on navy (snackbar)': (AppColors.surface, AppColors.navy),
    'primaryOnDark on navy (snackbar action)': (
      AppColors.primaryOnDark,
      AppColors.navy,
    ),
  };

  for (final entry in usedPairs.entries) {
    test('${entry.key} reaches 4.5:1', () {
      final (fg, bg) = entry.value;
      expect(contrast(fg, bg), greaterThanOrEqualTo(4.5));
    });
  }

  // Pairs the design system forbids for text (§1.3). This test documents why.
  test('forbidden text pairs stay below 4.5:1', () {
    expect(
      contrast(AppColors.textSecondary, AppColors.primarySoft),
      lessThan(4.5),
    );
    expect(contrast(AppColors.error, AppColors.errorSoft), lessThan(4.5));
  });
}
