import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';
import 'package:thanawia/design_system/tokens/app_shadows.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_pressable.dart';

/// The reusable card surface (design system §4, §7.8–§7.11): white, 1-dp
/// `border`, radius 12 and the shared subtle shadow (amendment G0-9).
///
/// With [onTap], the whole card is one tap target with the pressed overlay, a
/// focus ring and one combined screen-reader label ([semanticLabel]), e.g.
/// "Omar Nabil, Physics, Shoubra, Cairo, EGP 200 per session. Demo listing."
class AppCard extends StatelessWidget {
  const AppCard({
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.s12),
    this.onTap,
    this.semanticLabel,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  /// Combined label for tappable cards; their contents are then not read one
  /// by one.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final shape = RoundedRectangleBorder(
      borderRadius: AppRadii.mediumAll,
      side: BorderSide(color: colors.border),
    );
    final surface = DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: AppRadii.mediumAll,
        boxShadow: AppShadows.subtle,
      ),
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: onTap == null
            ? Padding(padding: padding, child: child)
            : InkWell(
                onTap: onTap,
                // The card's own Semantics node (below) owns the tap.
                excludeFromSemantics: true,
                child: Padding(padding: padding, child: child),
              ),
      ),
    );
    if (onTap == null) return surface;
    return AppFocusSemantics(
      builder: (context, hasFocus) => Semantics(
        container: true,
        button: true,
        // Reported here only when the content is hidden behind the label;
        // otherwise the InkWell's own focus state merges into this node.
        focusable: semanticLabel != null ? true : null,
        focused: semanticLabel != null ? hasFocus : null,
        label: semanticLabel,
        onTap: onTap,
        excludeSemantics: semanticLabel != null,
        child: AppFocusRing(child: surface),
      ),
    );
  }
}

/// A section title with an optional link such as "See all" (design system
/// §7.14). When both don't fit on one line, the link wraps below the title,
/// left-aligned; the title wraps by word and is never truncated.
class AppSectionHeader extends StatelessWidget {
  const AppSectionHeader({
    required this.title,
    this.actionLabel,
    this.actionSemanticLabel,
    this.onAction,
    super.key,
  });

  final String title;

  /// e.g. "See all".
  final String? actionLabel;

  /// e.g. "See all teachers".
  final String? actionSemanticLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final heading = Semantics(
      header: true,
      child: Text(title, style: context.appText.titleLarge),
    );
    final label = actionLabel;
    if (label == null) return heading;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        heading,
        AppTextLink(
          label: label,
          semanticLabel: actionSemanticLabel,
          onPressed: onAction,
        ),
      ],
    );
  }
}
