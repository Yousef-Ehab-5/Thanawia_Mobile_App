import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';

/// "Price not available" (S07 §4.7, T-4): a neutral line shown in place of a
/// price banner when an offering's price is not independently verified. A
/// dashed `borderStrong` outline, `bodyMedium` `textSecondary` text and **no
/// coin icon**, so it never looks like a price.
class AppPriceUnavailable extends StatelessWidget {
  const AppPriceUnavailable({required this.label, super.key});

  /// "Price not available".
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return CustomPaint(
      painter: _DashedOutline(color: colors.borderStrong),
      child: Container(
        constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
        padding: const EdgeInsets.all(AppSpacing.s12),
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          label,
          style: context.appText.bodyMedium.copyWith(
            color: colors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _DashedOutline extends CustomPainter {
  const _DashedOutline({required this.color});

  final Color color;

  static const double _dash = 6;
  static const double _gap = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.5),
          const Radius.circular(AppRadii.medium),
        ),
      );
    for (final PathMetric metric in outline.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + _dash), paint);
        distance += _dash + _gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedOutline oldDelegate) => oldDelegate.color != color;
}
