import 'package:flutter/painting.dart';

/// Shadow tokens (design system §4, amendment G0-9).
abstract final class AppShadows {
  /// The one shared, subtle shadow: navy at 6% opacity, 1 dp down, 3 dp blur.
  ///
  /// Used on cards and on the floating bottom navigation, always together with
  /// their 1-dp border. Bottom sheets and dialogs keep the theme's own shadow.
  static const List<BoxShadow> subtle = [
    BoxShadow(color: Color(0x0F0C1B44), offset: Offset(0, 1), blurRadius: 3),
  ];
}
