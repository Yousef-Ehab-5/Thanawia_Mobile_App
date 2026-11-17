import 'package:flutter/painting.dart';

/// Type scale from the approved design system (Gate 0, §2). Typeface: Inter, bundled.
///
/// Styles carry size, line height, weight and letter spacing only. Colors are applied
/// by the theme, so the same style can be navy, secondary or primary as needed.
/// Line heights sit on a 4-dp baseline. Text always follows the system text size;
/// nothing here limits scaling.
abstract final class AppTypography {
  static const String fontFamily = 'Inter';

  /// Screen titles ("Explore"), profile names, sign-in headline. 28/36, ExtraBold.
  static const TextStyle display = TextStyle(
    fontFamily: fontFamily,
    fontSize: 28,
    height: 36 / 28,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.4,
  );

  /// "Thanawia" wordmark and the "Center profile" top-bar title. 22/28, ExtraBold.
  static const TextStyle brand = TextStyle(
    fontFamily: fontFamily,
    fontSize: 22,
    height: 28 / 22,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.3,
  );

  /// Section headers. 20/28, Bold.
  static const TextStyle titleLarge = TextStyle(
    fontFamily: fontFamily,
    fontSize: 20,
    height: 28 / 20,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
  );

  /// Card names, location-card titles, schedule tile time. 18/24, Bold.
  static const TextStyle titleMedium = TextStyle(
    fontFamily: fontFamily,
    fontSize: 18,
    height: 24 / 18,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.1,
  );

  /// About text, descriptions, input text. 16/24, Regular.
  static const TextStyle bodyLarge = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
  );

  /// Meta rows, schedule subtitles, helper text. 14/20, Regular.
  static const TextStyle bodyMedium = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
  );

  /// Field labels, toggle, Filter/Sort, "See all", text links. 16/24, SemiBold.
  static const TextStyle labelLarge = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
  );

  /// Subject-tile labels, chips. 14/20, SemiBold.
  static const TextStyle labelMedium = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
  );

  /// Tab labels, "Demo" chip, "Last verified". 12/16, Medium.
  static const TextStyle caption = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.1,
  );

  /// Primary and secondary button labels. 18/24, Bold.
  static const TextStyle button = TextStyle(
    fontFamily: fontFamily,
    fontSize: 18,
    height: 24 / 18,
    fontWeight: FontWeight.w700,
    letterSpacing: 0,
  );

  /// Price on cards. 16/24, Bold.
  static const TextStyle price = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w700,
    letterSpacing: 0,
  );

  /// Price banner on profiles. 18/24, Bold.
  static const TextStyle priceLarge = TextStyle(
    fontFamily: fontFamily,
    fontSize: 18,
    height: 24 / 18,
    fontWeight: FontWeight.w700,
    letterSpacing: 0,
  );
}
