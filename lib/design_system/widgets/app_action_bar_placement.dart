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
///
/// **Snackbars (D-1):** pass an [anchor] and show messages with
/// [showAppSnackBar] so they float above the bar wherever it is, never over
/// Continue, Save changes, Contact or Directions. Opening a screen with a bar
/// also clears a snackbar left by the previous screen, so that a stale message
/// cannot cover the new bar.
class AppActionBarPlacement extends StatefulWidget {
  const AppActionBarPlacement({
    required this.bar,
    required this.contentBuilder,
    this.anchor,
    super.key,
  });

  /// The action bar, or `null` when there is nothing to show.
  final Widget? bar;
  final Widget Function(BuildContext context, Widget? barAtEnd) contentBuilder;

  /// Lets [showAppSnackBar] find the bar. Owned by the screen's `State`.
  final ActionBarAnchor? anchor;

  /// The largest share of the screen a fixed bar may take.
  static const double maxShare = 0.35;

  @override
  State<AppActionBarPlacement> createState() => _AppActionBarPlacementState();
}

class _AppActionBarPlacementState extends State<AppActionBarPlacement> {
  double _barHeight = 0;
  ActionBarAnchor? _anchor;

  @override
  void initState() {
    super.initState();
    _anchor = widget.anchor;
    // A message from the screen we came from must not sit over this bar.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
    });
  }

  @override
  void didUpdateWidget(AppActionBarPlacement oldWidget) {
    super.didUpdateWidget(oldWidget);
    _anchor = widget.anchor;
  }

  @override
  void dispose() {
    // A message that was about this screen's bar goes with the screen.
    _anchor?._dismissOwned();
    super.dispose();
  }

  void _onBarSize(Size size) {
    if ((size.height - _barHeight).abs() < 0.5 || !mounted) return;
    setState(() => _barHeight = size.height);
  }

  @override
  Widget build(BuildContext context) {
    final bar = widget.bar;
    final anchor = widget.anchor;
    final measured = bar == null
        ? null
        : KeyedSubtree(
            key: anchor?._barKey,
            child: _MeasuredSize(onSize: _onBarSize, child: bar),
          );
    final atEnd =
        measured != null &&
        _barHeight >
            AppActionBarPlacement.maxShare * MediaQuery.sizeOf(context).height;
    return Column(
      key: anchor?._placementKey,
      children: [
        Expanded(
          child: widget.contentBuilder(context, atEnd ? measured : null),
        ),
        if (measured != null && !atEnd) measured,
      ],
    );
  }
}

/// Where a screen's action bar is right now, for [showAppSnackBar]. Created and
/// disposed by the screen's `State`; passed to [AppActionBarPlacement].
///
/// The geometry is read from the laid-out widgets when a message is shown, so it
/// follows the real bar: fixed or at the end of the content, any text size, any
/// safe area, with or without the keyboard.
class ActionBarAnchor {
  final GlobalKey _placementKey = GlobalKey(debugLabel: 'action bar placement');
  final GlobalKey _barKey = GlobalKey(debugLabel: 'action bar');
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? _owned;

  /// The most room a message may take above the bar. When the bar is so high on
  /// the screen that less than this is left above it, the message stays at the
  /// bottom, where it cannot cover the bar.
  static const double _minRoomAbove = 120;

  Rect? _globalRect(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  /// How far above the bottom of the screen's body a message must sit to clear
  /// the bar: `0` when there is no bar on screen.
  double get clearance {
    final placement = _globalRect(_placementKey);
    final bar = _globalRect(_barKey);
    if (placement == null || bar == null) return 0;
    final visible = bar.bottom > placement.top && bar.top < placement.bottom;
    if (!visible) return 0;
    if (bar.top - placement.top < _minRoomAbove) return 0;
    return placement.bottom - bar.top;
  }

  void _dismissOwned() {
    final owned = _owned;
    _owned = null;
    if (owned == null) return;
    // Not during the unmount that is calling this.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        owned.close();
      } on Object {
        // Already gone.
      }
    });
  }
}

/// Shows [message] as the screen's one transient message (D-1).
///
/// - The previous snackbar is replaced, not queued, so a repeated action never
///   stacks messages.
/// - With an [above] anchor the message floats **above the action bar** and is
///   dismissed when the screen leaves, so it never covers the bar's buttons. A
///   student can retry at once.
/// - Without an anchor it is the plain floating snackbar of the theme, for
///   messages that belong to the screen that follows (for example "Study
///   preferences updated").
///
/// Screen readers still announce it: it is an ordinary `SnackBar`.
void showAppSnackBar(
  ScaffoldMessengerState messenger,
  String message, {
  ActionBarAnchor? above,
}) {
  messenger.clearSnackBars();
  final clearance = above?.clearance ?? 0;
  final controller = messenger.showSnackBar(
    SnackBar(
      content: Text(message),
      margin: clearance > 0
          ? EdgeInsets.fromLTRB(15, 5, 15, 10 + clearance)
          : null,
    ),
  );
  if (above != null) above._owned = controller;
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
    WidgetsBinding.instance.addPostFrameCallback(_report);
    return widget.child;
  }

  void _report(Duration _) {
    if (!mounted) return;
    final box = context.findRenderObject();
    if (box is RenderBox && box.hasSize) {
      widget.onSize(box.size);
    } else {
      // The first frame of a cold start can end before layout (reading the
      // size then throws): measure after the next frame.
      WidgetsBinding.instance.addPostFrameCallback(_report);
    }
  }
}
