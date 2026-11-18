import 'dart:async';

import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';

/// A spinner for short waits inside a region (design system §7.18). Content
/// screens prefer skeletons; buttons have their own loading state.
class AppLoadingIndicator extends StatelessWidget {
  const AppLoadingIndicator({required this.semanticLabel, super.key});

  /// e.g. "Loading teachers".
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      liveRegion: true,
      child: const ExcludeSemantics(
        child: Center(
          child: SizedBox.square(
            dimension: 32,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
        ),
      ),
    );
  }
}

/// Wraps skeleton content so a screen reader hears one announcement ("Loading
/// teachers") instead of nothing (design system §7.18, S04 §6.1). The
/// skeletons inside stay hidden from screen readers.
class AppLoadingRegion extends StatelessWidget {
  const AppLoadingRegion({
    required this.semanticLabel,
    required this.child,
    super.key,
  });

  final String semanticLabel;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      liveRegion: true,
      container: true,
      child: ExcludeSemantics(child: child),
    );
  }
}

/// A `neutral` placeholder block shaped like the content that is loading
/// (design system §7.18). It pulses gently, and stays still when the system's
/// reduce-motion setting is on. Hidden from screen readers: the screen
/// announces "Loading …" once for the whole region.
class AppSkeleton extends StatefulWidget {
  const AppSkeleton({
    this.width,
    this.height = 16,
    this.radius = AppRadii.small,
    super.key,
  });

  /// `null` fills the available width.
  final double? width;
  final double height;
  final double radius;

  @override
  State<AppSkeleton> createState() => _AppSkeletonState();
}

class _AppSkeletonState extends State<AppSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    lowerBound: 0.55,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse
        ..stop()
        ..value = 1;
    } else if (!_pulse.isAnimating) {
      // Runs until disposed; the returned future never completes.
      unawaited(_pulse.repeat(reverse: true));
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: FadeTransition(
        opacity: _pulse,
        child: Container(
          width: widget.width ?? double.infinity,
          height: widget.height,
          decoration: BoxDecoration(
            color: context.appColors.neutral,
            borderRadius: BorderRadius.circular(widget.radius),
            border: Border.all(color: context.appColors.border),
          ),
        ),
      ),
    );
  }
}
