import 'package:flutter/material.dart';

/// A button shape that draws the 2-dp focus ring just outside the button, with
/// a gap, so it stays visible on filled and on plain buttons alike.
class AppFocusRingBorder extends RoundedRectangleBorder {
  const AppFocusRingBorder({
    required this.ring,
    super.side,
    super.borderRadius,
  });

  final Color ring;

  static const double width = 2;
  static const double gap = 2;

  @override
  AppFocusRingBorder copyWith({
    BorderSide? side,
    BorderRadiusGeometry? borderRadius,
  }) => AppFocusRingBorder(
    ring: ring,
    side: side ?? this.side,
    borderRadius: borderRadius ?? this.borderRadius,
  );

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    super.paint(canvas, rect, textDirection: textDirection);
    final outline = borderRadius
        .resolve(textDirection)
        .toRRect(rect)
        .inflate(gap + width / 2);
    canvas.drawRRect(
      outline,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = ring,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppFocusRingBorder &&
      other.ring == ring &&
      other.side == side &&
      other.borderRadius == borderRadius;

  @override
  int get hashCode => Object.hash(ring, side, borderRadius);
}
