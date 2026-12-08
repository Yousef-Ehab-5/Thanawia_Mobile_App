import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/tokens/app_text_scale.dart';

/// The "Demo" label on demo listings (design system §9, D5): a pill with a
/// white fill at 92% opacity, 1-dp `border` and caption SemiBold navy text. It
/// grows with the text size.
///
/// Place it on photos (grid and cover cards) or after the name (list and row
/// cards, profiles). Screen readers get "Demo listing." through the card's
/// combined label, so the badge itself is not read again inside a card.
class AppDemoBadge extends StatelessWidget {
  const AppDemoBadge({required this.label, super.key});

  /// "Demo", from localization.
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      constraints: const BoxConstraints(minHeight: 20),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s8,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.92),
        borderRadius: AppRadii.fullAll,
        border: Border.all(color: colors.border),
      ),
      child: Text(
        label,
        style: context.appText.caption.copyWith(
          color: colors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// The color family of an [AppStatusBadge].
enum AppBadgeTone { neutral, info, success, warning, error }

/// A small status pill, e.g. "2 branches" or "In stock": soft fill, navy
/// caption text and a dot in the tone's color. Text never relies on color, so
/// it stays readable (§1.3).
class AppStatusBadge extends StatelessWidget {
  const AppStatusBadge({
    required this.label,
    this.tone = AppBadgeTone.neutral,
    this.showDot = true,
    super.key,
  });

  final String label;
  final AppBadgeTone tone;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final scheme = Theme.of(context).colorScheme;
    final (Color fill, Color dot) = switch (tone) {
      AppBadgeTone.neutral => (colors.surfaceMuted, colors.textSecondary),
      AppBadgeTone.info => (colors.primarySoft, scheme.primary),
      AppBadgeTone.success => (colors.successSoft, colors.success),
      AppBadgeTone.warning => (colors.warningSoft, colors.warning),
      AppBadgeTone.error => (colors.errorSoft, scheme.error),
    };
    return Container(
      constraints: const BoxConstraints(minHeight: 24),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s8,
        vertical: 4,
      ),
      decoration: BoxDecoration(color: fill, borderRadius: AppRadii.fullAll),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            ExcludeSemantics(
              child: DecoratedBox(
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                child: const SizedBox.square(dimension: 6),
              ),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              style: context.appText.caption.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A card title with its status badge beside it, or below it at large text
/// sizes, where a badge alone can be wider than the room left next to the
/// title (found at 320 dp and 200% on the Schedule and the staff console).
class AppTitleWithBadge extends StatelessWidget {
  const AppTitleWithBadge({
    required this.title,
    required this.badge,
    this.style,
    super.key,
  });

  final String title;
  final Widget badge;

  /// `titleMedium` unless given.
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final text = Text(title, style: style ?? context.appText.titleMedium);
    if (AppTextScale.isLarge(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          text,
          const SizedBox(height: AppSpacing.s4),
          badge,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: text),
        const SizedBox(width: AppSpacing.s8),
        badge,
      ],
    );
  }
}
