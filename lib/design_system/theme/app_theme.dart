import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:thanawia/design_system/theme/app_text_styles.dart';
import 'package:thanawia/design_system/theme/app_theme_colors.dart';
import 'package:thanawia/design_system/tokens/app_colors.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/tokens/app_typography.dart';

/// Builds the app's only theme: light (decision G0-5), from the Gate 0 design system.
///
/// Component themes follow design system §7–§8: surfaces with 1-dp borders,
/// 12-dp radius (pills for chips, selectors and search bars, G0-10), 48-dp tap
/// targets, a 6% navy pressed overlay instead of a heavy ripple, and a 2-dp
/// `primary` focus indication.
abstract final class AppTheme {
  static ThemeData light() {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.primary,
      onPrimary: AppColors.surface,
      primaryContainer: AppColors.primarySoft,
      onPrimaryContainer: AppColors.navy,
      secondary: AppColors.navy,
      onSecondary: AppColors.surface,
      secondaryContainer: AppColors.primarySoft,
      onSecondaryContainer: AppColors.navy,
      tertiary: AppColors.success,
      onTertiary: AppColors.surface,
      error: AppColors.error,
      onError: AppColors.surface,
      errorContainer: AppColors.errorSoft,
      onErrorContainer: AppColors.navy,
      surface: AppColors.surface,
      onSurface: AppColors.navy,
      onSurfaceVariant: AppColors.textSecondary,
      surfaceDim: AppColors.surfaceMuted,
      surfaceBright: AppColors.surface,
      surfaceContainerLowest: AppColors.surface,
      surfaceContainerLow: AppColors.neutral,
      surfaceContainer: AppColors.neutral,
      surfaceContainerHigh: AppColors.surfaceMuted,
      surfaceContainerHighest: AppColors.surfaceMuted,
      outline: AppColors.borderStrong,
      outlineVariant: AppColors.border,
      shadow: AppColors.navy,
      scrim: AppColors.navy,
      inverseSurface: AppColors.navy,
      onInverseSurface: AppColors.surface,
      inversePrimary: AppColors.primaryOnDark,
      surfaceTint: Colors.transparent,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      fontFamily: AppTypography.fontFamily,
    );
    final textStyles = AppTextStyles.light;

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
          bodyColor: AppColors.navy,
          displayColor: AppColors.navy,
        );

    const minTapSize = Size(
      AppSpacing.minTouchTarget,
      AppSpacing.minTouchTarget,
    );
    const roundedMedium = RoundedRectangleBorder(
      borderRadius: AppRadii.mediumAll,
    );
    // Filled buttons show "pressed" by changing their fill, so no extra overlay.
    const noOverlay = WidgetStatePropertyAll<Color>(Colors.transparent);
    final surfaceOverlay = WidgetStateProperty.resolveWith<Color?>(
      (states) => states.contains(WidgetState.pressed)
          ? AppColors.pressedOverlay
          : null,
    );

    // Primary button (§7.1): primary fill, pressed = primaryPressed,
    // disabled = surfaceMuted + textDisabled, 48 dp tall, `button` label.
    final primaryButtonStyle = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(minTapSize),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 20),
      ),
      shape: const WidgetStatePropertyAll(roundedMedium),
      textStyle: const WidgetStatePropertyAll(AppTypography.button),
      elevation: const WidgetStatePropertyAll(0),
      overlayColor: noOverlay,
      splashFactory: NoSplash.splashFactory,
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return AppColors.surfaceMuted;
        }
        if (states.contains(WidgetState.pressed)) {
          return AppColors.primaryPressed;
        }
        return AppColors.primary;
      }),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? AppColors.textDisabled
            : AppColors.surface,
      ),
      iconColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? AppColors.textDisabled
            : AppColors.surface,
      ),
      iconSize: const WidgetStatePropertyAll(22),
    );

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.surface,
      canvasColor: AppColors.surface,
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: AppColors.pressedOverlay,
      hoverColor: Colors.transparent,
      focusColor: AppColors.pressedOverlay,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      extensions: <ThemeExtension<dynamic>>[AppThemeColors.light, textStyles],
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.navy,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: textStyles.brand,
        iconTheme: const IconThemeData(color: AppColors.navy, size: 24),
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
        ),
      ),
      iconTheme: const IconThemeData(color: AppColors.navy, size: 24),
      filledButtonTheme: FilledButtonThemeData(style: primaryButtonStyle),
      elevatedButtonTheme: ElevatedButtonThemeData(style: primaryButtonStyle),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(minTapSize),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 20),
          ),
          shape: const WidgetStatePropertyAll(roundedMedium),
          textStyle: const WidgetStatePropertyAll(AppTypography.button),
          splashFactory: NoSplash.splashFactory,
          overlayColor: surfaceOverlay,
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? AppColors.surfaceMuted
                : AppColors.surface,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? AppColors.textDisabled
                : AppColors.primary,
          ),
          iconColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? AppColors.textDisabled
                : AppColors.primary,
          ),
          iconSize: const WidgetStatePropertyAll(22),
          side: WidgetStateProperty.resolveWith(
            (states) => BorderSide(
              color: states.contains(WidgetState.disabled)
                  ? AppColors.border
                  : AppColors.primary,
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
          shape: const WidgetStatePropertyAll(roundedMedium),
          textStyle: const WidgetStatePropertyAll(AppTypography.labelLarge),
          splashFactory: NoSplash.splashFactory,
          overlayColor: surfaceOverlay,
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? AppColors.textDisabled
                : AppColors.primary,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(minTapSize),
          iconSize: const WidgetStatePropertyAll(24),
          splashFactory: NoSplash.splashFactory,
          overlayColor: surfaceOverlay,
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? AppColors.textDisabled
                : AppColors.navy,
          ),
        ),
      ),
      // Text field (§7.2, G0-1): white fill, 1-dp borderStrong, 2-dp primary when
      // focused, 2-dp error when invalid, 48 dp tall, radius 12.
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? AppColors.surfaceMuted
              : AppColors.surface,
        ),
        constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s12,
          vertical: AppSpacing.s12,
        ),
        hintStyle: AppTypography.bodyLarge.copyWith(
          color: AppColors.textSecondary,
        ),
        labelStyle: AppTypography.labelLarge.copyWith(color: AppColors.navy),
        helperStyle: AppTypography.bodyMedium.copyWith(
          color: AppColors.textSecondary,
        ),
        errorStyle: AppTypography.bodyMedium.copyWith(color: AppColors.error),
        prefixIconColor: AppColors.textSecondary,
        suffixIconColor: AppColors.textSecondary,
        border: _fieldBorder(AppColors.borderStrong, AppBorders.hairline),
        enabledBorder: _fieldBorder(
          AppColors.borderStrong,
          AppBorders.hairline,
        ),
        disabledBorder: _fieldBorder(AppColors.border, AppBorders.hairline),
        focusedBorder: _fieldBorder(AppColors.primary, AppBorders.emphasis),
        errorBorder: _fieldBorder(AppColors.error, AppBorders.emphasis),
        focusedErrorBorder: _fieldBorder(AppColors.error, AppBorders.emphasis),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: AppColors.primary,
        selectionColor: AppColors.primary.withValues(alpha: 0.24),
        selectionHandleColor: AppColors.primary,
      ),
      // Material `Card` fallback: white, 1-dp border, radius 12. Design-system
      // cards use `AppCard`, which adds the shared subtle shadow (G0-9).
      cardTheme: const CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.mediumAll,
          side: BorderSide(color: AppColors.border),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: AppBorders.hairline,
        space: AppBorders.hairline,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surface,
        selectedColor: AppColors.primarySoft,
        disabledColor: AppColors.surfaceMuted,
        checkmarkColor: AppColors.primary,
        labelStyle: textStyles.labelMedium,
        side: const BorderSide(color: AppColors.border),
        // Choice chips are pills (G0-10).
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4),
      ),
      // Material `NavigationBar` fallback. The app uses the design-system
      // `AppBottomNavigation` (floating, G0-8 and G0-11).
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: AppColors.surfaceMuted,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppTypography.caption.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                )
              : AppTypography.caption.copyWith(color: AppColors.navy),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected)
                ? AppColors.primary
                : AppColors.navy,
          ),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        modalBackgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: AppColors.scrim,
        elevation: 8,
        modalElevation: 8,
        shadowColor: AppColors.navy,
        showDragHandle: true,
        dragHandleColor: AppColors.borderStrong,
        dragHandleSize: Size(36, 4),
        shape: RoundedRectangleBorder(borderRadius: AppRadii.largeTop),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        barrierColor: AppColors.scrim,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.largeAll),
        titleTextStyle: textStyles.titleLarge,
        contentTextStyle: textStyles.bodyLarge,
      ),
      // Snackbar (§7.18): navy, white text, action in primaryOnDark, radius 12.
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.navy,
        contentTextStyle: AppTypography.bodyMedium.copyWith(
          color: AppColors.surface,
        ),
        actionTextColor: AppColors.primaryOnDark,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.mediumAll),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.primary,
        linearTrackColor: AppColors.surfaceMuted,
        circularTrackColor: Colors.transparent,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: AppColors.navy,
        textColor: AppColors.navy,
        titleTextStyle: textStyles.bodyLarge,
        subtitleTextStyle: AppTypography.bodyMedium.copyWith(
          color: AppColors.textSecondary,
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
