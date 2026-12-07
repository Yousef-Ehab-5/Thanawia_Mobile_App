import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_listing_cards.dart';
import 'package:thanawia/design_system/widgets/app_loading.dart';
import 'package:thanawia/design_system/widgets/app_price.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/features/explore/presentation/explore_state.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

/// The results area of Explore as one sliver (S05 §4.6, §6): skeleton cards
/// while loading, the cards with their paging row, or the state card that fits
/// the situation (error, offline, no results, empty area).
class ExploreResultsSliver extends StatelessWidget {
  const ExploreResultsSliver({
    required this.results,
    required this.tab,
    required this.activeQuery,
    required this.areaName,
    this.subjectName,
    required this.onOpen,
    required this.onRetry,
    required this.onRetryMore,
    required this.onClearSearch,
    required this.onClearFilters,
    required this.onShowAllAreas,
    super.key,
  });

  final ExploreResults results;
  final ExploreTab tab;

  /// The applied search text, for "No results for “…”".
  final String activeQuery;

  /// The chosen area's name, for "No teachers listed in {area} yet".
  final String? areaName;

  /// The one chosen subject's name, for the subject empty states.
  final String? subjectName;

  /// Opens a profile route.
  final ValueChanged<String> onOpen;
  final VoidCallback onRetry;
  final VoidCallback onRetryMore;
  final VoidCallback onClearSearch;
  final VoidCallback onClearFilters;
  final VoidCallback onShowAllAreas;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final teachers = tab == ExploreTab.teachers;
    return switch (results) {
      ResultsLoading() => SliverToBoxAdapter(
        child: AppLoadingRegion(
          semanticLabel: teachers
              ? l10n.loadingTeachersA11y
              : l10n.loadingCentersA11y,
          child: Column(
            children: [
              for (var i = 0; i < 4; i++) ...[
                if (i > 0) const SizedBox(height: AppSpacing.s12),
                const AppListCardSkeleton(),
              ],
            ],
          ),
        ),
      ),
      ResultsFailed(:final isOffline) => SliverToBoxAdapter(
        child: isOffline
            ? AppStateView(
                compact: true,
                icon: Icons.wifi_off_outlined,
                title: l10n.offlineTitle,
                message: l10n.offlineBody,
                actionLabel: l10n.tryAgain,
                actionStyle: AppStateActionStyle.primary,
                onAction: onRetry,
              )
            : AppStateView(
                compact: true,
                icon: Icons.error_outline,
                tone: AppStateTone.error,
                title: teachers
                    ? l10n.errorLoadTeachers
                    : l10n.errorLoadCenters,
                message: l10n.errorBodyGeneric,
                actionLabel: l10n.tryAgain,
                actionStyle: AppStateActionStyle.primary,
                onAction: onRetry,
              ),
      ),
      ResultsEmpty(:final kind) => SliverToBoxAdapter(
        child: _emptyState(l10n, kind, teachers),
      ),
      final ResultsPage page => _page(context, l10n, page),
    };
  }

  Widget _emptyState(
    AppLocalizations l10n,
    EmptyKind kind,
    bool teachers,
  ) => switch (kind) {
    EmptyKind.noResultsSearch => AppStateView(
      compact: true,
      icon: Icons.search_off,
      title: l10n.noResultsSearchTitle(activeQuery),
      message: l10n.noResultsSearchBody,
      actionLabel: l10n.clearSearch,
      onAction: onClearSearch,
    ),
    EmptyKind.noResultsFilters => AppStateView(
      compact: true,
      icon: Icons.filter_alt_off_outlined,
      title: teachers
          ? l10n.noResultsFiltersTitleTeachers
          : l10n.noResultsFiltersTitleCenters,
      message: l10n.noResultsFiltersBody,
      actionLabel: l10n.clearFilters,
      onAction: onClearFilters,
    ),
    EmptyKind.emptyArea => AppStateView(
      compact: true,
      icon: teachers ? Icons.person_search_outlined : Icons.apartment_outlined,
      title: teachers
          ? l10n.emptyAreaTitleTeachers(areaName ?? '')
          : l10n.emptyAreaTitleCenters(areaName ?? ''),
      message: l10n.emptyAreaBody,
      actionLabel: l10n.showAllAreas,
      onAction: onShowAllAreas,
    ),
    EmptyKind.noSubjectListings => AppStateView(
      compact: true,
      icon: teachers ? Icons.person_search_outlined : Icons.apartment_outlined,
      title: teachers
          ? l10n.noSubjectTeachersTitle(subjectName ?? '')
          : l10n.noSubjectCentersTitle(subjectName ?? ''),
      message: l10n.noSubjectBody,
      actionLabel: l10n.clearFilters,
      onAction: onClearFilters,
    ),
    EmptyKind.noSubjectInArea => AppStateView(
      compact: true,
      icon: Icons.location_off_outlined,
      title: teachers
          ? l10n.noSubjectInAreaTeachersTitle(subjectName ?? '', areaName ?? '')
          : l10n.noSubjectInAreaCentersTitle(subjectName ?? '', areaName ?? ''),
      message: l10n.noSubjectInAreaBody,
      actionLabel: l10n.showAllAreas,
      onAction: onShowAllAreas,
    ),
  };

  Widget _page(BuildContext context, AppLocalizations l10n, ResultsPage page) {
    final items = page.items;
    return SliverMainAxisGroup(
      slivers: [
        SliverList(
          delegate: SliverChildBuilderDelegate((context, index) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: index == items.length - 1 ? 0 : AppSpacing.s12,
              ),
              child: _card(l10n, items[index]),
            );
          }, childCount: items.length),
        ),
        if (page.loadingMore)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s12),
              child: AppLoadingRegion(
                semanticLabel: l10n.loadingMoreA11y,
                child: const AppListCardSkeleton(),
              ),
            ),
          )
        else if (page.moreFailed)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s12),
              child: _LoadMoreError(onRetry: onRetryMore),
            ),
          ),
      ],
    );
  }

  Widget _card(AppLocalizations l10n, ExploreItem item) => switch (item) {
    TeacherItem(:final card) => AppTeacherListCard(
      imageUrl: card.photoUrl,
      name: card.name,
      subject: card.subject,
      areaLabel: card.areaLabel,
      modeLabel: card.modeLabel,
      onlineLabel: card.onlineOnly ? l10n.online : null,
      price: card.price == null
          ? null
          : AppPriceValue(
              amount: card.price!.amount,
              unit: card.price!.unit,
              semanticLabel: card.price!.semanticLabel,
            ),
      demoLabel: card.isDemo ? l10n.demoChip : null,
      semanticLabel: card.semanticLabel,
      onTap: () => onOpen(card.route),
    ),
    CenterItem(:final card) => AppCenterListCard(
      imageUrl: card.coverUrl,
      logoUrl: card.logoUrl,
      name: card.name,
      areaLabel: card.areaLabel,
      branchCountLabel: card.branchCountLabel,
      subjectsLine: card.subjectsLine,
      demoLabel: card.isDemo ? l10n.demoChip : null,
      semanticLabel: card.semanticLabel,
      onTap: () => onOpen(card.route),
    ),
  };
}

/// "Couldn't load more results." with "Try again", at the end of the list; the
/// earlier results stay (S05 §6).
class _LoadMoreError extends StatelessWidget {
  const _LoadMoreError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      liveRegion: true,
      child: Column(
        children: [
          Text(
            l10n.loadMoreError,
            textAlign: TextAlign.center,
            style: context.appText.bodyMedium.copyWith(
              color: context.appColors.textSecondary,
            ),
          ),
          AppTextLink(label: l10n.tryAgain, onPressed: onRetry),
        ],
      ),
    );
  }
}
