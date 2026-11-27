import 'package:flutter/material.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';

/// A readable column in the middle of a wide browser window (sign-in, access
/// and error states).
class CenteredPanel extends StatelessWidget {
  const CenteredPanel({required this.child, this.maxWidth = 440, super.key});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.s24),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: child,
        ),
      ),
    );
  }
}
