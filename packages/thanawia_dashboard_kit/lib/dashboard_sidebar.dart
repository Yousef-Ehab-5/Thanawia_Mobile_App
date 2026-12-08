import 'package:flutter/material.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_pressable.dart';
import 'package:thanawia_brand/thanawia_brand.dart';

import 'package:thanawia_dashboard_kit/brand_mark.dart';

/// One section in the sidebar.
@immutable
class SidebarDestination {
  const SidebarDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    this.badge = 0,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;

  /// How many things wait there; 0 shows nothing.
  final int badge;
}

/// The shell of the three dashboards: a Deep sidebar with the dark logo, the
/// role beneath it and the app's own sections. [collapsed] keeps the dark
/// symbol and icons, with the section names as tooltips.
///
/// It scrolls on short windows, and every section is reachable by keyboard with
/// a visible focus ring.
class DashboardSidebar extends StatelessWidget {
  const DashboardSidebar({
    required this.roleName,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    this.collapsed = false,
    this.width = 248,
    super.key,
  });

  /// "Admin Dashboard", "Center Dashboard" or "Teacher Dashboard".
  final String roleName;
  final List<SidebarDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool collapsed;

  /// Width when not collapsed.
  final double width;

  static const double collapsedWidth = 80;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AppTheme.dark(),
      child: Builder(
        builder: (context) => Material(
          color: context.appColors.surface,
          child: SizedBox(
            width: collapsed ? collapsedWidth : width,
            height: double.infinity,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.s12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.s8,
                      AppSpacing.s12,
                      AppSpacing.s8,
                      AppSpacing.s24,
                    ),
                    child: collapsed
                        ? Center(
                            child: ThanawiaLogo.symbol(
                              width: 40,
                              semanticLabel: 'Thanawia, $roleName',
                            ),
                          )
                        : BrandMark(subtitle: roleName),
                  ),
                  for (final (index, destination) in destinations.indexed)
                    _SidebarItem(
                      destination: destination,
                      selected: index == selectedIndex,
                      collapsed: collapsed,
                      onTap: () => onSelected(index),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.destination,
    required this.selected,
    required this.collapsed,
    required this.onTap,
  });

  final SidebarDestination destination;
  final bool selected;
  final bool collapsed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final color = selected ? colors.onPrimarySoft : colors.textSecondary;
    final glyph = Icon(
      selected ? destination.selectedIcon : destination.icon,
      color: color,
      size: 22,
    );
    final icon = destination.badge == 0
        ? glyph
        : Badge(label: Text('${destination.badge}'), child: glyph);
    final item = Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: selected ? colors.primarySoft : Colors.transparent,
        borderRadius: AppRadii.mediumAll,
        child: AppFocusRing(
          radius: AppRadii.medium,
          child: InkWell(
            borderRadius: AppRadii.mediumAll,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSpacing.minTouchTarget,
              ),
              child: collapsed
                  ? Center(child: icon)
                  : Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.s12,
                        vertical: AppSpacing.s8,
                      ),
                      child: Row(
                        children: [
                          icon,
                          const SizedBox(width: AppSpacing.s12),
                          Expanded(
                            child: Text(
                              destination.label,
                              style: context.appText.labelMedium.copyWith(
                                color: color,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      // Without visible text, the name is only in the label and the tooltip.
      label: collapsed ? destination.label : null,
      child: collapsed
          ? Tooltip(
              message: destination.label,
              excludeFromSemantics: true,
              child: item,
            )
          : item,
    );
  }
}
