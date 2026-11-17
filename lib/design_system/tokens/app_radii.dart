import 'package:flutter/widgets.dart';

/// Corner radius tokens (design system §4).
abstract final class AppRadii {
  /// Photos inside row cards, icon boxes, chips inside fields.
  static const double small = 8;

  /// Default: cards, buttons, text fields, search bar, tiles, toggles, banners, photos.
  static const double medium = 12;

  /// Bottom sheets (top corners) and dialogs.
  static const double large = 16;

  /// Pills: "Demo" chip, active-filter chips, badges.
  static const double full = 999;

  static const BorderRadius smallAll = BorderRadius.all(Radius.circular(small));
  static const BorderRadius mediumAll = BorderRadius.all(
    Radius.circular(medium),
  );
  static const BorderRadius largeAll = BorderRadius.all(Radius.circular(large));
  static const BorderRadius fullAll = BorderRadius.all(Radius.circular(full));
  static const BorderRadius largeTop = BorderRadius.vertical(
    top: Radius.circular(large),
  );
}

/// Border width tokens (design system §4).
abstract final class AppBorders {
  /// Cards, dividers and outlined controls (`border` color).
  static const double hairline = 1;

  /// Outlined (secondary) buttons, in `primary`.
  static const double outlinedButton = 1.5;

  /// Focused and invalid text fields, and the focus ring.
  static const double emphasis = 2;
}
