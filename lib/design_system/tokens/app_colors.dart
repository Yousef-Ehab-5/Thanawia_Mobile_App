import 'dart:ui';

import 'package:thanawia_brand/thanawia_brand.dart';

/// The light values of the Brand Identity V1.0 tokens as compile-time
/// constants (`test/brand/brand_tokens_test.dart` keeps them equal to
/// `ThanawiaColors.light`).
///
/// Widgets read colors from the theme (`Theme.of(context).colorScheme` or
/// `context.appColors`), never from here, so that dark surfaces stay readable.
abstract final class AppColors {
  static const Color surface = ThanawiaPalette.white;
  static const Color canvas = ThanawiaPalette.paper;
  static const Color neutral = ThanawiaPalette.paper;
  static const Color surfaceMuted = ThanawiaScales.navy50;

  static const Color navy = ThanawiaPalette.deep;
  static const Color textSecondary = ThanawiaScales.navy600;
  static const Color textTertiary = Color(0xFF5E6987);
  static const Color textDisabled = ThanawiaScales.navy400;

  static const Color border = ThanawiaScales.navy100;
  static const Color borderStrong = ThanawiaScales.navy400;

  static const Color primary = ThanawiaPalette.royal;
  static const Color primaryHover = ThanawiaScales.royal600;
  static const Color primaryPressed = ThanawiaScales.royal700;
  static const Color primarySoft = ThanawiaScales.royal50;
  static const Color primaryOnDark = ThanawiaScales.periwinkle400;

  static const Color disabledSurface = ThanawiaScales.navy100;

  static const Color success = Color(0xFF0E7A4E);
  static const Color successSoft = Color(0xFFE7F6EE);
  static const Color warning = Color(0xFF8F5400);
  static const Color warningSoft = Color(0xFFFFF4E0);
  static const Color error = Color(0xFFC4241A);
  static const Color errorSoft = Color(0xFFFDECEA);

  /// Deep at 40% opacity, behind bottom sheets and dialogs.
  static const Color scrim = Color(0x660C1B44);

  /// Deep at 6% opacity: pressed overlay on white and soft surfaces.
  static const Color pressedOverlay = Color(0x0F0C1B44);
}
