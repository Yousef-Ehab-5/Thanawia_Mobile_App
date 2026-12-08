import 'package:flutter/material.dart';
import 'package:thanawia/design_system/tokens/app_colors.dart';
import 'package:thanawia_brand/thanawia_brand.dart';

/// The semantic colors of the current theme (Brand Identity V1.0).
///
/// Read with `context.appColors` (see `theme_context.dart`).
@immutable
final class AppThemeColors extends ThemeExtension<AppThemeColors> {
  const AppThemeColors({
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.textDisabled,
    required this.link,
    required this.focus,
    required this.surface,
    required this.canvas,
    required this.raised,
    required this.neutral,
    required this.surfaceMuted,
    required this.inverse,
    required this.onInverse,
    required this.border,
    required this.borderStrong,
    required this.primaryHover,
    required this.primaryPressed,
    required this.primarySoft,
    required this.onPrimarySoft,
    required this.disabledSurface,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.error,
    required this.errorSoft,
    required this.info,
    required this.infoSoft,
    required this.nile,
    required this.nileText,
    required this.primaryOnDark,
    required this.pressedOverlay,
  });

  factory AppThemeColors._from(
    ThanawiaColors t, {
    required Color inversePrimary,
    required Color pressed,
  }) {
    return AppThemeColors(
      textPrimary: t.textPrimary,
      textSecondary: t.textSecondary,
      textTertiary: t.textTertiary,
      textDisabled: t.disabledFg,
      link: t.textLink,
      focus: t.borderFocus,
      surface: t.bgSurface,
      canvas: t.bgCanvas,
      raised: t.bgRaised,
      neutral: t.bgCanvas,
      surfaceMuted: t.bgSubtle,
      inverse: t.bgInverse,
      onInverse: t.textOnInverse,
      border: t.borderSubtle,
      borderStrong: t.borderStrong,
      primaryHover: t.primaryHover,
      primaryPressed: t.primaryPressed,
      primarySoft: t.primarySubtle,
      onPrimarySoft: t.primaryOnSubtle,
      disabledSurface: t.disabledBg,
      success: t.successFg,
      successSoft: t.successBg,
      warning: t.warningFg,
      warningSoft: t.warningBg,
      error: t.errorFg,
      errorSoft: t.errorBg,
      info: t.infoFg,
      infoSoft: t.infoBg,
      nile: t.accentNile,
      nileText: t.accentNileText,
      primaryOnDark: inversePrimary,
      pressedOverlay: pressed,
    );
  }

  static final AppThemeColors light = AppThemeColors._from(
    ThanawiaColors.light,
    inversePrimary: AppColors.primaryOnDark,
    pressed: AppColors.pressedOverlay,
  );

  static final AppThemeColors dark = AppThemeColors._from(
    ThanawiaColors.dark,
    // On the dark theme's light inverse surface.
    inversePrimary: ThanawiaColors.light.textLink,
    pressed: const Color(0x1AFFFFFF),
  );

  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color textDisabled;
  final Color link;
  final Color focus;
  final Color surface;
  final Color canvas;
  final Color raised;
  final Color neutral;
  final Color surfaceMuted;
  final Color inverse;
  final Color onInverse;
  final Color border;
  final Color borderStrong;
  final Color primaryHover;
  final Color primaryPressed;
  final Color primarySoft;
  final Color onPrimarySoft;
  final Color disabledSurface;
  final Color success;
  final Color successSoft;
  final Color warning;
  final Color warningSoft;
  final Color error;
  final Color errorSoft;
  final Color info;
  final Color infoSoft;
  final Color nile;
  final Color nileText;
  final Color primaryOnDark;
  final Color pressedOverlay;

  @override
  AppThemeColors copyWith({
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? textDisabled,
    Color? link,
    Color? focus,
    Color? surface,
    Color? canvas,
    Color? raised,
    Color? neutral,
    Color? surfaceMuted,
    Color? inverse,
    Color? onInverse,
    Color? border,
    Color? borderStrong,
    Color? primaryHover,
    Color? primaryPressed,
    Color? primarySoft,
    Color? onPrimarySoft,
    Color? disabledSurface,
    Color? success,
    Color? successSoft,
    Color? warning,
    Color? warningSoft,
    Color? error,
    Color? errorSoft,
    Color? info,
    Color? infoSoft,
    Color? nile,
    Color? nileText,
    Color? primaryOnDark,
    Color? pressedOverlay,
  }) {
    return AppThemeColors(
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      textDisabled: textDisabled ?? this.textDisabled,
      link: link ?? this.link,
      focus: focus ?? this.focus,
      surface: surface ?? this.surface,
      canvas: canvas ?? this.canvas,
      raised: raised ?? this.raised,
      neutral: neutral ?? this.neutral,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      inverse: inverse ?? this.inverse,
      onInverse: onInverse ?? this.onInverse,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      primaryHover: primaryHover ?? this.primaryHover,
      primaryPressed: primaryPressed ?? this.primaryPressed,
      primarySoft: primarySoft ?? this.primarySoft,
      onPrimarySoft: onPrimarySoft ?? this.onPrimarySoft,
      disabledSurface: disabledSurface ?? this.disabledSurface,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      error: error ?? this.error,
      errorSoft: errorSoft ?? this.errorSoft,
      info: info ?? this.info,
      infoSoft: infoSoft ?? this.infoSoft,
      nile: nile ?? this.nile,
      nileText: nileText ?? this.nileText,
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
      textPrimary: mix(textPrimary, other.textPrimary),
      textSecondary: mix(textSecondary, other.textSecondary),
      textTertiary: mix(textTertiary, other.textTertiary),
      textDisabled: mix(textDisabled, other.textDisabled),
      link: mix(link, other.link),
      focus: mix(focus, other.focus),
      surface: mix(surface, other.surface),
      canvas: mix(canvas, other.canvas),
      raised: mix(raised, other.raised),
      neutral: mix(neutral, other.neutral),
      surfaceMuted: mix(surfaceMuted, other.surfaceMuted),
      inverse: mix(inverse, other.inverse),
      onInverse: mix(onInverse, other.onInverse),
      border: mix(border, other.border),
      borderStrong: mix(borderStrong, other.borderStrong),
      primaryHover: mix(primaryHover, other.primaryHover),
      primaryPressed: mix(primaryPressed, other.primaryPressed),
      primarySoft: mix(primarySoft, other.primarySoft),
      onPrimarySoft: mix(onPrimarySoft, other.onPrimarySoft),
      disabledSurface: mix(disabledSurface, other.disabledSurface),
      success: mix(success, other.success),
      successSoft: mix(successSoft, other.successSoft),
      warning: mix(warning, other.warning),
      warningSoft: mix(warningSoft, other.warningSoft),
      error: mix(error, other.error),
      errorSoft: mix(errorSoft, other.errorSoft),
      info: mix(info, other.info),
      infoSoft: mix(infoSoft, other.infoSoft),
      nile: mix(nile, other.nile),
      nileText: mix(nileText, other.nileText),
      primaryOnDark: mix(primaryOnDark, other.primaryOnDark),
      pressedOverlay: mix(pressedOverlay, other.pressedOverlay),
    );
  }
}
