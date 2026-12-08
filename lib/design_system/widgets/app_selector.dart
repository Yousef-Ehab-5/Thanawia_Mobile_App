import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_pressable.dart';

/// The branch / location selector (design system §7.13): a 48-dp-high white
/// field with a 1-dp `border` and 12-dp corners. The left segment holds the
/// label ("Branch", "Location") on `primarySoft`; the right shows the chosen
/// value and a chevron. Tapping it opens a sheet.
///
/// - **Wrapping (T-2):** when the room left beside the label is less than
///   160 dp × the text scale, the value moves **below** the label, full width.
///   The value wraps and is never truncated.
/// - **Static (one branch):** with no [onTap] it is plain text with a building
///   icon, no border and no chevron.
/// - **No value yet** ([isPlaceholder]): the placeholder text shows in
///   secondary color.
///
/// Screen readers hear [semanticLabel], e.g. "Branch: Shoubra branch.
/// Double-tap to change."
class AppSelectorField extends StatelessWidget {
  const AppSelectorField({
    required this.label,
    required this.value,
    required this.semanticLabel,
    this.onTap,
    this.isPlaceholder = false,
    super.key,
  });

  final String label;
  final String value;
  final String semanticLabel;
  final VoidCallback? onTap;
  final bool isPlaceholder;

  /// Room left beside the label, in dp at normal text, below which the value
  /// moves under the label (§7.13, T-2).
  static const double minValueWidth = 160;

  @override
  Widget build(BuildContext context) {
    if (onTap == null) return _static(context);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, constraints) {
        final labelSegment = _labelWidth(context) + 2 * AppSpacing.s16;
        final stacked =
            constraints.maxWidth.isFinite &&
            constraints.maxWidth - labelSegment < minValueWidth * scale;
        return AppPressable(
          onTap: onTap,
          semanticLabel: semanticLabel,
          expand: true,
          child: Ink(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: AppRadii.mediumAll,
              border: Border.all(color: context.appColors.border),
            ),
            child: ClipRRect(
              borderRadius: AppRadii.mediumAll,
              child: stacked ? _stacked(context) : _inline(context),
            ),
          ),
        );
      },
    );
  }

  double _labelWidth(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: context.appText.labelLarge),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  Widget _labelSegment(BuildContext context) => ColoredBox(
    color: context.appColors.primarySoft,
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s16,
        vertical: AppSpacing.s12,
      ),
      child: Text(label, style: context.appText.labelLarge),
    ),
  );

  Widget _valueText(BuildContext context) => Text(
    value,
    style: context.appText.bodyLarge.copyWith(
      color: isPlaceholder ? context.appColors.textSecondary : null,
    ),
  );

  Widget _chevron(BuildContext context) =>
      Icon(Icons.expand_more, color: context.appColors.textPrimary);

  Widget _inline(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget - 2),
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _labelSegment(context),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s12,
                vertical: AppSpacing.s12,
              ),
              child: Row(
                children: [
                  Expanded(child: _valueText(context)),
                  const SizedBox(width: AppSpacing.s8),
                  ExcludeSemantics(child: _chevron(context)),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _stacked(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _labelSegment(context),
      Padding(
        padding: const EdgeInsets.all(AppSpacing.s12),
        child: Row(
          children: [
            Expanded(child: _valueText(context)),
            const SizedBox(width: AppSpacing.s8),
            ExcludeSemantics(child: _chevron(context)),
          ],
        ),
      ),
    ],
  );

  Widget _static(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      container: true,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
        child: Row(
          children: [
            Icon(
              Icons.account_balance_outlined,
              color: context.appColors.textPrimary,
            ),
            const SizedBox(width: AppSpacing.s12),
            Expanded(child: Text(value, style: context.appText.titleMedium)),
          ],
        ),
      ),
    );
  }
}
