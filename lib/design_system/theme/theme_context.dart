import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/app_text_styles.dart';
import 'package:thanawia/design_system/theme/app_theme_colors.dart';

/// Short access to the design-system theme extensions.
///
/// ```dart
/// Text(name, style: context.appText.titleMedium);
/// ColoredBox(color: context.appColors.primarySoft);
/// ```
extension AppThemeContext on BuildContext {
  /// Design-system colors not covered by `Theme.of(context).colorScheme`.
  AppThemeColors get appColors => Theme.of(this).extension<AppThemeColors>()!;

  /// The full design-system type scale.
  AppTextStyles get appText => Theme.of(this).extension<AppTextStyles>()!;
}
