import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';

/// **Temporary (Phase 3 only).** A neutral page used for the four tab destinations
/// until the real screens are built in Phase 4. It shows the page title, a short
/// message and empty neutral blocks (no content, no data), so tab switching and
/// scroll-position preservation can be checked. Delete when Phase 4 replaces it.
class ScreenPlaceholder extends StatelessWidget {
  const ScreenPlaceholder({
    required this.title,
    required this.message,
    this.footer,
    super.key,
  });

  final String title;
  final String message;

  /// Optional widget shown after the message (e.g. the licenses link on Profile).
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          // The bottom padding includes the floating navigation bar's height
          // (provided by the Scaffold), so the last block scrolls above it.
          padding: EdgeInsets.fromLTRB(
            AppSpacing.pageMargin,
            AppSpacing.pageMargin,
            AppSpacing.pageMargin,
            AppSpacing.pageMargin + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            Semantics(
              header: true,
              child: Text(title, style: context.appText.display),
            ),
            const SizedBox(height: AppSpacing.s8),
            Text(
              message,
              style: context.appText.bodyMedium.copyWith(
                color: colors.textSecondary,
              ),
            ),
            if (footer != null) ...[
              const SizedBox(height: AppSpacing.s8),
              Align(alignment: AlignmentDirectional.centerStart, child: footer),
            ],
            const SizedBox(height: AppSpacing.sectionGap),
            for (var i = 0; i < 8; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.s12),
                child: ExcludeSemantics(
                  child: Container(
                    height: 96,
                    decoration: BoxDecoration(
                      color: colors.neutral,
                      borderRadius: AppRadii.mediumAll,
                      border: Border.all(color: colors.border),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
