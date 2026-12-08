import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:thanawia/design_system/theme/app_focus_ring.dart';
import 'package:thanawia/design_system/theme/app_text_styles.dart';
import 'package:thanawia/design_system/theme/app_theme_colors.dart';
import 'package:thanawia/design_system/tokens/app_colors.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/tokens/app_typography.dart';
import 'package:thanawia_brand/thanawia_brand.dart';

/// The themes of Brand Identity V1.0, built once from its semantic tokens.
///
/// Surfaces with 1-dp borders, 12-dp radius (pills for chips, selectors and
/// search bars), 48-dp tap targets, a soft pressed overlay and a 2-dp focus
/// ring in `border.focus`.
///
/// The apps run [light]; [dark] is complete and tested but not offered to users
/// (there is no theme setting). The dashboards' Deep sidebar uses [dark].
///
/// In the dark theme `colorScheme.primary` is the readable accent
/// (`text.link`), because `primary.default` is only 3.24:1 as text on Deep;
/// filled buttons keep `primary.default` with white labels.
abstract final class AppTheme {
  static ThemeData light() => _build(
    Brightness.light,
    ThanawiaColors.light,
    AppThemeColors.light,
    AppTextStyles.light,
  );

  static ThemeData dark() => _build(
    Brightness.dark,
    ThanawiaColors.dark,
    AppThemeColors.dark,
    AppTextStyles.dark,
  );

  static ThemeData _build(
    Brightness brightness,
    ThanawiaColors tokens,
    AppThemeColors colors,
    AppTextStyles textStyles,
  ) {
    final isLight = brightness == Brightness.light;
    final accent = isLight ? tokens.primaryDefault : tokens.textLink;
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: accent,
      onPrimary: isLight ? tokens.textOnPrimary : colors.surface,
      primaryContainer: colors.primarySoft,
      onPrimaryContainer: colors.onPrimarySoft,
      secondary: colors.textPrimary,
      onSecondary: colors.surface,
      secondaryContainer: colors.primarySoft,
      onSecondaryContainer: colors.onPrimarySoft,
      tertiary: colors.success,
      onTertiary: colors.surface,
      error: colors.error,
      onError: colors.surface,
      errorContainer: colors.errorSoft,
      onErrorContainer: colors.textPrimary,
      surface: colors.surface,
      onSurface: colors.textPrimary,
      onSurfaceVariant: colors.textSecondary,
      surfaceDim: colors.surfaceMuted,
      surfaceBright: colors.raised,
      surfaceContainerLowest: colors.surface,
      surfaceContainerLow: colors.canvas,
      surfaceContainer: colors.raised,
      surfaceContainerHigh: colors.surfaceMuted,
      surfaceContainerHighest: colors.surfaceMuted,
      outline: colors.borderStrong,
      outlineVariant: colors.border,
      shadow: ThanawiaPalette.deep,
      scrim: ThanawiaPalette.deep,
      inverseSurface: colors.inverse,
      onInverseSurface: colors.onInverse,
      inversePrimary: colors.primaryOnDark,
      surfaceTint: Colors.transparent,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      fontFamily: AppTypography.fontFamily,
      fontFamilyFallback: AppTypography.fontFamilyFallback,
    );

    // Material slots mapped onto the design-system scale; colors applied below.
    final textTheme = base.textTheme
        .copyWith(
          headlineSmall: AppTypography.display,
          titleLarge: AppTypography.titleLarge,
          titleMedium: AppTypography.titleMedium,
          titleSmall: AppTypography.labelLarge,
          bodyLarge: AppTypography.bodyLarge,
          bodyMedium: AppTypography.bodyMedium,
          bodySmall: AppTypography.caption,
          labelLarge: AppTypography.labelLarge,
          labelMedium: AppTypography.labelMedium,
          labelSmall: AppTypography.caption,
        )
        .apply(
          fontFamily: AppTypography.fontFamily,
          fontFamilyFallback: AppTypography.fontFamilyFallback,
          bodyColor: colors.textPrimary,
          displayColor: colors.textPrimary,
        );

    const minTapSize = Size(
      AppSpacing.minTouchTarget,
      AppSpacing.minTouchTarget,
    );
    final shape = WidgetStateProperty.resolveWith<OutlinedBorder>(
      (states) => states.contains(WidgetState.focused)
          ? AppFocusRingBorder(
              ring: colors.focus,
              borderRadius: AppRadii.mediumAll,
            )
          : const RoundedRectangleBorder(borderRadius: AppRadii.mediumAll),
    );
    // Filled buttons show their states by changing the fill, so no overlay.
    const noOverlay = WidgetStatePropertyAll<Color>(Colors.transparent);
    final surfaceOverlay = WidgetStateProperty.resolveWith<Color?>(
      (states) =>
          states.contains(WidgetState.pressed) ||
              states.contains(WidgetState.hovered)
          ? colors.pressedOverlay
          : null,
    );
    Color onSurfaceState(Set<WidgetState> states, Color enabled) =>
        states.contains(WidgetState.disabled) ? colors.textDisabled : enabled;

    // Primary button: primary.default, then hover and pressed fills; disabled
    // uses the disabled pair. 48 dp tall.
    final primaryButtonStyle = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(minTapSize),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 20),
      ),
      shape: shape,
      textStyle: const WidgetStatePropertyAll(AppTypography.button),
      elevation: const WidgetStatePropertyAll(0),
      overlayColor: noOverlay,
      splashFactory: NoSplash.splashFactory,
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return colors.disabledSurface;
        }
        if (states.contains(WidgetState.pressed)) return colors.primaryPressed;
        if (states.contains(WidgetState.hovered)) return colors.primaryHover;
        return tokens.primaryDefault;
      }),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => onSurfaceState(states, tokens.textOnPrimary),
      ),
      iconColor: WidgetStateProperty.resolveWith(
        (states) => onSurfaceState(states, tokens.textOnPrimary),
      ),
      iconSize: const WidgetStatePropertyAll(22),
    );

    return base.copyWith(
      scaffoldBackgroundColor: colors.canvas,
      canvasColor: colors.surface,
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: colors.pressedOverlay,
      hoverColor: colors.pressedOverlay,
      focusColor: colors.focus.withValues(alpha: 0.16),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      extensions: <ThemeExtension<dynamic>>[colors, textStyles],
      appBarTheme: AppBarTheme(
        backgroundColor: colors.surface,
        foregroundColor: colors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: textStyles.brand,
        iconTheme: IconThemeData(color: colors.textPrimary, size: 24),
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: isLight ? Brightness.dark : Brightness.light,
          statusBarBrightness: brightness,
        ),
      ),
      iconTheme: IconThemeData(color: colors.textPrimary, size: 24),
      filledButtonTheme: FilledButtonThemeData(style: primaryButtonStyle),
      elevatedButtonTheme: ElevatedButtonThemeData(style: primaryButtonStyle),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(minTapSize),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 20),
          ),
          shape: shape,
          textStyle: const WidgetStatePropertyAll(AppTypography.button),
          splashFactory: NoSplash.splashFactory,
          overlayColor: surfaceOverlay,
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? colors.disabledSurface
                : colors.surface,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => onSurfaceState(states, accent),
          ),
          iconColor: WidgetStateProperty.resolveWith(
            (states) => onSurfaceState(states, accent),
          ),
          iconSize: const WidgetStatePropertyAll(22),
          side: WidgetStateProperty.resolveWith(
            (states) => BorderSide(
              color: states.contains(WidgetState.disabled)
                  ? colors.border
                  : accent,
              width: AppBorders.outlinedButton,
            ),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(minTapSize),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: AppSpacing.s8),
          ),
          shape: shape,
          textStyle: const WidgetStatePropertyAll(AppTypography.labelLarge),
          splashFactory: NoSplash.splashFactory,
          overlayColor: surfaceOverlay,
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => onSurfaceState(states, colors.link),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(minTapSize),
          iconSize: const WidgetStatePropertyAll(24),
          shape: shape,
          splashFactory: NoSplash.splashFactory,
          overlayColor: surfaceOverlay,
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => onSurfaceState(states, colors.textPrimary),
          ),
        ),
      ),
      // Text field: surface fill, 1-dp border.strong, 2-dp focus ring color,
      // 2-dp error when invalid, 48 dp tall, radius 12.
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? colors.surfaceMuted
              : colors.surface,
        ),
        constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s12,
          vertical: AppSpacing.s12,
        ),
        hintStyle: AppTypography.bodyLarge.copyWith(color: colors.textTertiary),
        labelStyle: AppTypography.labelLarge.copyWith(
          color: colors.textPrimary,
        ),
        helperStyle: AppTypography.bodyMedium.copyWith(
          color: colors.textSecondary,
        ),
        errorStyle: AppTypography.bodyMedium.copyWith(color: colors.error),
        prefixIconColor: colors.textSecondary,
        suffixIconColor: colors.textSecondary,
        border: _fieldBorder(colors.borderStrong, AppBorders.hairline),
        enabledBorder: _fieldBorder(colors.borderStrong, AppBorders.hairline),
        disabledBorder: _fieldBorder(colors.border, AppBorders.hairline),
        focusedBorder: _fieldBorder(colors.focus, AppBorders.emphasis),
        errorBorder: _fieldBorder(colors.error, AppBorders.emphasis),
        focusedErrorBorder: _fieldBorder(colors.error, AppBorders.emphasis),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: accent,
        selectionColor: accent.withValues(alpha: 0.24),
        selectionHandleColor: accent,
      ),
      // Material `Card` fallback; design-system cards use `AppCard`.
      cardTheme: CardThemeData(
        color: colors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.mediumAll,
          side: BorderSide(color: colors.border),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colors.border,
        thickness: AppBorders.hairline,
        space: AppBorders.hairline,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: colors.surface,
        selectedColor: colors.primarySoft,
        disabledColor: colors.surfaceMuted,
        checkmarkColor: accent,
        labelStyle: textStyles.labelMedium,
        side: BorderSide(color: colors.border),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4),
      ),
      // Material `NavigationBar` fallback; the app uses `AppBottomNavigation`.
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: colors.primarySoft,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppTypography.caption.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w600,
                )
              : AppTypography.caption.copyWith(color: colors.textSecondary),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected)
                ? accent
                : colors.textSecondary,
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: colors.raised,
        surfaceTintColor: Colors.transparent,
        textStyle: textStyles.bodyMedium,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: colors.inverse,
          borderRadius: AppRadii.mediumAll,
        ),
        textStyle: AppTypography.caption.copyWith(color: colors.onInverse),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        modalBackgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: AppColors.scrim,
        elevation: 8,
        modalElevation: 8,
        shadowColor: ThanawiaPalette.deep,
        showDragHandle: true,
        dragHandleColor: colors.borderStrong,
        dragHandleSize: const Size(36, 4),
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.largeTop),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        barrierColor: AppColors.scrim,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.largeAll),
        titleTextStyle: textStyles.titleLarge,
        contentTextStyle: textStyles.bodyLarge,
      ),
      // Snackbar: the inverse surface, radius 12.
      snackBarTheme: SnackBarThemeData(
        backgroundColor: colors.inverse,
        contentTextStyle: AppTypography.bodyMedium.copyWith(
          color: colors.onInverse,
        ),
        actionTextColor: colors.primaryOnDark,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.mediumAll),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: accent,
        linearTrackColor: colors.surfaceMuted,
        circularTrackColor: Colors.transparent,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: colors.textPrimary,
        textColor: colors.textPrimary,
        titleTextStyle: textStyles.bodyLarge,
        subtitleTextStyle: AppTypography.bodyMedium.copyWith(
          color: colors.textSecondary,
        ),
        minTileHeight: AppSpacing.minTouchTarget,
      ),
    );
  }

  static OutlineInputBorder _fieldBorder(Color color, double width) {
    return OutlineInputBorder(
      borderRadius: AppRadii.mediumAll,
      borderSide: BorderSide(color: color, width: width),
    );
  }
}
