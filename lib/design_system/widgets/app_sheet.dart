import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/tokens/app_text_scale.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_pressable.dart';

/// Opens a design-system modal bottom sheet (filter, sort, location and branch
/// sheets): drag handle, title, close button, scrollable body and an optional
/// fixed footer. Radius 16 top corners and the `scrim` come from the theme.
///
/// - Height: at most the screen height − 56 dp; at text ≥ 130% it opens full
///   height, just below the status bar (S05 §4.7). A short list opens that
///   tall only with [fillHeightAtLargeText] (the location and branch sheets,
///   S07 §8): otherwise the sheet is as tall as its content.
/// - Close, a scrim tap, Android back or a swipe down dismiss it.
/// - It is announced as a dialog, and focus returns to the opener on close.
Future<T?> showAppModalSheet<T>({
  required BuildContext context,
  required String title,
  required String closeLabel,
  required WidgetBuilder bodyBuilder,
  WidgetBuilder? footerBuilder,
  bool fillHeightAtLargeText = false,
  bool fillHeight = false,
}) {
  final media = MediaQuery.of(context);
  final largeText = AppTextScale.isLarge(context);
  // A text field keeps input focus when a button opens the sheet, and the
  // sheet would give it back on close, reopening the keyboard over the form
  // (found on the emulator in sign-up). Let go of it first; screen-reader focus
  // still returns to the opener.
  FocusManager.instance.primaryFocus?.unfocus();
  return showModalBottomSheet<T>(
    context: context,
    // Above the tab shell, so the floating bottom navigation (G0-11) never
    // covers the sheet's last rows or takes their taps.
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: BoxConstraints(
      maxHeight: largeText
          ? double.infinity
          : media.size.height - AppSheet.topGap,
    ),
    builder: (context) => AppSheet(
      title: title,
      closeLabel: closeLabel,
      body: bodyBuilder(context),
      footer: footerBuilder?.call(context),
      fillHeight: fillHeight || (fillHeightAtLargeText && largeText),
    ),
  );
}

/// The content of a design-system sheet; see [showAppModalSheet].
class AppSheet extends StatelessWidget {
  const AppSheet({
    required this.title,
    required this.closeLabel,
    required this.body,
    this.footer,
    this.fillHeight = false,
    super.key,
  });

  /// Space kept above the sheet on normal text sizes.
  static const double topGap = 56;

  final String title;

  /// e.g. "Close filters".
  final String closeLabel;
  final Widget body;

  /// Fixed at the bottom, e.g. "Reset" + "Show 3 teachers".
  final Widget? footer;

  /// Take all the height the sheet is given, instead of only what the content
  /// needs (large text).
  final bool fillHeight;

  @override
  Widget build(BuildContext context) {
    final footer = this.footer;
    return Column(
      mainAxisSize: fillHeight ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            left: AppSpacing.pageMargin,
            right: AppSpacing.s4,
          ),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(title, style: context.appText.titleLarge),
                ),
              ),
              AppIconButton(
                icon: Icons.close,
                semanticLabel: closeLabel,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ],
          ),
        ),
        Flexible(
          fit: fillHeight ? FlexFit.tight : FlexFit.loose,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.pageMargin,
              AppSpacing.s8,
              AppSpacing.pageMargin,
              AppSpacing.s16,
            ),
            child: body,
          ),
        ),
        if (footer != null) ...[
          const Divider(),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.pageMargin,
                vertical: AppSpacing.s12,
              ),
              child: footer,
            ),
          ),
        ],
      ],
    );
  }
}

/// One option in a sheet (sort options, branch and location lists): at least
/// 52 dp tall, optional leading icon and subtitle, and a `primary` check on the
/// selected row. Announced like a radio button ("checked").
class AppSheetOption extends StatelessWidget {
  const AppSheetOption({
    required this.label,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.icon,
    super.key,
  });

  final String label;
  final String? subtitle;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final subtitle = this.subtitle;
    return AppPressable(
      onTap: onTap,
      checked: selected,
      inMutuallyExclusiveGroup: true,
      expand: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: subtitle == null ? 52 : 64),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s8,
            vertical: AppSpacing.s8,
          ),
          child: Row(
            children: [
              if (icon != null) ...[
                ExcludeSemantics(
                  child: Icon(icon, size: 24, color: colors.textPrimary),
                ),
                const SizedBox(width: AppSpacing.s12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: selected
                          ? context.appText.labelLarge
                          : context.appText.bodyLarge,
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle,
                        style: context.appText.bodyMedium.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              if (selected)
                ExcludeSemantics(
                  child: Icon(
                    Icons.check,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
