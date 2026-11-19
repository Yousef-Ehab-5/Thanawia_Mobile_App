import 'package:flutter/material.dart';

import 'package:thanawia/design_system/widgets/app_sheet.dart';

/// One row of a choice sheet.
@immutable
final class AppChoiceOption<T> {
  const AppChoiceOption({
    required this.value,
    required this.label,
    this.subtitle,
    this.icon,
  });

  /// What the sheet returns when this row is chosen.
  final T value;
  final String label;
  final String? subtitle;
  final IconData? icon;
}

/// Opens the sheet used to pick one of a short list: the teaching location on
/// the teacher profile ("Choose a location"), the branch on the center profile
/// ("Choose a branch"), and sort options (design system §7.13, S07 §4.8, S08
/// §4.4).
///
/// Rows are radio-like (min 64 dp with a subtitle); [selected] shows the check
/// and is announced as checked. Choosing a row closes the sheet and returns its
/// value. Close, a scrim tap, Android back or a swipe down return `null`, so
/// the caller keeps the current choice. Pass `selected: null` when nothing is
/// chosen yet (C-5: no row is pre-checked).
Future<T?> showAppChoiceSheet<T>({
  required BuildContext context,
  required String title,
  required String closeLabel,
  required List<AppChoiceOption<T>> options,
  T? selected,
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
          AppSheetOption(
            label: options[i].label,
            subtitle: options[i].subtitle,
            icon: options[i].icon,
            selected: selected != null && options[i].value == selected,
            onTap: () => Navigator.of(sheetContext).pop(options[i].value),
          ),
        ],
      ],
    ),
  );
}
