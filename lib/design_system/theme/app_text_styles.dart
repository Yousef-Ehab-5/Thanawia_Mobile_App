import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/app_theme_colors.dart';
import 'package:thanawia/design_system/tokens/app_typography.dart';

/// The design-system type scale, with the theme's colors applied.
///
/// Material's [TextTheme] has no slots for several of these, so all live here.
/// Read with `context.appText`.
@immutable
final class AppTextStyles extends ThemeExtension<AppTextStyles> {
  const AppTextStyles({
    required this.hero,
    required this.display,
    required this.brand,
    required this.titleLarge,
    required this.titleMedium,
    required this.bodyLarge,
    required this.bodyMedium,
    required this.labelLarge,
    required this.labelMedium,
    required this.label,
    required this.caption,
    required this.button,
    required this.price,
    required this.priceLarge,
  });

  /// Primary text color everywhere, secondary for captions, prices in the
  /// link color.
  factory AppTextStyles.of(AppThemeColors colors) {
    return AppTextStyles(
      hero: AppTypography.hero.copyWith(color: colors.textPrimary),
      display: AppTypography.display.copyWith(color: colors.textPrimary),
      brand: AppTypography.brand.copyWith(color: colors.textPrimary),
      titleLarge: AppTypography.titleLarge.copyWith(color: colors.textPrimary),
      titleMedium: AppTypography.titleMedium.copyWith(
        color: colors.textPrimary,
      ),
      bodyLarge: AppTypography.bodyLarge.copyWith(color: colors.textPrimary),
      bodyMedium: AppTypography.bodyMedium.copyWith(color: colors.textPrimary),
      labelLarge: AppTypography.labelLarge.copyWith(color: colors.textPrimary),
      labelMedium: AppTypography.labelMedium.copyWith(
        color: colors.textPrimary,
      ),
      label: AppTypography.label.copyWith(color: colors.textPrimary),
      caption: AppTypography.caption.copyWith(color: colors.textSecondary),
      button: AppTypography.button,
      price: AppTypography.price.copyWith(color: colors.link),
      priceLarge: AppTypography.priceLarge.copyWith(color: colors.link),
    );
  }

  static final AppTextStyles light = AppTextStyles.of(AppThemeColors.light);
  static final AppTextStyles dark = AppTextStyles.of(AppThemeColors.dark);

  final TextStyle hero;
  final TextStyle display;
  final TextStyle brand;
  final TextStyle titleLarge;
  final TextStyle titleMedium;
  final TextStyle bodyLarge;
  final TextStyle bodyMedium;
  final TextStyle labelLarge;
  final TextStyle labelMedium;
  final TextStyle label;
  final TextStyle caption;
  final TextStyle button;
  final TextStyle price;
  final TextStyle priceLarge;

  @override
  AppTextStyles copyWith({
    TextStyle? hero,
    TextStyle? display,
    TextStyle? brand,
    TextStyle? titleLarge,
    TextStyle? titleMedium,
    TextStyle? bodyLarge,
    TextStyle? bodyMedium,
    TextStyle? labelLarge,
    TextStyle? labelMedium,
    TextStyle? label,
    TextStyle? caption,
    TextStyle? button,
    TextStyle? price,
    TextStyle? priceLarge,
  }) {
    return AppTextStyles(
      hero: hero ?? this.hero,
      display: display ?? this.display,
      brand: brand ?? this.brand,
      titleLarge: titleLarge ?? this.titleLarge,
      titleMedium: titleMedium ?? this.titleMedium,
      bodyLarge: bodyLarge ?? this.bodyLarge,
      bodyMedium: bodyMedium ?? this.bodyMedium,
      labelLarge: labelLarge ?? this.labelLarge,
      labelMedium: labelMedium ?? this.labelMedium,
      label: label ?? this.label,
      caption: caption ?? this.caption,
      button: button ?? this.button,
      price: price ?? this.price,
      priceLarge: priceLarge ?? this.priceLarge,
    );
  }

  @override
  AppTextStyles lerp(ThemeExtension<AppTextStyles>? other, double t) {
    if (other is! AppTextStyles) {
      return this;
    }
    TextStyle mix(TextStyle a, TextStyle b) => TextStyle.lerp(a, b, t)!;
    return AppTextStyles(
      hero: mix(hero, other.hero),
      display: mix(display, other.display),
      brand: mix(brand, other.brand),
      titleLarge: mix(titleLarge, other.titleLarge),
      titleMedium: mix(titleMedium, other.titleMedium),
      bodyLarge: mix(bodyLarge, other.bodyLarge),
      bodyMedium: mix(bodyMedium, other.bodyMedium),
      labelLarge: mix(labelLarge, other.labelLarge),
      labelMedium: mix(labelMedium, other.labelMedium),
      label: mix(label, other.label),
      caption: mix(caption, other.caption),
      button: mix(button, other.button),
      price: mix(price, other.price),
      priceLarge: mix(priceLarge, other.priceLarge),
    );
  }
}
