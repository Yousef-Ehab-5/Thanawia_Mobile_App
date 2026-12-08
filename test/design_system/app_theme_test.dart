import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/design_system/theme/app_text_styles.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia/design_system/theme/app_theme_colors.dart';
import 'package:thanawia/design_system/tokens/app_colors.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';
import 'package:thanawia_brand/thanawia_brand.dart';

void main() {
  final theme = AppTheme.light();

  test('is a light Material 3 theme built on the approved palette', () {
    expect(theme.useMaterial3, isTrue);
    expect(theme.brightness, Brightness.light);
    expect(theme.colorScheme.primary, AppColors.primary);
    expect(theme.colorScheme.onSurface, AppColors.navy);
    expect(theme.colorScheme.error, AppColors.error);
    expect(theme.scaffoldBackgroundColor, AppColors.canvas);
  });

  test('exposes the design-system extensions', () {
    expect(theme.extension<AppThemeColors>(), isNotNull);
    expect(theme.extension<AppTextStyles>(), isNotNull);
    expect(
      theme.extension<AppThemeColors>()!.primarySoft,
      AppColors.primarySoft,
    );
  });

  test('text uses Lexend in Deep', () {
    expect(theme.textTheme.bodyLarge!.fontFamily, ThanawiaFonts.latin);
    expect(theme.textTheme.bodyLarge!.color, AppColors.navy);
    expect(theme.textTheme.titleLarge!.fontWeight, FontWeight.w600);
  });

  group('primary button (§7.1)', () {
    final style = theme.filledButtonTheme.style!;

    test('is at least 48 dp tall with a 12-dp radius', () {
      expect(style.minimumSize!.resolve({})!.height, 48);
      final shape = style.shape!.resolve({})! as RoundedRectangleBorder;
      expect(shape.borderRadius, AppRadii.mediumAll);
    });

    test('changes fill when pressed and when disabled', () {
      expect(style.backgroundColor!.resolve({}), AppColors.primary);
      expect(
        style.backgroundColor!.resolve({WidgetState.pressed}),
        AppColors.primaryPressed,
      );
      expect(
        style.backgroundColor!.resolve({WidgetState.disabled}),
        AppColors.disabledSurface,
      );
      expect(
        style.foregroundColor!.resolve({WidgetState.disabled}),
        AppColors.textDisabled,
      );
    });
  });

  test('outlined button has a 1.5-dp primary border', () {
    final side = theme.outlinedButtonTheme.style!.side!.resolve({})!;
    expect(side.color, AppColors.primary);
    expect(side.width, 1.5);
  });

  test('text fields use borderStrong, then 2-dp primary when focused', () {
    final input = theme.inputDecorationTheme;
    final enabled = input.enabledBorder! as OutlineInputBorder;
    final focused = input.focusedBorder! as OutlineInputBorder;
    final error = input.errorBorder! as OutlineInputBorder;
    expect(enabled.borderSide.color, AppColors.borderStrong);
    expect(enabled.borderSide.width, 1);
    expect(focused.borderSide.color, AppColors.primary);
    expect(focused.borderSide.width, 2);
    expect(error.borderSide.color, AppColors.error);
    expect(input.constraints!.minHeight, 48);
  });

  test('cards are flat with a 1-dp border (G0-7)', () {
    final card = theme.cardTheme;
    expect(card.elevation, 0);
    final shape = card.shape! as RoundedRectangleBorder;
    expect(shape.side.color, AppColors.border);
    expect(shape.borderRadius, AppRadii.mediumAll);
  });

  test('snackbar is navy with a light-blue action', () {
    expect(theme.snackBarTheme.backgroundColor, AppColors.navy);
    expect(theme.snackBarTheme.actionTextColor, AppColors.primaryOnDark);
  });
}
