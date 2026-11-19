import 'package:flutter/material.dart';

import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';

/// The bar at the top of a profile page (S07 §4.1, S08): a back arrow (48-dp
/// target) on the left and an optional [trailing] action such as the bookmark
/// on the right. It has **no title** (reference, G0-4 #3). 56 dp tall.
///
/// The bookmark is left out in Milestone 1 (T-1): until accounts and favorites
/// exist it would lead to an unbuilt screen.
class AppDetailBar extends StatelessWidget {
  const AppDetailBar({
    required this.backLabel,
    required this.onBack,
    this.trailing,
    super.key,
  });

  /// "Back".
  final String backLabel;
  final VoidCallback onBack;

  /// A right-hand action, e.g. the bookmark button; `null` shows nothing.
  final Widget? trailing;

  /// The bar's height.
  static const double height = 56;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4),
        child: Row(
          children: [
            AppIconButton(
              icon: Icons.arrow_back,
              semanticLabel: backLabel,
              onPressed: onBack,
            ),
            const Spacer(),
            ?trailing,
          ],
        ),
      ),
    );
  }
}
