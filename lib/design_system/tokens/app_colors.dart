import 'dart:ui';

/// Color tokens from the approved design system (Gate 0, `docs/design/design-system.md` §1).
///
/// Widgets should read colors from the theme (`Theme.of(context).colorScheme` or
/// `context.appColors`), not from this class directly. This class is the single
/// definition the theme is built from.
abstract final class AppColors {
  // Approved palette (§1.1)
  static const Color surface = Color(0xFFFFFFFF);
  static const Color navy = Color(0xFF142B4A);
  static const Color primary = Color(0xFF2563EB);
  static const Color primarySoft = Color(0xFFEFF6FF);
  static const Color neutral = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color border = Color(0xFFE2E8F0);
  static const Color error = Color(0xFFDC2626);
  static const Color success = Color(0xFF15803D);
  static const Color warning = Color(0xFFB45309);

  // Derived tokens (§1.2, decision G0-2)
  static const Color primaryPressed = Color(0xFF1D4ED8);
  static const Color borderStrong = Color(0xFFCBD5E1);
  static const Color surfaceMuted = Color(0xFFF1F5F9);
  static const Color textDisabled = Color(0xFF94A3B8);
  static const Color errorSoft = Color(0xFFFEF2F2);
  static const Color successSoft = Color(0xFFF0FDF4);
  static const Color warningSoft = Color(0xFFFFFBEB);
  static const Color primaryOnDark = Color(0xFF93C5FD);

  /// Navy at 40% opacity, behind bottom sheets and dialogs.
  static const Color scrim = Color(0x66142B4A);

  /// Navy at 6% opacity: pressed overlay on white and soft surfaces (§8).
  static const Color pressedOverlay = Color(0x0F142B4A);
}
