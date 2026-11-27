import 'package:flutter/material.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';

/// The scrolling area of a dashboard page, at most 1200 wide.
class PageBody extends StatelessWidget {
  const PageBody({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1200),
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.s24),
          children: children,
        ),
      ),
    );
  }
}

/// One choice of a status filter, with its count.
final class FilterOption<T> {
  const FilterOption(this.value, this.label, this.count);

  final T? value;
  final String label;
  final int count;
}

class StatusFilter<T> extends StatelessWidget {
  const StatusFilter({
    required this.options,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final List<FilterOption<T>> options;
  final T? selected;
  final ValueChanged<T?> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.s8,
      runSpacing: AppSpacing.s8,
      children: [
        for (final o in options)
          ChoiceChip(
            label: Text('${o.label} (${o.count})'),
            selected: o.value == selected,
            onSelected: (_) => onSelected(o.value),
          ),
      ],
    );
  }
}

/// A short label above a value, for the details of a row.
class LabeledValue extends StatelessWidget {
  const LabeledValue(this.label, this.value, {super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: context.appText.caption.copyWith(
              color: context.appColors.textSecondary,
            ),
          ),
          Text(value, style: context.appText.bodyMedium),
        ],
      ),
    );
  }
}

/// Tells the outcome of a decision under the page.
void showDecisionMessage(
  BuildContext context, {
  required bool ok,
  required String message,
}) {
  final colors = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: ok ? null : colors.error,
        behavior: SnackBarBehavior.floating,
        width: 520,
      ),
    );
}
