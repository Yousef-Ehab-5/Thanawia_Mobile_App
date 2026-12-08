import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';
import 'package:thanawia/design_system/tokens/app_shadows.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_pressable.dart';

/// One destination in [AppBottomNavigation].
@immutable
final class AppBottomNavigationItem {
  const AppBottomNavigationItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  /// Icon when the tab is not selected (outlined).
  final IconData icon;

  /// Icon when the tab is selected. The approved references use the same
  /// outlined icon in blue (amendment G0-11).
  final IconData selectedIcon;

  /// Visible label and the base of the screen-reader label.
  final String label;
}

/// How [AppBottomNavigation] lays out its tabs.
enum AppBottomNavigationMode {
  /// Icon above a label (default).
  labelled,

  /// Icons only. Used when any label would not fit its tab slot at the current
  /// text size (decision G0-8).
  iconOnly,
}

/// The floating bottom navigation (design system §7.16, amendments G0-8 and
/// G0-11).
///
/// - A rounded white container with a 1-dp `border` and the shared subtle
///   shadow, inset 16 dp from the sides and 8 dp above the bottom safe area.
/// - **Floats over content:** use it as `Scaffold.bottomNavigationBar` with
///   `extendBody: true`. The Scaffold then adds the bar's full height to the
///   body's bottom padding (`MediaQuery.paddingOf(context).bottom`), and pages
///   add that padding at the end of their scrolling content, so the last item
///   can always scroll fully above the bar.
/// - Selected tab: a light-gray (`surfaceMuted`) pill behind it, icon and label
///   in `primary`, label SemiBold. Unselected: navy outlined icon and label.
///   Selection is shown by shape, color and weight, never color alone.
/// - **Adaptive:** labels are shown when every label fits on one line inside its
///   slot (slot width − 8 dp) at the current text size; otherwise all tabs show
///   icons only. Text scaling is never limited.
/// - Each tab is at least 48 × 48 dp, has its full screen-reader label in both
///   modes, shows its label in a tooltip on long-press, and shows the focus
///   ring for keyboard and switch access.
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

  /// Minimum height of the floating bar.
  static const double barHeight = 64;

  /// Space between the bar and the screen sides.
  static const double sideMargin = AppSpacing.pageMargin;

  /// Space between the bar and the bottom safe area.
  static const double bottomGap = AppSpacing.s8;

  /// Space between the bar's edge and the tabs (the selected pill's margin).
  static const double innerPadding = 6;

  /// Space kept free around a label inside its slot.
  static const double labelSlotPadding = 8;

  /// Returns [AppBottomNavigationMode.labelled] when every label fits on one
  /// line in a slot of [slotWidth] at [textScaler], otherwise
  /// [AppBottomNavigationMode.iconOnly].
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

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          sideMargin,
          0,
          sideMargin,
          bottomGap,
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            borderRadius: AppRadii.fullAll,
            boxShadow: AppShadows.subtle,
          ),
          child: Material(
            color: Theme.of(context).colorScheme.surface,
            shape: StadiumBorder(side: BorderSide(color: colors.border)),
            child: Padding(
              padding: const EdgeInsets.all(innerPadding),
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
          ),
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
    final color = selected
        ? Theme.of(context).colorScheme.primary
        : colors.textSecondary;
    final iconOnly = mode == AppBottomNavigationMode.iconOnly;

    // The tab's screen-reader node also reports keyboard focus.
    return AppFocusSemantics(
      builder: (context, hasFocus) =>
          _semantics(context, hasFocus, color, iconOnly),
    );
  }

  Widget _semantics(
    BuildContext context,
    bool hasFocus,
    Color color,
    bool iconOnly,
  ) {
    final colors = context.appColors;
    const minTabHeight =
        AppBottomNavigation.barHeight - 2 * AppBottomNavigation.innerPadding;
    return Semantics(
      container: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      focusable: true,
      focused: hasFocus,
      label: semanticLabel,
      onTap: onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: item.label,
        triggerMode: TooltipTriggerMode.longPress,
        excludeFromSemantics: true,
        child: AppFocusRing(
          radius: AppRadii.full,
          child: InkWell(
            onTap: onTap,
            customBorder: const StadiumBorder(),
            child: Ink(
              decoration: selected
                  ? BoxDecoration(
                      color: colors.primarySoft,
                      borderRadius: AppRadii.fullAll,
                    )
                  : null,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: minTabHeight),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 2,
                    vertical: AppSpacing.s4,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        selected ? item.selectedIcon : item.icon,
                        size: iconOnly ? 28 : 24,
                        color: color,
                      ),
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
        ),
      ),
    );
  }
}
