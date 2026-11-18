import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';

/// The neutral placeholder shown where a teacher portrait or center cover will
/// go (design system §6, decision D6): a `neutral` fill with a centered icon in
/// `textSecondary`. Milestone 1 uses it everywhere: no photos exist yet.
///
/// It fills the space its parent gives it and is hidden from screen readers
/// (the card's label names the person or center).
class AppPhotoPlaceholder extends StatelessWidget {
  const AppPhotoPlaceholder({
    required this.icon,
    this.iconSize = 32,
    this.radius = AppRadii.medium,
    super.key,
  });

  /// `Icons.person_outline` for people, `Icons.apartment_outlined` for centers.
  final IconData icon;
  final double iconSize;

  /// Corner radius; 0 when the card clips the photo itself.
  final double radius;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: ColoredBox(
          color: colors.neutral,
          child: SizedBox.expand(
            child: Icon(icon, size: iconSize, color: colors.textSecondary),
          ),
        ),
      ),
    );
  }
}
