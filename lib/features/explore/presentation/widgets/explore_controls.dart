import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_chips.dart';
import 'package:thanawia/design_system/widgets/app_loading.dart';
import 'package:thanawia/design_system/widgets/app_search_field.dart';
import 'package:thanawia/features/explore/presentation/explore_state.dart';
import 'package:thanawia/features/explore/presentation/explore_view.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

/// Everything above the results (S05 §3, §4.1–§4.5): the title, the Teachers /
/// Centers switch, the search field, the Filter and Sort controls, the
/// active-filter chips and the results line. It renders [ExploreView] and
/// forwards taps; it formats and decides nothing.
class ExploreHeader extends StatelessWidget {
  const ExploreHeader({
    required this.view,
    required this.tab,
    required this.loadingResults,
    required this.searchController,
    required this.searchFocusNode,
    required this.onTab,
    required this.onQueryChanged,
    required this.onFilter,
    required this.onSort,
    required this.onRemoveChip,
    required this.onReset,
    super.key,
  });

  final ExploreView view;
  final ExploreTab tab;

  /// True while results load: the results line is a skeleton bar (S05 §6).
  final bool loadingResults;
  final TextEditingController searchController;
  final FocusNode searchFocusNode;
  final ValueChanged<ExploreTab> onTab;
  final ValueChanged<String> onQueryChanged;

  /// null while the filter options have not loaded.
  final VoidCallback? onFilter;
  final VoidCallback onSort;
  final ValueChanged<FilterKey> onRemoveChip;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final line = view.resultsLine;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.s8),
        Semantics(
          header: true,
          child: Text(l10n.exploreTitle, style: context.appText.display),
        ),
        if (view.showDemoCaption)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.s4),
            child: Text(
              l10n.demoContentCaption,
              style: context.appText.caption,
            ),
          ),
        const SizedBox(height: AppSpacing.s16),
        AppSegmentedControl<ExploreTab>(
          segments: [
            AppSegment(value: ExploreTab.teachers, label: l10n.tabTeachers),
            AppSegment(value: ExploreTab.centers, label: l10n.tabCenters),
          ],
          selected: tab,
          onChanged: onTab,
          semanticLabelBuilder: l10n.navTabA11y,
        ),
        const SizedBox(height: AppSpacing.s12),
        AppSearchField(
          controller: searchController,
          focusNode: searchFocusNode,
          hintText: view.searchHint,
          shortHintText: view.searchShortHint,
          semanticLabel: view.searchA11y,
          clearLabel: l10n.clearSearch,
          onChanged: onQueryChanged,
          onSubmitted: (_) => searchFocusNode.unfocus(),
        ),
        const SizedBox(height: AppSpacing.s12),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.s8,
          runSpacing: AppSpacing.s8,
          children: [
            AppFilterButton(
              label: view.filterLabel,
              semanticLabel: view.filterA11y,
              onTap: onFilter,
            ),
            AppSortButton(
              label: view.sortLabel,
              semanticLabel: view.sortA11y,
              onTap: onSort,
            ),
          ],
        ),
        if (view.chips.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s8),
          Wrap(
            spacing: AppSpacing.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final chip in view.chips)
                AppActiveFilterChip(
                  label: chip.label,
                  removeSemanticLabel: chip.removeA11y,
                  onRemove: () => onRemoveChip(chip.key),
                ),
              AppTextLink(label: l10n.reset, onPressed: onReset),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.s12),
        if (loadingResults)
          const Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppSkeleton(width: 200, height: 16),
          )
        else if (line != null)
          Semantics(
            liveRegion: true,
            child: Text(
              line,
              style: context.appText.bodyMedium.copyWith(
                color: context.appColors.textSecondary,
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.s12),
      ],
    );
  }
}
