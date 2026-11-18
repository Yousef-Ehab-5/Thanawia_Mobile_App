import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/core/section_state.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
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

/// Text size from which Home uses one column and scrolling subject tiles.
const double _largeTextScale = 1.3;

bool _isCompact(BuildContext context) =>
    MediaQuery.sizeOf(context).width < _narrowWidth ||
    MediaQuery.textScalerOf(context).scale(1) >= _largeTextScale;

/// The row of subject shortcuts (S04 §4.4). Four or fewer tiles fill the row
/// equally; more tiles, narrow screens or large text make it scroll sideways,
/// each tile at least 84 dp wide.
class HomeSubjectTiles extends StatelessWidget {
  const HomeSubjectTiles({required this.state, super.key});

  final SectionState<List<SubjectTileData>> state;

  @override
  Widget build(BuildContext context) {
    return switch (state) {
      SectionData<List<SubjectTileData>>(:final value) => _tiles(
        context,
        value,
      ),
      // No shortcuts are better than a broken row: the page still works.
      SectionEmpty<List<SubjectTileData>>() ||
      SectionError<List<SubjectTileData>>() => const SizedBox.shrink(),
      SectionLoading<List<SubjectTileData>>() => _skeleton(context),
    };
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
            glyph: _glyphFor(subject.name),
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
    if (scrolls) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < tiles.length; i++) ...[
              if (i > 0) const SizedBox(width: AppSpacing.s8),
              tiles[i],
            ],
          ],
        ),
      );
    }
    return Row(
      children: [
        for (var i = 0; i < tiles.length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpacing.s8),
          Expanded(child: tiles[i]),
        ],
      ],
    );
  }

  /// Picks the icon by the subject's name (Physics gets the atom). Names come
  /// from the repository; unknown subjects get a neutral school icon.
  static AppSubjectGlyph _glyphFor(String name) =>
      switch (name.trim().toLowerCase()) {
        'physics' => AppSubjectGlyph.physics,
        'chemistry' => AppSubjectGlyph.chemistry,
        'math' || 'mathematics' => AppSubjectGlyph.math,
        'english' => AppSubjectGlyph.english,
        _ => AppSubjectGlyph.other,
      };
}

/// "Explore teachers": two grid cards in one row with equal heights, or one
/// column on small screens and at large text (S04 §4.5, §7).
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
          // A single card keeps its half width (left column).
          Expanded(
            child: count > 1 ? cardAt(1, fill: true) : const SizedBox.shrink(),
          ),
        ],
      ),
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
      name: data.name,
      branchLine: data.branchLine,
      demoLabel: data.isDemo ? l10n.demoChip : null,
      semanticLabel: data.semanticLabel,
      onTap: () => context.push(data.route),
    );
  }
}
