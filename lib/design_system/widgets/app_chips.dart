import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_pressable.dart';

/// A choice chip in the filter sheet (design system §7.6, amendment G0-10:
/// **pill-shaped**). 36 dp visible, 48-dp tap area.
///
/// - Unselected: white, 1-dp `border`, navy `labelMedium`.
/// - Selected: `primarySoft`, 1-dp `primary` border, `primary` label and a
///   leading check icon (never color alone).
/// - Disabled: `surfaceMuted`, `textDisabled`.
class AppChoiceChip extends StatelessWidget {
  const AppChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.singleChoice = false,
    super.key,
  });

  final String label;
  final bool selected;

  /// `null` disables the chip.
  final VoidCallback? onTap;

  /// True inside single-choice groups (Grade, Area, Max price), so screen
  /// readers treat the group like radio buttons.
  final bool singleChoice;

  static const double _checkSize = 18;
  static const double _checkGap = AppSpacing.s4;

  /// The room the check mark takes: kept in every state.
  static const double _checkRoom = _checkSize + _checkGap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final primary = Theme.of(context).colorScheme.primary;
    final enabled = onTap != null;
    final (Color fill, Color edge, Color text) = !enabled
        ? (colors.surfaceMuted, colors.border, colors.textDisabled)
        : selected
        ? (colors.primarySoft, primary, primary)
        : (
            Theme.of(context).colorScheme.surface,
            colors.border,
            colors.textPrimary,
          );

    return AppPressable(
      onTap: onTap,
      selected: selected,
      inMutuallyExclusiveGroup: singleChoice,
      radius: AppRadii.full,
      child: Ink(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: AppRadii.fullAll,
          border: Border.all(color: edge),
        ),
        // `Ink` adds the 1-dp border on each side: 34 + 2 = 36 dp visible.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 34),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s12,
              vertical: 7,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // The check mark's room (icon + gap) is kept in both states, so
                // choosing a chip never changes its width and nothing around it
                // moves (D-2): selected, the check sits on the left; unselected,
                // the same room is split evenly on both sides of the label.
                if (selected) ...[
                  Icon(Icons.check, size: _checkSize, color: text),
                  const SizedBox(width: _checkGap),
                ] else
                  const SizedBox(width: _checkRoom / 2),
                Flexible(
                  child: Text(
                    label,
                    style: context.appText.labelMedium.copyWith(color: text),
                  ),
                ),
                if (!selected) const SizedBox(width: _checkRoom / 2),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// An active-filter chip above results (design system §7.6): a `primarySoft`
/// pill, 32 dp visible (48-dp tap area), navy label and a trailing ×. Tapping
/// it removes the filter.
class AppActiveFilterChip extends StatelessWidget {
  const AppActiveFilterChip({
    required this.label,
    required this.removeSemanticLabel,
    required this.onRemove,
    super.key,
  });

  final String label;

  /// e.g. "Remove filter: Physics".
  final String removeSemanticLabel;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return AppPressable(
      onTap: onRemove,
      semanticLabel: removeSemanticLabel,
      radius: AppRadii.full,
      child: Ink(
        decoration: BoxDecoration(
          color: colors.primarySoft,
          borderRadius: AppRadii.fullAll,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Padding(
            padding: const EdgeInsets.only(
              left: AppSpacing.s12,
              right: AppSpacing.s8,
              top: 6,
              bottom: 6,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(label, style: context.appText.labelMedium),
                ),
                const SizedBox(width: AppSpacing.s4),
                Icon(Icons.close, size: 18, color: colors.textPrimary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The Filter button (design system §7.5, amendment G0-12: **pill-shaped**,
/// matching the Sort control next to it): `primarySoft` fill, `tune` icon and
/// a navy `labelLarge` label such as "Filter" or "Filter · 2", 40 dp visible
/// (48-dp tap area). Opens the filter sheet.
class AppFilterButton extends StatelessWidget {
  const AppFilterButton({
    required this.label,
    required this.onTap,
    this.semanticLabel,
    super.key,
  });

  /// "Filter" or "Filter · {n}".
  final String label;

  /// e.g. "Filter, 2 active" when the label shows a count.
  final String? semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final enabled = onTap != null;
    final color = enabled ? colors.textPrimary : colors.textDisabled;
    return AppPressable(
      onTap: onTap,
      semanticLabel: semanticLabel,
      radius: AppRadii.full,
      child: Ink(
        decoration: BoxDecoration(
          color: enabled ? colors.primarySoft : colors.surfaceMuted,
          borderRadius: AppRadii.fullAll,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Padding(
            padding: const EdgeInsets.only(
              left: AppSpacing.s12,
              right: AppSpacing.s16,
              top: AppSpacing.s8,
              bottom: AppSpacing.s8,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  child: Icon(Icons.tune, size: 20, color: color),
                ),
                const SizedBox(width: AppSpacing.s8),
                Flexible(
                  child: Text(
                    label,
                    style: context.appText.labelLarge.copyWith(color: color),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The Sort control (design system §7.5, amendment G0-10: **pill-shaped**):
/// white, 1-dp `border`, "Sort: Most relevant" + chevron, 40 dp visible
/// (48-dp tap area). Opens the sort sheet.
class AppSortButton extends StatelessWidget {
  const AppSortButton({
    required this.label,
    required this.semanticLabel,
    required this.onTap,
    super.key,
  });

  /// e.g. "Sort: Most relevant".
  final String label;

  /// e.g. "Sort: Most relevant. Change sort order".
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final enabled = onTap != null;
    final color = enabled ? colors.textPrimary : colors.textDisabled;
    return AppPressable(
      onTap: onTap,
      semanticLabel: semanticLabel,
      radius: AppRadii.full,
      child: Ink(
        decoration: BoxDecoration(
          color: enabled
              ? Theme.of(context).colorScheme.surface
              : colors.surfaceMuted,
          borderRadius: AppRadii.fullAll,
          border: Border.all(color: colors.border),
        ),
        // `Ink` adds the 1-dp border on each side: 38 + 2 = 40 dp visible.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 38),
          child: Padding(
            padding: const EdgeInsets.only(
              left: AppSpacing.s16,
              right: AppSpacing.s12,
              top: 7,
              bottom: 7,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    label,
                    style: context.appText.labelLarge.copyWith(color: color),
                  ),
                ),
                const SizedBox(width: AppSpacing.s4),
                Icon(Icons.expand_more, size: 20, color: color),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One option of an [AppSegmentedControl].
@immutable
final class AppSegment<T> {
  const AppSegment({required this.value, required this.label});

  final T value;
  final String label;
}

/// The Teachers / Centers switch (design system §7.4, amendment G0-10:
/// **pill-shaped** track and segments).
///
/// A `primarySoft` pill track (40 dp visible, 2-dp inner padding); the selected
/// segment is a `primary` pill with a white label, the others have navy labels.
/// Each segment has a 48-dp tap area and is announced like a tab, e.g.
/// "Teachers, tab, 1 of 2, selected".
///
/// **Wrap safety net (§11):** when any label would not fit on one line in its
/// segment at the current text size, the segments stack vertically (one per
/// line, full width) instead of breaking words.
class AppSegmentedControl<T> extends StatelessWidget {
  const AppSegmentedControl({
    required this.segments,
    required this.selected,
    required this.onChanged,
    required this.semanticLabelBuilder,
    super.key,
  }) : assert(segments.length >= 2, 'A segmented control needs 2+ options.');

  final List<AppSegment<T>> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  /// Builds the localized label, e.g. "Teachers, tab, 1 of 2". [position] is
  /// 1-based.
  final String Function(String label, int position, int count)
  semanticLabelBuilder;

  /// Space inside a segment on each side of its label.
  static const double _labelPadding = AppSpacing.s12;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) =>
          _labelsFitSideBySide(context, constraints.maxWidth)
          ? _sideBySide(context)
          : _stacked(context),
    );
  }

  bool _labelsFitSideBySide(BuildContext context, double maxWidth) {
    if (!maxWidth.isFinite) return true;
    final available = (maxWidth - 4) / segments.length - 2 * _labelPadding;
    for (final segment in segments) {
      final painter = TextPainter(
        text: TextSpan(text: segment.label, style: context.appText.labelLarge),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      if (width > available) return false;
    }
    return true;
  }

  /// One segment per line: a rounded track with full-width segment pills.
  Widget _stacked(BuildContext context) {
    final colors = context.appColors;
    final primary = Theme.of(context).colorScheme.primary;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.primarySoft,
        borderRadius: const BorderRadius.all(Radius.circular(AppSpacing.s24)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < segments.length; i++)
              _segment(
                context,
                segments[i],
                i,
                primary: primary,
                navy: colors.textPrimary,
                inset: const EdgeInsets.symmetric(vertical: 2),
              ),
          ],
        ),
      ),
    );
  }

  Widget _sideBySide(BuildContext context) {
    final colors = context.appColors;
    final primary = Theme.of(context).colorScheme.primary;
    // All segments take the tallest segment's height. The track is drawn 4 dp
    // inside the 48-dp tap row (40 dp visible), and each segment pill 2 dp
    // inside the track.
    return IntrinsicHeight(
      child: Stack(
        children: [
          Positioned.fill(
            top: 4,
            bottom: 4,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.primarySoft,
                borderRadius: AppRadii.fullAll,
              ),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < segments.length; i++)
                Expanded(
                  child: _segment(
                    context,
                    segments[i],
                    i,
                    primary: primary,
                    navy: colors.textPrimary,
                    inset: EdgeInsets.only(
                      left: i == 0 ? 2 : 0,
                      right: i == segments.length - 1 ? 2 : 0,
                      top: 6,
                      bottom: 6,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _segment(
    BuildContext context,
    AppSegment<T> segment,
    int index, {
    required Color primary,
    required Color navy,
    required EdgeInsets inset,
  }) {
    final isSelected = segment.value == selected;
    return AppPressable(
      onTap: isSelected ? () {} : () => onChanged(segment.value),
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      semanticLabel: semanticLabelBuilder(
        segment.label,
        index + 1,
        segments.length,
      ),
      radius: AppRadii.full,
      fillInset: inset,
      child: Ink(
        decoration: BoxDecoration(
          color: isSelected ? primary : Colors.transparent,
          borderRadius: AppRadii.fullAll,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 36),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: _labelPadding,
              vertical: 6,
            ),
            child: Center(
              child: Text(
                segment.label,
                textAlign: TextAlign.center,
                style: context.appText.labelLarge.copyWith(
                  color: isSelected
                      ? Theme.of(context).colorScheme.onPrimary
                      : navy,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
