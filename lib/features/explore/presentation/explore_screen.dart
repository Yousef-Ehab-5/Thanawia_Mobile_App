import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:thanawia/core/explore_link.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_choice_sheet.dart';
import 'package:thanawia/display/tab_reselect.dart';
import 'package:thanawia/features/explore/presentation/explore_notifier.dart';
import 'package:thanawia/features/explore/presentation/explore_state.dart';
import 'package:thanawia/features/explore/presentation/explore_view.dart';
import 'package:thanawia/features/explore/presentation/widgets/explore_controls.dart';
import 'package:thanawia/features/explore/presentation/widgets/explore_results.dart';
import 'package:thanawia/features/explore/presentation/widgets/filter_sheet.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

/// Explore tab (S05): find and compare teachers and centers by search, filters
/// and sort, then open a profile.
///
/// This View renders [ExploreState] and [ExploreView] and forwards taps to
/// [ExploreNotifier] (ADR-001). It keeps only things that belong to the widget
/// tree: the search field's controller and focus, and the scroll position.
///
/// [link] is what the router read from the URL (`tab`, `subject`, `focus`,
/// `area`). It is applied once and then cleared from the address, so opening
/// the same link again later works, and the Explore tab keeps its last state.
class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({this.link = ExploreLink.none, super.key});

  final ExploreLink link;

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  final ScrollController _scroll = ScrollController();
  final TextEditingController _search = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  /// The Explore tab's index in the bottom navigation.
  static const int _exploreTab = 1;

  /// Distance from the end of the list at which the next page is asked for.
  static const double _loadMoreDistance = 600;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_maybeLoadMore);
    WidgetsBinding.instance.addPostFrameCallback((_) => _handleLink());
  }

  @override
  void didUpdateWidget(ExploreScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.link != oldWidget.link) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _handleLink());
    }
  }

  @override
  void dispose() {
    _scroll
      ..removeListener(_maybeLoadMore)
      ..dispose();
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  /// Applies the link, then clears it from the address.
  void _handleLink() {
    if (!mounted) return;
    final link = widget.link;
    if (link.isNone) return;
    unawaited(ref.read(exploreNotifierProvider.notifier).applyLink(link));
    _jumpToTop();
    context.go(RoutePaths.explorePath);
  }

  void _jumpToTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _scrollToTop() {
    if (!_scroll.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(0);
    } else {
      unawaited(
        _scroll.animateTo(
          0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        ),
      );
    }
  }

  /// Asks for the next page when the end of the list is near (S05 E-6).
  void _maybeLoadMore() {
    if (!_scroll.hasClients || !mounted) return;
    if (_scroll.position.extentAfter < _loadMoreDistance) {
      unawaited(ref.read(exploreNotifierProvider.notifier).loadMore());
    }
  }

  Future<void> _refresh() async {
    final messenger = ScaffoldMessenger.of(context);
    final message = AppLocalizations.of(context).refreshFailed;
    final ok = await ref.read(exploreNotifierProvider.notifier).refresh();
    if (!ok) messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openSort(ExploreView view, ExploreSort current) async {
    final l10n = AppLocalizations.of(context);
    final chosen = await showAppChoiceSheet<ExploreSort>(
      context: context,
      title: l10n.sortTitle,
      closeLabel: l10n.closeSort,
      selected: current,
      options: [
        for (final choice in view.sortChoices)
          AppChoiceOption(value: choice.sort, label: choice.label),
      ],
    );
    if (chosen == null || !mounted) return;
    ref.read(exploreNotifierProvider.notifier).setSort(chosen);
  }

  @override
  Widget build(BuildContext context) {
    ref
      ..listen(tabReselectProvider, (previous, next) {
        if (next.tabIndex == _exploreTab) _scrollToTop();
      })
      // The text field follows the state when the state changes it (a link, or
      // "Clear search"); typing goes the other way through `setQuery`.
      ..listen(exploreNotifierProvider.select((s) => s.query), (
        previous,
        next,
      ) {
        if (_search.text != next) _search.text = next;
      })
      ..listen(exploreNotifierProvider.select((s) => s.searchFocusRequest), (
        previous,
        next,
      ) {
        if (next != previous) _searchFocus.requestFocus();
      })
      // A page that does not fill the screen asks for the next one itself.
      ..listen(exploreNotifierProvider.select((s) => s.results), (
        previous,
        next,
      ) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _maybeLoadMore());
      });

    final state = ref.watch(exploreNotifierProvider);
    final view = ref.watch(exploreViewProvider);
    final notifier = ref.read(exploreNotifierProvider.notifier);
    final width = MediaQuery.sizeOf(context).width;
    final sidePadding =
        width > AppSpacing.maxContentWidth + 2 * AppSpacing.pageMargin
        ? (width - AppSpacing.maxContentWidth) / 2
        : AppSpacing.pageMargin;
    // The Scaffold above adds the floating bar's height to this padding, so the
    // last card scrolls fully above it (G0-11).
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  sidePadding,
                  0,
                  sidePadding,
                  AppSpacing.sectionGap + bottomPadding,
                ),
                sliver: SliverMainAxisGroup(
                  slivers: [
                    SliverToBoxAdapter(
                      child: ExploreHeader(
                        view: view,
                        tab: state.tab,
                        loadingResults: state.results is ResultsLoading,
                        searchController: _search,
                        searchFocusNode: _searchFocus,
                        onTab: notifier.setTab,
                        onQueryChanged: notifier.setQuery,
                        onFilter: state.reference == null
                            ? null
                            : () => unawaited(showFilterSheet(context)),
                        onSort: () => unawaited(_openSort(view, state.sort)),
                        onRemoveChip: notifier.removeFilter,
                        onReset: notifier.resetFilters,
                      ),
                    ),
                    ExploreResultsSliver(
                      results: state.results,
                      tab: state.tab,
                      activeQuery: state.activeQuery,
                      areaName: view.areaName,
                      subjectName: state.reference?.subjects
                          .where(
                            (o) => state.filters.subjects.contains(o.value),
                          )
                          .firstOrNull
                          ?.label,
                      onOpen: (route) => unawaited(context.push(route)),
                      onRetry: () => unawaited(notifier.retry()),
                      onRetryMore: () =>
                          unawaited(notifier.loadMore(retry: true)),
                      onClearSearch: notifier.clearQuery,
                      onClearFilters: notifier.resetFilters,
                      onShowAllAreas: notifier.showAllAreas,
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
