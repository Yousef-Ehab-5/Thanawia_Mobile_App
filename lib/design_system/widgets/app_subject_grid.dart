import 'package:flutter/material.dart';

import 'package:thanawia/core/search_text.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/tokens/app_text_scale.dart';
import 'package:thanawia/design_system/widgets/app_search_field.dart';
import 'package:thanawia/design_system/widgets/app_subject.dart';

/// One subject of [AppSubjectGrid].
@immutable
final class AppSubjectChoice {
  const AppSubjectChoice({
    required this.key,
    required this.name,
    required this.glyph,
    this.nameAr,
  });

  final String key;
  final String name;
  final String? nameAr;
  final AppSubjectGlyph glyph;
}

/// Every subject as a searchable grid (English and Arabic names): the student's
/// own first, then the others, so nothing is hidden without saying so. Open it
/// in a full-height sheet so the search field stays above the keyboard.
class AppSubjectGrid extends StatefulWidget {
  const AppSubjectGrid({
    required this.yours,
    required this.others,
    required this.searchHint,
    required this.clearSearchLabel,
    required this.noMatchLabel,
    required this.emptyLabel,
    required this.yoursHeading,
    required this.othersHeading,
    required this.onSelected,
    super.key,
  });

  final List<AppSubjectChoice> yours;
  final List<AppSubjectChoice> others;
  final String searchHint;
  final String clearSearchLabel;
  final String noMatchLabel;
  final String emptyLabel;
  final String yoursHeading;
  final String othersHeading;
  final ValueChanged<String> onSelected;

  @override
  State<AppSubjectGrid> createState() => _AppSubjectGridState();
}

class _AppSubjectGridState extends State<AppSubjectGrid> {
  final TextEditingController _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  List<AppSubjectChoice> _matching(List<AppSubjectChoice> all) {
    final needle = normalizeSearchText(_query.text);
    if (needle.isEmpty) return all;
    return [
      for (final s in all)
        if (normalizeSearchText([s.name, ?s.nameAr].join(' ')).contains(needle))
          s,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final muted = context.appText.bodyMedium.copyWith(
      color: context.appColors.textSecondary,
    );
    if (widget.yours.isEmpty && widget.others.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Text(widget.emptyLabel, style: muted),
      );
    }
    final yours = _matching(widget.yours);
    final others = _matching(widget.others);
    // Headings only when there are two groups to tell apart.
    final headings = widget.others.isNotEmpty;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSearchField(
            hintText: widget.searchHint,
            semanticLabel: widget.searchHint,
            controller: _query,
            clearLabel: widget.clearSearchLabel,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: AppSpacing.s12),
          if (yours.isEmpty && others.isEmpty)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.s16),
              child: Text(widget.noMatchLabel, style: muted),
            ),
          if (yours.isNotEmpty) ...[
            if (headings) _heading(context, widget.yoursHeading),
            _grid(context, yours),
          ],
          if (others.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s16),
            _heading(context, widget.othersHeading),
            _grid(context, others),
          ],
        ],
      ),
    );
  }

  Widget _heading(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.s8),
    child: Semantics(
      header: true,
      child: Text(text, style: context.appText.labelLarge),
    ),
  );

  Widget _grid(BuildContext context, List<AppSubjectChoice> subjects) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = AppSpacing.s8;
        final columns = AppTextScale.isLarge(context)
            ? 2
            : (constraints.maxWidth / 112).floor().clamp(2, 4);
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final subject in subjects)
              SizedBox(
                width: width.floorToDouble(),
                child: AppSubjectTile(
                  glyph: subject.glyph,
                  label: subject.name,
                  secondaryLabel: subject.nameAr,
                  onTap: () => widget.onSelected(subject.key),
                ),
              ),
          ],
        );
      },
    );
  }
}
