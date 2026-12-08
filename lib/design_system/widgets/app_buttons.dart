import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_pressable.dart';

// Buttons (design system §7.1). Colors, sizes and pressed/disabled states come
// from the theme (app_theme.dart); these widgets add the loading state, the
// focus ring, full-width layout and label wrapping at large text sizes.

/// The main action on a screen, e.g. "Contact teacher". Filled `primary`.
class AppPrimaryButton extends StatelessWidget {
  const AppPrimaryButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = false,
    this.destructive = false,
    super.key,
  });

  final String label;

  /// `null` disables the button (`surfaceMuted` + `textDisabled`).
  final VoidCallback? onPressed;
  final IconData? icon;

  /// Shows a spinner in place of the label, keeps the width and blocks taps.
  final bool loading;

  /// Fill the available width (sticky action bars, forms).
  final bool expand;

  /// An action that cannot be undone (delete the account, cancel a booking):
  /// filled `error` (#DC2626, white text 4.8:1), as design system D10 says.
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final fill = destructive ? colors.error : colors.primary;
    final onFill = destructive ? colors.onError : colors.onPrimary;
    return _ButtonFrame(
      expand: expand,
      child: FilledButton(
        onPressed: loading ? null : onPressed,
        style: loading
            ? FilledButton.styleFrom(
                disabledBackgroundColor: fill,
                disabledForegroundColor: onFill,
              )
            : destructive
            ? FilledButton.styleFrom(
                backgroundColor: fill,
                foregroundColor: onFill,
              )
            : null,
        child: _ButtonContent(
          label: label,
          icon: icon,
          loading: loading,
          spinnerColor: onFill,
        ),
      ),
    );
  }
}

/// An alternative action next to a primary one, e.g. "Directions". White with
/// a 1.5-dp `primary` outline.
class AppSecondaryButton extends StatelessWidget {
  const AppSecondaryButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return _ButtonFrame(
      expand: expand,
      child: OutlinedButton(
        onPressed: loading ? null : onPressed,
        style: loading
            ? OutlinedButton.styleFrom(
                disabledForegroundColor: primary,
                side: BorderSide(color: primary, width: 1.5),
              )
            : null,
        child: _ButtonContent(
          label: label,
          icon: icon,
          loading: loading,
          spinnerColor: primary,
        ),
      ),
    );
  }
}

/// A light action such as "Filter" or "Try again" in a state card: 40 dp tall
/// (48-dp tap area), `primarySoft` fill, navy label.
class AppTonalButton extends StatelessWidget {
  const AppTonalButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.semanticLabel,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  /// e.g. "Filter, 3 active" when the label reads "Filter · 3".
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final button = FilledButton(
      onPressed: onPressed,
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(48, 40)),
        tapTargetSize: MaterialTapTargetSize.padded,
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: AppSpacing.s16),
        ),
        textStyle: WidgetStatePropertyAll(context.appText.labelLarge),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? colors.surfaceMuted
              : states.contains(WidgetState.pressed)
              ? Color.alphaBlend(colors.pressedOverlay, colors.primarySoft)
              : colors.primarySoft,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? colors.textDisabled
              : colors.textPrimary,
        ),
        iconColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? colors.textDisabled
              : colors.textPrimary,
        ),
        iconSize: const WidgetStatePropertyAll(20),
      ),
      child: _ButtonContent(
        label: label,
        icon: icon,
        loading: false,
        spinnerColor: colors.textPrimary,
      ),
    );
    return AppFocusRing(
      child: semanticLabel == null
          ? button
          : Semantics(
              // Its own node, so a screen reader stops on the link instead of
              // reading it together with the heading beside it.
              container: true,
              label: semanticLabel,
              excludeSemantics: true,
              button: true,
              enabled: onPressed != null,
              onTap: onPressed,
              child: button,
            ),
    );
  }
}

/// A text link such as "See all" or "Forgot password?" (`primary`, 48-dp tap
/// area).
class AppTextLink extends StatelessWidget {
  const AppTextLink({
    required this.label,
    required this.onPressed,
    this.semanticLabel,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;

  /// e.g. "See all teachers" for a link that reads "See all".
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final link = TextButton(onPressed: onPressed, child: Text(label));
    return AppFocusRing(
      child: semanticLabel == null
          ? link
          : Semantics(
              label: semanticLabel,
              excludeSemantics: true,
              button: true,
              enabled: onPressed != null,
              onTap: onPressed,
              child: link,
            ),
    );
  }
}

/// An icon-only button (back, clear, close): 48 × 48 dp, with a required
/// screen-reader label that is also shown as a tooltip on long-press.
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    this.color,
    super.key,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onPressed;

  /// Defaults to navy.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return AppFocusRing(
      radius: AppRadii.full,
      child: IconButton(
        icon: Icon(icon),
        color: color,
        tooltip: semanticLabel,
        onPressed: onPressed,
      ),
    );
  }
}

/// Full width or sized to the label, plus the focus ring.
class _ButtonFrame extends StatelessWidget {
  const _ButtonFrame({required this.expand, required this.child});

  final bool expand;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AppFocusRing(
      child: expand ? SizedBox(width: double.infinity, child: child) : child,
    );
  }
}

/// Icon + label; the label wraps instead of overflowing at large text. While
/// loading, the label keeps its space (and stays readable by screen readers)
/// and a spinner is drawn over it.
class _ButtonContent extends StatelessWidget {
  const _ButtonContent({
    required this.label,
    required this.icon,
    required this.loading,
    required this.spinnerColor,
  });

  final String label;
  final IconData? icon;
  final bool loading;
  final Color spinnerColor;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon),
            const SizedBox(width: AppSpacing.s8),
          ],
          Flexible(child: Text(label, textAlign: TextAlign.center)),
        ],
      ),
    );
    if (!loading) return content;
    return Stack(
      alignment: Alignment.center,
      children: [
        Visibility(
          visible: false,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          maintainSemantics: true,
          child: content,
        ),
        SizedBox.square(
          dimension: 20,
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            color: spinnerColor,
          ),
        ),
      ],
    );
  }
}
