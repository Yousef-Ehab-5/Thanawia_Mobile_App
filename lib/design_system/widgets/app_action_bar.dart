import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/tokens/app_text_scale.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';

/// One action in an [AppActionBar].
@immutable
final class AppBarAction {
  const AppBarAction({
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.semanticLabel,
  });

  final String label;

  /// `null` disables the action (e.g. demo listings, DS-1…DS-4).
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;

  /// What screen readers say instead of [label], e.g. "Contact teacher,
  /// dimmed. Demo listing: contact is disabled." (DS-7).
  final String? semanticLabel;
}

/// The sticky action bar on profiles (design system §7.17): white, 1-dp top
/// `border`, 16/12 padding plus the bottom safe area.
///
/// - A [primary] action, optionally with a [secondary] one (e.g. "Contact
///   teacher" + "Directions"). With no action at all, only the [note] shows
///   (e.g. "Contact details for this teacher aren't available yet.").
/// - The pair sits side by side, sized to their labels (the primary takes the
///   remaining width, 12-dp gap, 12-dp button side padding), **only** on
///   screens ≥ 380 dp with text < 130% **and** when both labels fit on one
///   line. Otherwise the buttons stack full width, primary on top, so a label
///   never wraps inside a button.
/// - An optional [note] sits above the buttons, e.g. the demo note "Demo
///   listing: contact and directions are disabled." (DS-5).
///
/// Moving the bar to the end of the content when it is taller than 35% of the
/// screen (T-3) is decided by the screen, which knows the layout.
class AppActionBar extends StatelessWidget {
  const AppActionBar({this.primary, this.secondary, this.note, super.key})
    : assert(
        primary != null || (secondary == null && note != null),
        'Give a primary action, or only a note.',
      );

  final AppBarAction? primary;
  final AppBarAction? secondary;
  final String? note;

  /// Minimum screen width for side-by-side buttons.
  static const double sideBySideMinWidth = 380;

  /// Button side padding in side-by-side mode.
  static const double pairButtonPadding = AppSpacing.s12;

  static const double _gap = AppSpacing.s12;
  static const double _iconSize = 22;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final note = this.note;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.pageMargin,
            vertical: AppSpacing.s12,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (note != null) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ExcludeSemantics(
                      child: Icon(
                        Icons.info_outline,
                        size: 20,
                        color: colors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s8),
                    Expanded(
                      child: Text(note, style: context.appText.bodyMedium),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.s12),
              ],
              if (primary != null)
                LayoutBuilder(
                  builder: (context, constraints) =>
                      _buttons(context, primary!, constraints.maxWidth),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buttons(
    BuildContext context,
    AppBarAction primary,
    double availableWidth,
  ) {
    final secondary = this.secondary;
    final primaryButton = _spoken(
      primary,
      AppPrimaryButton(
        label: primary.label,
        icon: primary.icon,
        onPressed: primary.onPressed,
        loading: primary.loading,
        expand: true,
      ),
    );
    if (secondary == null) return primaryButton;

    if (_pairFits(context, primary, secondary, availableWidth)) {
      const pairPadding = ButtonStyle(
        padding: WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: pairButtonPadding),
        ),
      );
      // `merge` keeps the receiver's values, so the pair padding wins over
      // the theme's default button padding.
      return Theme(
        data: Theme.of(context).copyWith(
          filledButtonTheme: FilledButtonThemeData(
            style: pairPadding.merge(Theme.of(context).filledButtonTheme.style),
          ),
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: pairPadding.merge(
              Theme.of(context).outlinedButtonTheme.style,
            ),
          ),
        ),
        child: Row(
          children: [
            Expanded(child: primaryButton),
            const SizedBox(width: _gap),
            _spoken(
              secondary,
              AppSecondaryButton(
                label: secondary.label,
                icon: secondary.icon,
                onPressed: secondary.onPressed,
                loading: secondary.loading,
              ),
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        primaryButton,
        const SizedBox(height: _gap),
        _spoken(
          secondary,
          AppSecondaryButton(
            label: secondary.label,
            icon: secondary.icon,
            onPressed: secondary.onPressed,
            loading: secondary.loading,
            expand: true,
          ),
        ),
      ],
    );
  }

  /// The button with the action's own spoken label, when it has one.
  Widget _spoken(AppBarAction action, Widget button) {
    final label = action.semanticLabel;
    if (label == null) return button;
    return Semantics(
      label: label,
      button: true,
      enabled: action.onPressed != null,
      excludeSemantics: true,
      onTap: action.onPressed,
      child: button,
    );
  }

  /// Whether both buttons fit side by side with their labels on one line.
  bool _pairFits(
    BuildContext context,
    AppBarAction primary,
    AppBarAction secondary,
    double availableWidth,
  ) {
    final textScaler = MediaQuery.textScalerOf(context);
    if (MediaQuery.sizeOf(context).width < sideBySideMinWidth ||
        AppTextScale.isLarge(context)) {
      return false;
    }
    double buttonWidth(AppBarAction action) {
      final painter = TextPainter(
        text: TextSpan(text: action.label, style: context.appText.button),
        textDirection: Directionality.of(context),
        textScaler: textScaler,
        maxLines: 1,
      )..layout();
      final labelWidth = painter.width;
      painter.dispose();
      final icon = action.icon == null ? 0 : _iconSize + AppSpacing.s8;
      // Side padding + icon + label, plus 2 dp for the outlined border.
      return 2 * pairButtonPadding + icon + labelWidth + 2;
    }

    return buttonWidth(primary) + _gap + buttonWidth(secondary) <=
        availableWidth;
  }
}
