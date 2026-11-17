import 'package:flutter/material.dart';

import 'package:thanawia/design_system/tokens/app_colors.dart';
import 'package:thanawia/design_system/tokens/app_typography.dart';

/// The full design-system type scale (§2), with default colors applied.
///
/// Material's [TextTheme] has no slots for `brand`, `caption`, `button`, `price` and
/// `priceLarge`, so all twelve styles live here. Read with `context.appText`.
@immutable
final class AppTextStyles extends ThemeExtension<AppTextStyles> {
  const AppTextStyles({
    required this.display,
    required this.brand,
    required this.titleLarge,
    required this.titleMedium,
    required this.bodyLarge,
    required this.bodyMedium,
    required this.labelLarge,
    required this.labelMedium,
    required this.caption,
    required this.button,
    required this.price,
    required this.priceLarge,
  });

  /// Navy text everywhere, except prices in `primary`.
  static final AppTextStyles light = AppTextStyles(
    display: AppTypography.display.copyWith(color: AppColors.navy),
    brand: AppTypography.brand.copyWith(color: AppColors.navy),
    titleLarge: AppTypography.titleLarge.copyWith(color: AppColors.navy),
    titleMedium: AppTypography.titleMedium.copyWith(color: AppColors.navy),
    bodyLarge: AppTypography.bodyLarge.copyWith(color: AppColors.navy),
    bodyMedium: AppTypography.bodyMedium.copyWith(color: AppColors.navy),
    labelLarge: AppTypography.labelLarge.copyWith(color: AppColors.navy),
    labelMedium: AppTypography.labelMedium.copyWith(color: AppColors.navy),
    caption: AppTypography.caption.copyWith(color: AppColors.textSecondary),
    button: AppTypography.button,
    price: AppTypography.price.copyWith(color: AppColors.primary),
    priceLarge: AppTypography.priceLarge.copyWith(color: AppColors.primary),
  );

  final TextStyle display;
  final TextStyle brand;
  final TextStyle titleLarge;
  final TextStyle titleMedium;
  final TextStyle bodyLarge;
  final TextStyle bodyMedium;
  final TextStyle labelLarge;
  final TextStyle labelMedium;
  final TextStyle caption;

  /// Button labels take their color from the button, so this style has none.
  final TextStyle button;
  final TextStyle price;
  final TextStyle priceLarge;

  @override
  AppTextStyles copyWith({
    TextStyle? display,
    TextStyle? brand,
    TextStyle? titleLarge,
    TextStyle? titleMedium,
    TextStyle? bodyLarge,
    TextStyle? bodyMedium,
    TextStyle? labelLarge,
    TextStyle? labelMedium,
    TextStyle? caption,
    TextStyle? button,
    TextStyle? price,
    TextStyle? priceLarge,
  }) {
    return AppTextStyles(
      display: display ?? this.display,
      brand: brand ?? this.brand,
      titleLarge: titleLarge ?? this.titleLarge,
      titleMedium: titleMedium ?? this.titleMedium,
      bodyLarge: bodyLarge ?? this.bodyLarge,
      bodyMedium: bodyMedium ?? this.bodyMedium,
      labelLarge: labelLarge ?? this.labelLarge,
      labelMedium: labelMedium ?? this.labelMedium,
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
      display: mix(display, other.display),
      brand: mix(brand, other.brand),
      titleLarge: mix(titleLarge, other.titleLarge),
      titleMedium: mix(titleMedium, other.titleMedium),
      bodyLarge: mix(bodyLarge, other.bodyLarge),
      bodyMedium: mix(bodyMedium, other.bodyMedium),
      labelLarge: mix(labelLarge, other.labelLarge),
      labelMedium: mix(labelMedium, other.labelMedium),
      caption: mix(caption, other.caption),
      button: mix(button, other.button),
      price: mix(price, other.price),
      priceLarge: mix(priceLarge, other.priceLarge),
    );
  }
}
