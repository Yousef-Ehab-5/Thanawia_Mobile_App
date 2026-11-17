import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';

/// One destination in [AppBottomNavigation].
@immutable
final class AppBottomNavigationItem {
  const AppBottomNavigationItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  /// Outlined icon, shown when the tab is not selected.
  final IconData icon;

  /// Filled icon, shown when the tab is selected.
  final IconData selectedIcon;

  /// Visible label and the base of the screen-reader label.
  final String label;
}

/// How [AppBottomNavigation] lays out its tabs.
enum AppBottomNavigationMode {
  /// Icon above a label (default).
  labelled,

  /// Icons only, with a pill behind the selected icon. Used when any label would not
  /// fit its tab slot at the current text size (decision G0-8).
  iconOnly,
}

/// The docked bottom navigation bar (design system §7.16, decision G0-8).
///
/// - White, full width, 1-dp top border, 64 dp tall plus the bottom safe area.
///   Used as `Scaffold.bottomNavigationBar`, so it never covers screen content.
/// - Selected tab: filled icon and label in `primary`, label SemiBold.
///   Unselected: outlined icon and label in `textSecondary`.
/// - **Adaptive:** labels are shown when every label fits on one line inside its slot
///   (slot width − 8 dp) at the current text size; otherwise all tabs switch to
///   icons only, with a `primarySoft` pill behind the selected icon. Text scaling is
///   never limited.
/// - Each tab is at least 48 × 48 dp, has its full screen-reader label in both modes,
///   and shows its label in a tooltip on long-press.
class AppBottomNavigation extends StatelessWidget {
  const AppBottomNavigation({
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    required this.semanticLabelBuilder,
    super.key,
  }) : assert(items.length >= 2, 'A navigation bar needs at least two tabs.');

  final List<AppBottomNavigationItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// Builds the localized screen-reader label, e.g. "Explore, tab, 2 of 4".
  /// [position] is 1-based.
  final String Function(String label, int position, int count)
  semanticLabelBuilder;

  /// Minimum bar height above the safe area.
  static const double barHeight = 64;

  /// Space kept free around a label inside its slot.
  static const double labelSlotPadding = 8;

  /// Returns [AppBottomNavigationMode.labelled] when every label fits on one line in a
  /// slot of [slotWidth] at [textScaler], otherwise [AppBottomNavigationMode.iconOnly].
  static AppBottomNavigationMode resolveMode({
    required List<String> labels,
    required TextStyle labelStyle,
    required TextScaler textScaler,
    required TextDirection textDirection,
    required double slotWidth,
  }) {
    final available = slotWidth - labelSlotPadding;
    for (final label in labels) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: labelStyle),
        textDirection: textDirection,
        textScaler: textScaler,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      if (width > available) {
        return AppBottomNavigationMode.iconOnly;
      }
    }
    return AppBottomNavigationMode.labelled;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    // Measure with the selected (SemiBold) style, the widest a label can be.
    final labelStyle = context.appText.caption.copyWith(
      fontWeight: FontWeight.w600,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final mode = resolveMode(
              labels: [for (final item in items) item.label],
              labelStyle: labelStyle,
              textScaler: MediaQuery.textScalerOf(context),
              textDirection: Directionality.of(context),
              slotWidth: constraints.maxWidth / items.length,
            );
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < items.length; i++)
                  Expanded(
                    child: _AppBottomNavigationTab(
                      item: items[i],
                      selected: i == selectedIndex,
                      mode: mode,
                      semanticLabel: semanticLabelBuilder(
                        items[i].label,
                        i + 1,
                        items.length,
                      ),
                      onTap: () => onSelected(i),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _AppBottomNavigationTab extends StatelessWidget {
  const _AppBottomNavigationTab({
    required this.item,
    required this.selected,
    required this.mode,
    required this.semanticLabel,
    required this.onTap,
  });

  final AppBottomNavigationItem item;
  final bool selected;
  final AppBottomNavigationMode mode;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final primary = Theme.of(context).colorScheme.primary;
    final color = selected ? primary : colors.textSecondary;
    final iconOnly = mode == AppBottomNavigationMode.iconOnly;

    final indicator = Container(
      width: 56,
      height: 32,
      alignment: Alignment.center,
      decoration: iconOnly && selected
          ? BoxDecoration(
              color: colors.primarySoft,
              borderRadius: AppRadii.fullAll,
            )
          : null,
      child: Icon(
        selected ? item.selectedIcon : item.icon,
        size: iconOnly ? 28 : 24,
        color: color,
      ),
    );

    return Semantics(
      container: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: semanticLabel,
      onTap: onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: item.label,
        triggerMode: TooltipTriggerMode.longPress,
        excludeFromSemantics: true,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppBottomNavigation.barHeight,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  indicator,
                  if (!iconOnly) ...[
                    const SizedBox(height: 2),
                    Text(
                      item.label,
                      maxLines: 1,
                      textAlign: TextAlign.center,
                      style: context.appText.caption.copyWith(
                        color: color,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
