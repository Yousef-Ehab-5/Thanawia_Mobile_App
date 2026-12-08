import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';

import 'package:thanawia/design_system/tokens/app_radii.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';

/// Draws the design system's focus ring (§8): 2 dp in `primary`, 2 dp outside
/// the component, when a descendant has keyboard or switch-access focus.
///
/// It never takes focus itself; it only shows where focus is.
class AppFocusRing extends StatefulWidget {
  const AppFocusRing({
    required this.child,
    this.radius = AppRadii.medium,
    super.key,
  });

  final Widget child;

  /// Corner radius of the component the ring surrounds.
  final double radius;

  /// Gap between the component and the ring, and the ring's width.
  static const double gap = 2;
  static const double width = 2;

  @override
  State<AppFocusRing> createState() => _AppFocusRingState();
}

class _AppFocusRingState extends State<AppFocusRing> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final showRing =
        _focused &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    const outset = AppFocusRing.gap + AppFocusRing.width;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (focused) => setState(() => _focused = focused),
      // `passthrough` gives the child exactly the constraints the ring gets,
      // so wrapping a control never changes its size (e.g. a tab or card that
      // must fill its slot).
      child: Stack(
        fit: StackFit.passthrough,
        clipBehavior: Clip.none,
        children: [
          widget.child,
          if (showRing)
            Positioned(
              left: -outset,
              top: -outset,
              right: -outset,
              bottom: -outset,
              child: IgnorePointer(
                child: DecoratedBox(
                  key: const ValueKey('app-focus-ring'),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: context.appColors.focus,
                      width: AppFocusRing.width,
                    ),
                    borderRadius: BorderRadius.all(
                      Radius.circular(widget.radius + outset),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Builds a control's screen-reader node with its keyboard-focus state.
///
/// Controls that merge their content into one labelled node (and hide the
/// inner widgets from screen readers) would otherwise never report "focused".
/// This listens to focus anywhere inside [builder]'s subtree and passes it in,
/// so the control can set `Semantics(focusable: true, focused: hasFocus)` on
/// its own node.
class AppFocusSemantics extends StatelessWidget {
  const AppFocusSemantics({required this.builder, super.key});

  final Widget Function(BuildContext context, bool hasFocus) builder;

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      child: Builder(
        builder: (context) => builder(context, Focus.of(context).hasFocus),
      ),
    );
  }
}

/// A tappable area for compact design-system controls (chips, segments, sort
/// control, tiles). It gives every control the same behavior:
///
/// - a **48 × 48 dp minimum tap area**, even when the visible control is
///   smaller (e.g. a 36-dp chip); taps just outside the visible shape count;
/// - the **pressed** overlay (6% navy) inside the visible shape (§8);
/// - the **focus ring** for keyboard and switch access;
/// - **disabled** when [onTap] is `null` (announced as dimmed);
/// - one screen-reader node: a button with [semanticLabel] (or the visible
///   text), plus the [selected] state when given.
class AppPressable extends StatelessWidget {
  const AppPressable({
    required this.child,
    required this.onTap,
    this.semanticLabel,
    this.selected,
    this.checked,
    this.inMutuallyExclusiveGroup = false,
    this.radius = AppRadii.medium,
    this.expand = false,
    this.fillInset,
    super.key,
  });

  /// The visible control.
  final Widget child;
  final VoidCallback? onTap;

  /// Replaces the visible text for screen readers, e.g. "Remove filter:
  /// Physics" for a chip that only shows "Physics ×".
  final String? semanticLabel;

  /// `null` when the control has no selected state.
  final bool? selected;

  /// For radio-like options in sheets ("checked" / "not checked"); `null` when
  /// the control has no checked state.
  final bool? checked;

  /// True for single-choice groups (segments, radio-like options).
  final bool inMutuallyExclusiveGroup;

  /// Corner radius of the visible shape (for the overlay and focus ring).
  final double radius;

  /// Stretch the control to the available width instead of sizing to [child].
  final bool expand;

  /// When set, the visible control fills the whole tap area minus this inset
  /// (in both directions), so controls in a row can share the tallest height.
  /// Used by the segmented control.
  final EdgeInsets? fillInset;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(radius)),
    );
    final visible = AppFocusRing(
      radius: radius,
      child: Material(
        type: MaterialType.transparency,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        // The outer Semantics node owns the tap action, so the visible text
        // merges into one labelled, 48-dp node for screen readers.
        child: InkWell(
          onTap: onTap,
          customBorder: shape,
          excludeFromSemantics: true,
          child: child,
        ),
      ),
    );
    return AppFocusSemantics(
      builder: (context, hasFocus) => Semantics(
        container: true,
        button: true,
        enabled: onTap != null,
        selected: selected,
        checked: checked,
        inMutuallyExclusiveGroup: inMutuallyExclusiveGroup,
        // When the content is hidden behind [semanticLabel], this node reports
        // keyboard focus itself; otherwise the inner InkWell's focus state
        // merges into it (setting both would split the node).
        focusable: semanticLabel != null && onTap != null ? true : null,
        focused: semanticLabel != null ? hasFocus : null,
        label: semanticLabel,
        onTap: onTap,
        excludeSemantics: semanticLabel != null,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: onTap,
          excludeFromSemantics: true,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: switch ((fillInset, expand)) {
              (final EdgeInsets inset, _) => Padding(
                padding: inset,
                child: visible,
              ),
              // Fills a bounded width; sizes to the content in a horizontal
              // scroll view (unbounded width), instead of failing.
              (null, true) => LayoutBuilder(
                builder: (context, constraints) => constraints.hasBoundedWidth
                    ? Align(
                        heightFactor: 1,
                        child: SizedBox(width: double.infinity, child: visible),
                      )
                    : Align(widthFactor: 1, heightFactor: 1, child: visible),
              ),
              (null, false) => Align(
                widthFactor: 1,
                heightFactor: 1,
                child: visible,
              ),
            },
          ),
        ),
      ),
    );
  }
}
