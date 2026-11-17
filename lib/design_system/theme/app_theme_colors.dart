import 'package:flutter/material.dart';

import 'package:thanawia/design_system/tokens/app_colors.dart';

/// Design-system colors that have no slot in Material's [ColorScheme].
///
/// Read with `context.appColors` (see `theme_context.dart`).
@immutable
final class AppThemeColors extends ThemeExtension<AppThemeColors> {
  const AppThemeColors({
    required this.navy,
    required this.primarySoft,
    required this.primaryPressed,
    required this.neutral,
    required this.textSecondary,
    required this.border,
    required this.borderStrong,
    required this.surfaceMuted,
    required this.textDisabled,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.errorSoft,
    required this.primaryOnDark,
    required this.pressedOverlay,
  });

  /// The approved light palette.
  static const AppThemeColors light = AppThemeColors(
    navy: AppColors.navy,
    primarySoft: AppColors.primarySoft,
    primaryPressed: AppColors.primaryPressed,
    neutral: AppColors.neutral,
    textSecondary: AppColors.textSecondary,
    border: AppColors.border,
    borderStrong: AppColors.borderStrong,
    surfaceMuted: AppColors.surfaceMuted,
    textDisabled: AppColors.textDisabled,
    success: AppColors.success,
    successSoft: AppColors.successSoft,
    warning: AppColors.warning,
    warningSoft: AppColors.warningSoft,
    errorSoft: AppColors.errorSoft,
    primaryOnDark: AppColors.primaryOnDark,
    pressedOverlay: AppColors.pressedOverlay,
  );

  final Color navy;
  final Color primarySoft;
  final Color primaryPressed;
  final Color neutral;
  final Color textSecondary;
  final Color border;
  final Color borderStrong;
  final Color surfaceMuted;
  final Color textDisabled;
  final Color success;
  final Color successSoft;
  final Color warning;
  final Color warningSoft;
  final Color errorSoft;
  final Color primaryOnDark;
  final Color pressedOverlay;

  @override
  AppThemeColors copyWith({
    Color? navy,
    Color? primarySoft,
    Color? primaryPressed,
    Color? neutral,
    Color? textSecondary,
    Color? border,
    Color? borderStrong,
    Color? surfaceMuted,
    Color? textDisabled,
    Color? success,
    Color? successSoft,
    Color? warning,
    Color? warningSoft,
    Color? errorSoft,
    Color? primaryOnDark,
    Color? pressedOverlay,
  }) {
    return AppThemeColors(
      navy: navy ?? this.navy,
      primarySoft: primarySoft ?? this.primarySoft,
      primaryPressed: primaryPressed ?? this.primaryPressed,
      neutral: neutral ?? this.neutral,
      textSecondary: textSecondary ?? this.textSecondary,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      textDisabled: textDisabled ?? this.textDisabled,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      errorSoft: errorSoft ?? this.errorSoft,
      primaryOnDark: primaryOnDark ?? this.primaryOnDark,
      pressedOverlay: pressedOverlay ?? this.pressedOverlay,
    );
  }

  @override
  AppThemeColors lerp(ThemeExtension<AppThemeColors>? other, double t) {
    if (other is! AppThemeColors) {
      return this;
    }
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppThemeColors(
      navy: mix(navy, other.navy),
      primarySoft: mix(primarySoft, other.primarySoft),
      primaryPressed: mix(primaryPressed, other.primaryPressed),
      neutral: mix(neutral, other.neutral),
      textSecondary: mix(textSecondary, other.textSecondary),
      border: mix(border, other.border),
      borderStrong: mix(borderStrong, other.borderStrong),
      surfaceMuted: mix(surfaceMuted, other.surfaceMuted),
      textDisabled: mix(textDisabled, other.textDisabled),
      success: mix(success, other.success),
      successSoft: mix(successSoft, other.successSoft),
      warning: mix(warning, other.warning),
      warningSoft: mix(warningSoft, other.warningSoft),
      errorSoft: mix(errorSoft, other.errorSoft),
      primaryOnDark: mix(primaryOnDark, other.primaryOnDark),
      pressedOverlay: mix(pressedOverlay, other.pressedOverlay),
    );
  }
}
