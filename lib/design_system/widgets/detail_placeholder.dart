import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';

/// **Temporary (Phase 4 only).** A neutral page for a profile opened above the
/// tabs until its real screen is built (teacher profile in Step 4.4, center
/// profile in Step 4.5). It has a back button and a message, and never shows
/// raw IDs. Delete when the real screens replace it.
class DetailPlaceholder extends StatelessWidget {
  const DetailPlaceholder({
    required this.title,
    required this.message,
    required this.backLabel,
    required this.onBack,
    super.key,
  });

  final String title;
  final String message;

  /// "Back".
  final String backLabel;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.pageMargin),
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppIconButton(
                icon: Icons.arrow_back,
                semanticLabel: backLabel,
                onPressed: onBack,
              ),
            ),
            const SizedBox(height: AppSpacing.s8),
            Semantics(
              header: true,
              child: Text(title, style: context.appText.display),
            ),
            const SizedBox(height: AppSpacing.s8),
            Text(
              message,
              style: context.appText.bodyMedium.copyWith(
                color: context.appColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
