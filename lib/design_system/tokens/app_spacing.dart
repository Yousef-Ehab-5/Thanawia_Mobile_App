/// Spacing tokens on the 8-point grid (design system §3), in logical pixels (dp).
abstract final class AppSpacing {
  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s24 = 24;
  static const double s32 = 32;
  static const double s40 = 40;
  static const double s48 = 48;

  /// Side margin on content screens.
  static const double pageMargin = s16;

  /// Side margin on sign-in, sign-up and onboarding screens.
  static const double authPageMargin = s24;

  /// Vertical gap between sections.
  static const double sectionGap = s24;

  /// Gap between a section title and its content.
  static const double sectionTitleGap = s12;

  /// Content is centered at this maximum width on screens wider than 600 dp.
  static const double maxContentWidth = 600;

  /// Minimum size of every tap target.
  static const double minTouchTarget = 48;
}
