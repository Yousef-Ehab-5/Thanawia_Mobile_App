import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/core/section_state.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/tokens/app_text_scale.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_listing_cards.dart';
import 'package:thanawia/design_system/widgets/app_loading.dart';
import 'package:thanawia/design_system/widgets/app_price.dart';
import 'package:thanawia/design_system/widgets/app_section_view.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_subject.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/listing_card_data.dart';
import 'package:thanawia/features/home/presentation/home_notifier.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

/// Screen width below which Home uses one column (S04 §7).
const double _narrowWidth = 360;

bool _isCompact(BuildContext context) =>
    MediaQuery.sizeOf(context).width < _narrowWidth ||
    AppTextScale.isLarge(context);

/// The "Subjects" heading with "View all", and the row of subject shortcuts
/// (S04 §4.4, revised in Step 4.2). One tile per subject of the student; the icon comes from the subject's icon key.
/// Four or fewer tiles fill the row equally when every label fits on one line;
/// more tiles, narrow screens or large text make it scroll sideways, each tile
/// at least 84 dp wide.
class HomeSubjectTiles extends StatelessWidget {
  const HomeSubjectTiles({
    required this.state,
    required this.onViewAll,
    this.hasOthers = false,
    super.key,
  });

  final SectionState<List<SubjectTileData>> state;
  final VoidCallback onViewAll;

  /// Subjects outside the student's track exist (they are in "View all").
  final bool hasOthers;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final row = switch (state) {
      SectionData<List<SubjectTileData>>(:final value) => _tiles(
        context,
        value,
      ),
      // No shortcuts are better than a broken row: the page still works.
      SectionEmpty<List<SubjectTileData>>() ||
      SectionError<List<SubjectTileData>>() => const SizedBox.shrink(),
      SectionLoading<List<SubjectTileData>>() => _skeleton(context),
    };
    final listed = state is SectionData || (state is SectionEmpty && hasOthers);
    if (!listed) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionHeader(
          title: l10n.subjectsHeading,
          actionLabel: l10n.viewAll,
          actionSemanticLabel: l10n.viewAllSubjectsA11y,
          onAction: onViewAll,
        ),
        const SizedBox(height: AppSpacing.s8),
        row,
      ],
    );
  }

  Widget _skeleton(BuildContext context) => _arrange(context, [
    for (var i = 0; i < 4; i++) const AppSkeleton(height: 80, radius: 12),
  ], labels: null);

  Widget _tiles(BuildContext context, List<SubjectTileData> subjects) {
    return _arrange(
      context,
      [
        for (final subject in subjects)
          AppSubjectTile(
            glyph: AppSubjectGlyph.fromKey(subject.iconKey),
            label: subject.name,
            onTap: () =>
                context.go(RoutePaths.explore(subject: subject.id.value)),
          ),
      ],
      labels: [for (final subject in subjects) subject.name],
    );
  }

  /// Width a tile needs so its label stays on one line: the label plus the
  /// tile's side padding, never under the 84 dp minimum.
  double _tileWidth(BuildContext context, List<String> labels) {
    final style = context.appText.labelMedium;
    final scaler = MediaQuery.textScalerOf(context);
    var widest = 0.0;
    for (final label in labels) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      if (painter.width > widest) widest = painter.width;
      painter.dispose();
    }
    return math.max(84, widest + 2 * AppSubjectTile.sidePadding + 1);
  }

  Widget _arrange(
    BuildContext context,
    List<Widget> tiles, {
    required List<String>? labels,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Equal tiles only when every label fits on one line in one; otherwise
        // the row scrolls and the next tile peeks (S04 §4.4). Words never break.
        // Skeletons (no labels) always share the row equally.
        final scrolls =
            labels != null &&
            (tiles.length > 4 ||
                _isCompact(context) ||
                tiles.length * _tileWidth(context, labels) +
                        (tiles.length - 1) * AppSpacing.s8 >
                    constraints.maxWidth);
        return _row(tiles, scrolls: scrolls);
      },
    );
  }

  Widget _row(List<Widget> tiles, {required bool scrolls}) {
    if (scrolls) return _ScrollingTiles(tiles: tiles);
    return Row(
      children: [
        for (var i = 0; i < tiles.length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpacing.s8),
          Expanded(child: tiles[i]),
        ],
      ],
    );
  }
}

/// The scrolling subject row. A thin track under it shows that more subjects
/// are available and how far the row has scrolled, even when no tile happens to
/// peek in from the edge. The track is decorative: screen readers reach every
/// tile directly.
class _ScrollingTiles extends StatefulWidget {
  const _ScrollingTiles({required this.tiles});

  final List<Widget> tiles;

  @override
  State<_ScrollingTiles> createState() => _ScrollingTilesState();
}

class _ScrollingTilesState extends State<_ScrollingTiles> {
  final ScrollController _controller = ScrollController();

  /// Scroll extents, from the row's own scroll notifications.
  ScrollMetrics? _metrics;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _onNotification(Notification notification) {
    final ScrollMetrics? metrics = switch (notification) {
      ScrollNotification(:final metrics, :final depth) when depth == 0 =>
        metrics,
      ScrollMetricsNotification(:final metrics, :final depth) when depth == 0 =>
        metrics,
      _ => null,
    };
    if (metrics != null && mounted) {
      final old = _metrics;
      if (old == null ||
          old.pixels != metrics.pixels ||
          old.maxScrollExtent != metrics.maxScrollExtent ||
          old.viewportDimension != metrics.viewportDimension) {
        setState(() => _metrics = metrics);
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<Notification>(
      onNotification: _onNotification,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            controller: _controller,
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < widget.tiles.length; i++) ...[
                  if (i > 0) const SizedBox(width: AppSpacing.s8),
                  widget.tiles[i],
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.s8),
          _ScrollTrack(metrics: _metrics),
        ],
      ),
    );
  }
}

/// The track and thumb under the subject row; empty until the row is known to
/// scroll.
class _ScrollTrack extends StatelessWidget {
  const _ScrollTrack({required this.metrics});

  static const Key trackKey = Key('subjectScrollTrack');
  static const Key thumbKey = Key('subjectScrollThumb');

  final ScrollMetrics? metrics;

  @override
  Widget build(BuildContext context) {
    final metrics = this.metrics;
    final colors = context.appColors;
    const height = 4.0;
    if (metrics == null || metrics.maxScrollExtent <= 0) {
      return const SizedBox(height: height);
    }
    final total = metrics.viewportDimension + metrics.maxScrollExtent;
    final progress = (metrics.pixels / metrics.maxScrollExtent).clamp(0.0, 1.0);
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final thumb = width * metrics.viewportDimension / total;
          return SizedBox(
            key: trackKey,
            height: height,
            child: Stack(
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.border,
                      borderRadius: BorderRadius.circular(height / 2),
                    ),
                  ),
                ),
                Positioned(
                  left: (width - thumb) * progress,
                  width: thumb,
                  top: 0,
                  bottom: 0,
                  child: DecoratedBox(
                    key: thumbKey,
                    decoration: BoxDecoration(
                      color: colors.textSecondary,
                      borderRadius: BorderRadius.circular(height / 2),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// "Explore teachers": two grid cards in one row with equal heights, or one
/// column on small screens and at large text (S04 §4.5, §7). A single teacher
/// gets one full-width list card (Step 4.2 revision).
class HomeTeachersSection extends StatelessWidget {
  const HomeTeachersSection({
    required this.state,
    required this.areaName,
    required this.onRetry,
    super.key,
  });

  final SectionState<List<TeacherCardData>> state;
  final String? areaName;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionHeader(
          title: l10n.homeTeachersTitle,
          actionLabel: state is SectionData ? l10n.seeAll : null,
          actionSemanticLabel: l10n.seeAllTeachersA11y,
          onAction: () => context.go(RoutePaths.explore()),
        ),
        const SizedBox(height: AppSpacing.sectionTitleGap),
        AppSectionView<List<TeacherCardData>>(
          state: state,
          loading: (context) => AppLoadingRegion(
            semanticLabel: l10n.loadingTeachersA11y,
            child: _grid(context, const [], skeleton: true),
          ),
          empty: (context) => AppStateView(
            compact: true,
            icon: Icons.person_search_outlined,
            title: l10n.homeEmptyTeachersTitle(areaName ?? ''),
            message: l10n.homeEmptyTeachersBody,
            actionLabel: l10n.homeEmptyTeachersAction,
            actionStyle: AppStateActionStyle.text,
            onAction: () => context.go(RoutePaths.explore(allAreas: true)),
          ),
          error: (context, failure) => AppStateView(
            compact: true,
            icon: Icons.error_outline,
            tone: AppStateTone.error,
            title: l10n.homeErrorTeachers,
            actionLabel: l10n.tryAgain,
            onAction: onRetry,
          ),
          data: _grid,
        ),
      ],
    );
  }

  Widget _grid(
    BuildContext context,
    List<TeacherCardData> cards, {
    bool skeleton = false,
  }) {
    final compact = _isCompact(context);
    final count = skeleton ? homeTeacherCount : cards.length;
    Widget cardAt(int index, {required bool fill}) {
      if (skeleton) return const AppTeacherGridCardSkeleton();
      return _TeacherCard(data: cards[index], fillHeight: fill);
    }

    if (!skeleton && count == 1) {
      // One teacher: a full-width card instead of half a row and a gap.
      return _SingleTeacherCard(data: cards.first);
    }
    if (compact) {
      return Column(
        children: [
          // One column: only as tall as the content; a loading placeholder
          // shows a single card.
          for (var i = 0; i < (skeleton ? 1 : count); i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.s12),
            cardAt(i, fill: false),
          ],
        ],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: cardAt(0, fill: true)),
          const SizedBox(width: AppSpacing.s16),
          Expanded(child: cardAt(1, fill: true)),
        ],
      ),
    );
  }
}

/// The only teacher in the area: the full-width list card, as on Explore.
class _SingleTeacherCard extends StatelessWidget {
  const _SingleTeacherCard({required this.data});

  final TeacherCardData data;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final price = data.price;
    return AppTeacherListCard(
      imageUrl: data.photoUrl,
      name: data.name,
      subject: data.subject,
      areaLabel: data.areaLabel,
      price: price == null
          ? null
          : AppPriceValue(
              amount: price.amount,
              unit: price.unit,
              semanticLabel: price.semanticLabel,
            ),
      demoLabel: data.isDemo ? l10n.demoChip : null,
      semanticLabel: data.semanticLabel,
      onTap: () => context.push(data.route),
    );
  }
}

class _TeacherCard extends StatelessWidget {
  const _TeacherCard({required this.data, required this.fillHeight});

  final TeacherCardData data;
  final bool fillHeight;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final price = data.price;
    return AppTeacherGridCard(
      imageUrl: data.photoUrl,
      name: data.name,
      subject: data.subject,
      areaLabel: data.areaLabel,
      price: price == null
          ? null
          : AppPriceValue(
              amount: price.amount,
              unit: price.unit,
              semanticLabel: price.semanticLabel,
            ),
      demoLabel: data.isDemo ? l10n.demoChip : null,
      semanticLabel: data.semanticLabel,
      fillHeight: fillHeight,
      onTap: () => context.push(data.route),
    );
  }
}

/// "Explore centers": up to two cover cards, stacked (S04 §4.6). When both
/// sections are empty, a "Change area" button follows (§6.3).
class HomeCentersSection extends StatelessWidget {
  const HomeCentersSection({
    required this.state,
    required this.areaName,
    required this.showChangeArea,
    required this.onRetry,
    required this.onChangeArea,
    super.key,
  });

  final SectionState<List<CenterCardData>> state;
  final String? areaName;
  final bool showChangeArea;
  final VoidCallback onRetry;
  final VoidCallback onChangeArea;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionHeader(
          title: l10n.homeCentersTitle,
          actionLabel: state is SectionData ? l10n.seeAll : null,
          actionSemanticLabel: l10n.seeAllCentersA11y,
          onAction: () => context.go(RoutePaths.explore(centers: true)),
        ),
        const SizedBox(height: AppSpacing.sectionTitleGap),
        AppSectionView<List<CenterCardData>>(
          state: state,
          loading: (context) => AppLoadingRegion(
            semanticLabel: l10n.loadingCentersA11y,
            child: const AppCoverCardSkeleton(),
          ),
          empty: (context) => AppStateView(
            compact: true,
            icon: Icons.apartment_outlined,
            title: l10n.homeEmptyCentersTitle(areaName ?? ''),
            message: l10n.homeEmptyCentersBody,
            actionLabel: l10n.homeEmptyCentersAction,
            actionStyle: AppStateActionStyle.text,
            onAction: () =>
                context.go(RoutePaths.explore(centers: true, allAreas: true)),
          ),
          error: (context, failure) => AppStateView(
            compact: true,
            icon: Icons.error_outline,
            tone: AppStateTone.error,
            title: l10n.homeErrorCenters,
            actionLabel: l10n.tryAgain,
            onAction: onRetry,
          ),
          data: (context, cards) => Column(
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(height: AppSpacing.s12),
                _CenterCard(data: cards[i]),
              ],
            ],
          ),
        ),
        if (showChangeArea) ...[
          const SizedBox(height: AppSpacing.s16),
          Align(
            child: AppTonalButton(
              label: l10n.homeChangeArea,
              onPressed: onChangeArea,
            ),
          ),
        ],
      ],
    );
  }
}

class _CenterCard extends StatelessWidget {
  const _CenterCard({required this.data});

  final CenterCardData data;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppCenterCoverCard(
      imageUrl: data.coverUrl,
      logoUrl: data.logoUrl,
      name: data.name,
      branchLine: data.branchLine,
      demoLabel: data.isDemo ? l10n.demoChip : null,
      semanticLabel: data.semanticLabel,
      onTap: () => context.push(data.route),
    );
  }
}
