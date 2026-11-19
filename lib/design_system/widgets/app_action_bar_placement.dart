import 'package:flutter/material.dart';

/// Where a profile's action bar sits (S07 §4.9, S08 §4.7, T-3): fixed at the
/// bottom, unless it would take more than 35% of the screen height (200% text
/// on a small phone), in which case it moves to the **end of the content** so
/// the profile stays readable.
///
/// The bar's height is measured after layout, so the bar is fixed for one frame
/// before it moves. It is laid out at the same width wherever it sits, so the
/// measured height does not change when it moves and the placement is stable.
///
/// [contentBuilder] builds the scrolling content; it receives the bar when the
/// bar has to end the content (put it last, full width), or `null` when the bar
/// is fixed.
class AppActionBarPlacement extends StatefulWidget {
  const AppActionBarPlacement({
    required this.bar,
    required this.contentBuilder,
    super.key,
  });

  /// The action bar, or `null` when there is nothing to show.
  final Widget? bar;
  final Widget Function(BuildContext context, Widget? barAtEnd) contentBuilder;

  /// The largest share of the screen a fixed bar may take.
  static const double maxShare = 0.35;

  @override
  State<AppActionBarPlacement> createState() => _AppActionBarPlacementState();
}

class _AppActionBarPlacementState extends State<AppActionBarPlacement> {
  double _barHeight = 0;

  void _onBarSize(Size size) {
    if ((size.height - _barHeight).abs() < 0.5 || !mounted) return;
    setState(() => _barHeight = size.height);
  }

  @override
  Widget build(BuildContext context) {
    final bar = widget.bar;
    final measured = bar == null
        ? null
        : _MeasuredSize(onSize: _onBarSize, child: bar);
    final atEnd =
        measured != null &&
        _barHeight >
            AppActionBarPlacement.maxShare * MediaQuery.sizeOf(context).height;
    return Column(
      children: [
        Expanded(
          child: widget.contentBuilder(context, atEnd ? measured : null),
        ),
        if (measured != null && !atEnd) measured,
      ],
    );
  }
}

/// Reports its child's size after layout.
class _MeasuredSize extends StatefulWidget {
  const _MeasuredSize({required this.onSize, required this.child});

  final ValueChanged<Size> onSize;
  final Widget child;

  @override
  State<_MeasuredSize> createState() => _MeasuredSizeState();
}

class _MeasuredSizeState extends State<_MeasuredSize> {
  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final size = context.size;
      if (size != null) widget.onSize(size);
    });
    return widget.child;
  }
}
