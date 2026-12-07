import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_pressable.dart';

/// Which icon a subject uses (design system §5). ViewModels pass the subject's
/// icon key; the design system never sees subject records. A subject whose key
/// is missing or unknown gets the neutral [other] icon, so a new subject in the
/// data never needs a change to a screen.
enum AppSubjectGlyph {
  physics('atom'),
  chemistry('flask'),
  math('calculator'),
  english('book'),
  arabic('quill'),
  biology('microscope'),
  history('history'),
  geography('globe'),
  language('language'),
  thought('idea'),
  statistics('chart'),
  naturalScience('science'),
  computing('computer'),
  economics('economics'),
  art('palette'),
  other(null);

  const AppSubjectGlyph(this.key);

  /// The icon key stored with the subject, or `null` for [other].
  final String? key;

  static AppSubjectGlyph fromKey(String? key) {
    for (final glyph in values) {
      if (glyph.key != null && glyph.key == key) return glyph;
    }
    return other;
  }
}

/// The icon for a subject. Physics uses the custom [AtomIcon] (G0-6); the
/// others use built-in outlined icons. Decorative: hidden from screen readers,
/// because a text label is always next to it.
class AppSubjectIcon extends StatelessWidget {
  const AppSubjectIcon(this.glyph, {this.size = 24, this.color, super.key});

  final AppSubjectGlyph glyph;
  final double size;

  /// Defaults to the surrounding icon color.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final iconColor = color ?? IconTheme.of(context).color!;
    return ExcludeSemantics(
      child: switch (glyph) {
        AppSubjectGlyph.physics => AtomIcon(size: size, color: iconColor),
        AppSubjectGlyph.chemistry => Icon(
          Icons.science_outlined,
          size: size,
          color: iconColor,
        ),
        AppSubjectGlyph.math => Icon(
          Icons.calculate_outlined,
          size: size,
          color: iconColor,
        ),
        AppSubjectGlyph.english => Icon(
          Icons.menu_book_outlined,
          size: size,
          color: iconColor,
        ),
        AppSubjectGlyph.arabic => Icon(
          Icons.history_edu_outlined,
          size: size,
          color: iconColor,
        ),
        AppSubjectGlyph.biology => Icon(
          Icons.biotech_outlined,
          size: size,
          color: iconColor,
        ),
        AppSubjectGlyph.history => Icon(
          Icons.account_balance_outlined,
          size: size,
          color: iconColor,
        ),
        AppSubjectGlyph.geography => Icon(
          Icons.public,
          size: size,
          color: iconColor,
        ),
        AppSubjectGlyph.language => Icon(
          Icons.translate,
          size: size,
          color: iconColor,
        ),
        AppSubjectGlyph.thought => Icon(
          Icons.psychology_outlined,
          size: size,
          color: iconColor,
        ),
        AppSubjectGlyph.statistics => Icon(
          Icons.bar_chart_outlined,
          size: size,
          color: iconColor,
        ),
        AppSubjectGlyph.naturalScience => Icon(
          Icons.eco_outlined,
          size: size,
          color: iconColor,
        ),
        AppSubjectGlyph.computing => Icon(
          Icons.computer_outlined,
          size: size,
          color: iconColor,
        ),
        AppSubjectGlyph.economics => Icon(
          Icons.payments_outlined,
          size: size,
          color: iconColor,
        ),
        AppSubjectGlyph.art => Icon(
          Icons.palette_outlined,
          size: size,
          color: iconColor,
        ),
        AppSubjectGlyph.other => Icon(
          Icons.school_outlined,
          size: size,
          color: iconColor,
        ),
      },
    );
  }
}

/// The outlined atom drawn in code (design system §5, G0-6): on a 24-unit
/// grid, three 20 × 8 orbit ellipses at 0°, 60° and 120° with a 1.8-unit
/// stroke, and a filled 3.8-unit nucleus. No package, no asset.
class AtomIcon extends StatelessWidget {
  const AtomIcon({required this.size, required this.color, super.key});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _AtomPainter(color)),
    );
  }
}

class _AtomPainter extends CustomPainter {
  const _AtomPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.shortestSide / 24;
    final center = size.center(Offset.zero);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8 * unit;
    final orbit = Rect.fromCenter(
      center: Offset.zero,
      width: 20 * unit,
      height: 8 * unit,
    );
    for (final degrees in const [0, 60, 120]) {
      canvas
        ..save()
        ..translate(center.dx, center.dy)
        ..rotate(degrees * math.pi / 180)
        ..drawOval(orbit, stroke)
        ..restore();
    }
    canvas.drawCircle(center, 1.9 * unit, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_AtomPainter oldDelegate) => oldDelegate.color != color;
}

/// A subject shortcut tile on Home (design system §7.7): 80 dp tall,
/// `primarySoft`, radius 12, a 28-dp `primary` icon above a navy
/// `labelMedium` label, at least 84 dp wide. It grows with the label and never
/// clips it.
class AppSubjectTile extends StatelessWidget {
  const AppSubjectTile({
    required this.glyph,
    required this.label,
    required this.onTap,
    this.secondaryLabel,
    super.key,
  });

  /// A second line under the label (the Arabic name in the subject grid).
  final String? secondaryLabel;

  /// Side padding (8 dp). Tiles are at least 84 dp wide and grow to fit their
  /// label, so a label is never broken mid-word.
  static const double sidePadding = AppSpacing.s8;

  final AppSubjectGlyph glyph;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return AppPressable(
      onTap: onTap,
      expand: true,
      child: Ink(
        decoration: BoxDecoration(
          color: colors.primarySoft,
          borderRadius: AppRadii.mediumAll,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 80, minWidth: 84),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: sidePadding,
              vertical: AppSpacing.s12,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AppSubjectIcon(
                  glyph,
                  size: 28,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: AppSpacing.s8),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: context.appText.labelMedium,
                ),
                if (secondaryLabel != null)
                  Text(
                    secondaryLabel!,
                    textAlign: TextAlign.center,
                    style: context.appText.caption.copyWith(
                      color: colors.textSecondary,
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
