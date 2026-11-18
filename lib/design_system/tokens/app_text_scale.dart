import 'package:flutter/widgets.dart';

/// The "large text" rule shared by every layout that changes at 130% text
/// (design system §11: two-column grids become one column, photos shrink,
/// buttons stack, rows scroll).
///
/// Android stores the 130% setting as a 32-bit float, so the app receives
/// 1.2999999523…, not 1.3. A plain `>= 1.3` check would miss the most common
/// large-text setting, so a small tolerance is allowed.
abstract final class AppTextScale {
  /// Text scale from which layouts switch to their large-text form.
  static const double large = 1.3;

  static const double _tolerance = 0.01;

  /// Whether the text scale in [scale] counts as large text.
  static bool isLargeScale(double scale) => scale >= large - _tolerance;

  /// Whether the user's text size, read from [context], counts as large text.
  static bool isLarge(BuildContext context) =>
      isLargeScale(MediaQuery.textScalerOf(context).scale(1));
}
