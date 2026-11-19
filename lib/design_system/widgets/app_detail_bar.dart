import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';

/// The bar at the top of a profile page (S07 §4.1, S08 §4.1): a back arrow
/// (48-dp target) on the left and an optional [trailing] action such as the
/// bookmark on the right. The teacher profile has **no title** (reference,
/// G0-4 #3); the center profile keeps its title "Center profile" ([title], in
/// the brand style), which wraps at large text and is never truncated: the bar
/// then grows beyond 56 dp.
///
/// The bookmark is left out in Milestone 1 (T-1): until accounts and favorites
/// exist it would lead to an unbuilt screen.
class AppDetailBar extends StatelessWidget {
  const AppDetailBar({
    required this.backLabel,
    required this.onBack,
    this.title,
    this.trailing,
    super.key,
  });

  /// "Back".
  final String backLabel;
  final VoidCallback onBack;

  /// A label such as "Center profile"; `null` for no title. It is not a
  /// heading: the page heading is the name below.
  final String? title;

  /// A right-hand action, e.g. the bookmark button; `null` shows nothing.
  final Widget? trailing;

  /// The bar's height.
  static const double height = 56;

  @override
  Widget build(BuildContext context) {
    final title = this.title;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: height),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4),
        child: Row(
          children: [
            AppIconButton(
              icon: Icons.arrow_back,
              semanticLabel: backLabel,
              onPressed: onBack,
            ),
            if (title != null)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s8,
                    vertical: AppSpacing.s8,
                  ),
                  child: Text(title, style: context.appText.brand),
                ),
              )
            else
              const Spacer(),
            ?trailing,
          ],
        ),
      ),
    );
  }
}
