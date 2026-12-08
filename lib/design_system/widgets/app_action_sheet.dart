import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_pressable.dart';
import 'package:thanawia/design_system/widgets/app_sheet.dart';

/// One row of an action sheet.
@immutable
final class AppActionOption<T> {
  const AppActionOption({
    required this.value,
    required this.label,
    required this.semanticLabel,
    this.subtitle,
    this.icon,
  });

  /// What the sheet returns when this row is chosen.
  final T value;
  final String label;

  /// Beneath the label, for example the phone number a contact action will use.
  final String? subtitle;
  final IconData? icon;

  /// What a screen reader announces for the whole row (the visible texts are
  /// replaced by it), for example "Call, plus 2 0 1 …".
  final String semanticLabel;
}

/// Opens the sheet that lists **actions**, one tap each: the contact sheet
/// ("Contact {name}": Call, WhatsApp; S07 §4.9, S08 §4.7; amendment G0-16).
///
/// It is the same sheet frame, row size and text styles as the choice sheet
/// (design system §7.13), but the rows are **buttons, not radio options**: no
/// check mark, no checked state and no mutually-exclusive group, because nothing
/// is "selected". Choosing a row closes the sheet and returns its value. Close,
/// a scrim tap, Android back or a swipe down return `null`.
///
/// The choice sheet is untouched; this is a separate variant.
Future<T?> showAppActionSheet<T>({
  required BuildContext context,
  required String title,
  required String closeLabel,
  required List<AppActionOption<T>> options,
  bool fillHeightAtLargeText = false,
}) {
  return showAppModalSheet<T>(
    context: context,
    title: title,
    closeLabel: closeLabel,
    fillHeightAtLargeText: fillHeightAtLargeText,
    bodyBuilder: (sheetContext) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < options.length; i++) ...[
          if (i > 0) const Divider(),
          AppSheetAction(
            label: options[i].label,
            subtitle: options[i].subtitle,
            icon: options[i].icon,
            semanticLabel: options[i].semanticLabel,
            onTap: () => Navigator.of(sheetContext).pop(options[i].value),
          ),
        ],
      ],
    ),
  );
}

/// A row of an action sheet: icon, label and an optional line beneath it, as a
/// single labelled button of at least 52 dp (64 dp with a line beneath).
class AppSheetAction extends StatelessWidget {
  const AppSheetAction({
    required this.label,
    required this.semanticLabel,
    required this.onTap,
    this.subtitle,
    this.icon,
    super.key,
  });

  final String label;
  final String? subtitle;
  final IconData? icon;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final subtitle = this.subtitle;
    return AppPressable(
      onTap: onTap,
      semanticLabel: semanticLabel,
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
                    Text(label, style: context.appText.bodyLarge),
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
            ],
          ),
        ),
      ),
    );
  }
}
