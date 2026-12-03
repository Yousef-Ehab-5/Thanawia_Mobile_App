import 'package:flutter/material.dart';

import 'package:thanawia/core/search_text.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_search_field.dart';
import 'package:thanawia/design_system/widgets/app_sheet.dart';

/// One row of a choice sheet.
@immutable
final class AppChoiceOption<T> {
  const AppChoiceOption({
    required this.value,
    required this.label,
    this.subtitle,
    this.icon,
    this.searchText,
  });

  /// What the sheet returns when this row is chosen.
  final T value;
  final String label;
  final String? subtitle;
  final IconData? icon;

  /// Extra words the search matches (for example the Arabic name of a place).
  /// The label and subtitle are always searched.
  final String? searchText;
}

/// How many rows a searchable choice sheet needs before it shows its search
/// field: a short list is quicker to read than to search.
const int appChoiceSearchThreshold = 7;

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
///
/// **Search:** with [searchHint] set and more than [appChoiceSearchThreshold]
/// rows, a search field filters the rows by label, subtitle and
/// [AppChoiceOption.searchText], ignoring case and Arabic spelling variants
/// (diacritics, alef forms, ta marbuta). [noMatchLabel] is shown when nothing
/// matches. With [emptyLabel] set and no rows at all, that message is shown
/// instead of an empty sheet (for example when a list could not be loaded).
Future<T?> showAppChoiceSheet<T>({
  required BuildContext context,
  required String title,
  required String closeLabel,
  required List<AppChoiceOption<T>> options,
  T? selected,
  bool fillHeightAtLargeText = false,
  String? searchHint,
  String? clearSearchLabel,
  String? noMatchLabel,
  String? emptyLabel,
}) {
  return showAppModalSheet<T>(
    context: context,
    title: title,
    closeLabel: closeLabel,
    fillHeightAtLargeText: fillHeightAtLargeText,
    bodyBuilder: (sheetContext) => _ChoiceBody<T>(
      options: options,
      selected: selected,
      searchHint: searchHint,
      clearSearchLabel: clearSearchLabel ?? 'Clear search',
      noMatchLabel: noMatchLabel ?? 'Nothing matches your search.',
      emptyLabel: emptyLabel,
    ),
  );
}

class _ChoiceBody<T> extends StatefulWidget {
  const _ChoiceBody({
    required this.options,
    required this.selected,
    required this.searchHint,
    required this.clearSearchLabel,
    required this.noMatchLabel,
    required this.emptyLabel,
  });

  final List<AppChoiceOption<T>> options;
  final T? selected;
  final String? searchHint;
  final String clearSearchLabel;
  final String noMatchLabel;
  final String? emptyLabel;

  @override
  State<_ChoiceBody<T>> createState() => _ChoiceBodyState<T>();
}

class _ChoiceBodyState<T> extends State<_ChoiceBody<T>> {
  final TextEditingController _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  bool get _searchable =>
      widget.searchHint != null &&
      widget.options.length > appChoiceSearchThreshold;

  List<AppChoiceOption<T>> get _visible {
    final needle = normalizeSearchText(_query.text);
    if (needle.isEmpty) return widget.options;
    return [
      for (final o in widget.options)
        if (normalizeSearchText(
          [o.label, ?o.subtitle, ?o.searchText].join(' '),
        ).contains(needle))
          o,
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (widget.options.isEmpty && widget.emptyLabel != null) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Text(
          widget.emptyLabel!,
          style: context.appText.bodyMedium.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
      );
    }
    final visible = _visible;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_searchable)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.s8),
            child: AppSearchField(
              hintText: widget.searchHint!,
              semanticLabel: widget.searchHint!,
              controller: _query,
              clearLabel: widget.clearSearchLabel,
              onChanged: (_) => setState(() {}),
            ),
          ),
        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Text(
              widget.noMatchLabel,
              style: context.appText.bodyMedium.copyWith(
                color: context.appColors.textSecondary,
              ),
            ),
          ),
        for (var i = 0; i < visible.length; i++) ...[
          if (i > 0) const Divider(),
          AppSheetOption(
            label: visible[i].label,
            subtitle: visible[i].subtitle,
            icon: visible[i].icon,
            selected:
                widget.selected != null && visible[i].value == widget.selected,
            onTap: () => Navigator.of(context).pop(visible[i].value),
          ),
        ],
      ],
    );
  }
}
