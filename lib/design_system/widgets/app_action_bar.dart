import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';

/// The sticky action bar on profiles (design system §7.17): white, 1-dp top
/// `border`, 16/12 padding plus the bottom safe area.
///
/// - One [primary] button, or [primary] + [secondary] (e.g. "Contact teacher"
///   + "Directions").
/// - The pair sits side by side only on screens ≥ 380 dp with text < 130%;
///   otherwise the buttons stack full width, primary on top, so labels never
///   wrap inside a button.
/// - An optional [note] sits above the buttons, e.g. the demo note "Demo
///   listing: contact and directions are disabled." (DS-5).
///
/// Pass `AppPrimaryButton` / `AppSecondaryButton` with `expand: true`. Moving
/// the bar to the end of the content when it is taller than 35% of the screen
/// (T-3) is decided by the screen, which knows the layout.
class AppActionBar extends StatelessWidget {
  const AppActionBar({
    required this.primary,
    this.secondary,
    this.note,
    super.key,
  });

  final Widget primary;
  final Widget? secondary;
  final String? note;

  /// Minimum screen width for side-by-side buttons.
  static const double sideBySideMinWidth = 380;

  /// Text scale from which the buttons always stack.
  static const double stackTextScale = 1.3;

  /// Whether a primary + secondary pair fits side by side.
  static bool sideBySide(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= sideBySideMinWidth &&
      MediaQuery.textScalerOf(context).scale(1) < stackTextScale;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final note = this.note;
    final secondary = this.secondary;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.pageMargin,
            vertical: AppSpacing.s12,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (note != null) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ExcludeSemantics(
                      child: Icon(
                        Icons.info_outline,
                        size: 20,
                        color: colors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s8),
                    Expanded(
                      child: Text(note, style: context.appText.bodyMedium),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.s12),
              ],
              if (secondary == null)
                primary
              else if (sideBySide(context))
                // The secondary button is sized to its label; the primary
                // takes the remaining width (§7.17).
                Row(
                  children: [
                    Expanded(child: primary),
                    const SizedBox(width: AppSpacing.s12),
                    IntrinsicWidth(child: secondary),
                  ],
                )
              else ...[
                primary,
                const SizedBox(height: AppSpacing.s12),
                secondary,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
