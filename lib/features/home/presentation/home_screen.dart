import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/core/section_state.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_location_picker.dart';
import 'package:thanawia/design_system/widgets/app_pressable.dart';
import 'package:thanawia/design_system/widgets/app_search_field.dart';
import 'package:thanawia/design_system/widgets/app_sheet.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_subject.dart';
import 'package:thanawia/design_system/widgets/app_subject_grid.dart';
import 'package:thanawia/display/display_providers.dart';
import 'package:thanawia/display/location_choices.dart';
import 'package:thanawia/display/tab_reselect.dart';
import 'package:thanawia/features/home/presentation/home_notifier.dart';
import 'package:thanawia/features/home/presentation/widgets/home_sections.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';
import 'package:thanawia_brand/thanawia_brand.dart';

/// Home tab (S04): where students start. It confirms their area, offers search
/// and subject shortcuts, and shows a few teachers and centers in that area.
///
/// This View only renders [HomeState] and forwards taps to [HomeNotifier]
/// (ADR-001). The Books section is added in Phase 6 (S04 H-3).
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({this.extraSection, super.key});

  /// A section shown under the lists (the study books, prototype), built by
  /// the router so this feature never imports another (ADR-001).
  final Widget? extraSection;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final ScrollController _scroll = ScrollController();

  /// The Home tab's index in the bottom navigation.
  static const int _homeTab = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Tapping the Home tab again scrolls to the top (S04 §4.8); instantly when
  /// the system asks for reduced motion.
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

  Future<void> _refresh() async {
    final messenger = ScaffoldMessenger.of(context);
    final message = AppLocalizations.of(context).refreshFailed;
    final succeeded = await ref.read(homeNotifierProvider.notifier).refresh();
    if (!succeeded) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  /// The two-level location picker. Choosing an area only changes what Home
  /// and Explore show; the saved area stays.
  Future<void> _chooseArea() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final current = ref.read(homeNotifierProvider).areaId;
    final saved = ref.read(studentPreferencesProvider).value?.areaId;
    ref.read(refreshPlacesProvider)();
    final chosen = await showAppModalSheet<String>(
      context: context,
      title: l10n.chooseAreaTitle,
      closeLabel: l10n.closeAreaOptions,
      fillHeight: true,
      bodyBuilder: (_) => Consumer(
        builder: (context, ref, _) => AppLocationPicker(
          view: ref.watch(locationViewProvider(current)),
          labels: locationPickerLabels(l10n, offerSavedArea: true),
          selectedKey: current?.value,
          savedKey: saved?.value,
          onSelected: (key) => Navigator.of(context).pop(key),
          onRetry: ref.read(refreshPlacesProvider),
        ),
      ),
    );
    if (chosen == null || chosen == current?.value || !mounted) return;
    final id = AreaId(chosen);
    ref.read(homeNotifierProvider.notifier).browseArea(id);
    final area = ref.read(studyCatalogProvider).area(id);
    if (area != null) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            l10n.homeAreaChanged(
              ref.read(displayFormattersProvider).areaLabel(area),
            ),
          ),
        ),
      );
    }
  }

  /// Every subject, searchable: the student's first, then the others.
  Future<void> _viewAllSubjects() async {
    final l10n = AppLocalizations.of(context);
    unawaited(ref.read(homeNotifierProvider.notifier).reloadSubjects());
    AppSubjectChoice choice(SubjectTileData s) => AppSubjectChoice(
      key: s.id.value,
      name: s.name,
      nameAr: s.nameAr,
      glyph: AppSubjectGlyph.fromKey(s.iconKey),
    );
    final chosen = await showAppModalSheet<String>(
      context: context,
      title: l10n.allSubjectsTitle,
      closeLabel: l10n.closeSubjects,
      fillHeight: true,
      bodyBuilder: (_) => Consumer(
        builder: (context, ref, _) {
          final home = ref.watch(homeNotifierProvider);
          return AppSubjectGrid(
            yours: [
              if (home.subjects case SectionData(:final value))
                for (final s in value) choice(s),
            ],
            others: [for (final s in home.otherSubjects) choice(s)],
            searchHint: l10n.searchSubjectsHint,
            clearSearchLabel: l10n.clearSearch,
            noMatchLabel: l10n.noSubjectMatches,
            emptyLabel: l10n.noSubjectsYet,
            yoursHeading: l10n.yourSubjects,
            othersHeading: l10n.otherSubjects,
            onSelected: (key) => Navigator.of(context).pop(key),
          );
        },
      ),
    );
    if (chosen == null || !mounted) return;
    context.go(RoutePaths.explore(subject: chosen));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(tabReselectProvider, (previous, next) {
      if (next.tabIndex == _homeTab) _scrollToTop();
    });
    final l10n = AppLocalizations.of(context);
    final home = ref.watch(homeNotifierProvider);
    final notifier = ref.read(homeNotifierProvider.notifier);
    // The Scaffold above adds the floating bar's height to this padding, so the
    // last item scrolls fully above it (G0-11).
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    // The Deep header keeps its color behind the status bar while the page
    // scrolls under it.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        body: Column(
          children: [
            ColoredBox(
              color: ThanawiaPalette.deep,
              child: SizedBox(
                height: MediaQuery.paddingOf(context).top,
                width: double.infinity,
              ),
            ),
            Expanded(
              child: SafeArea(
                top: false,
                bottom: false,
                child: RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView(
                    controller: _scroll,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.zero,
                    children: [
                      _HomeHeader(
                        areaLabel: home.areaLabel,
                        onChooseArea: _chooseArea,
                        caption: home.showDemoCaption
                            ? l10n.demoContentCaption
                            : null,
                      ),
                      _Centered(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            AppSpacing.pageMargin,
                            AppSpacing.s16,
                            AppSpacing.pageMargin,
                            AppSpacing.sectionGap + bottomPadding,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              HomeSubjectTiles(
                                state: home.subjects,
                                hasOthers: home.otherSubjects.isNotEmpty,
                                onViewAll: () => unawaited(_viewAllSubjects()),
                              ),
                              const SizedBox(height: AppSpacing.sectionGap),
                              ..._body(context, l10n, home, notifier),
                              ?widget.extraSection,
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Everything under the subject tiles, by state (S04 §6).
  List<Widget> _body(
    BuildContext context,
    AppLocalizations l10n,
    HomeState home,
    HomeNotifier notifier,
  ) {
    if (home.needsArea) {
      // Rare: onboarding asks for an area (S04 §6.4).
      return [
        AppStateView(
          compact: true,
          icon: Icons.location_on_outlined,
          title: l10n.homeNoAreaTitle,
          message: l10n.homeNoAreaBody,
          actionLabel: l10n.homeAreaChoose,
          actionStyle: AppStateActionStyle.primary,
          onAction: _chooseArea,
        ),
      ];
    }
    if (home.contentOffline) {
      // Nothing is saved on the device, so this is always the "nothing saved"
      // case; the page never claims saved results (S04 §6.7).
      return [
        AppStateView(
          icon: Icons.wifi_off_outlined,
          title: l10n.offlineTitle,
          message: l10n.offlineBody,
          actionLabel: l10n.tryAgain,
          actionStyle: AppStateActionStyle.primary,
          onAction: notifier.retryAll,
        ),
      ];
    }
    if (home.contentFailed) {
      return [
        AppStateView(
          icon: Icons.error_outline,
          tone: AppStateTone.error,
          title: l10n.errorTitle,
          message: l10n.homeErrorBody,
          actionLabel: l10n.tryAgain,
          actionStyle: AppStateActionStyle.primary,
          onAction: notifier.retryAll,
        ),
      ];
    }
    return [
      HomeTeachersSection(
        state: home.teachers,
        areaName: home.areaName,
        onRetry: notifier.retryTeachers,
      ),
      const SizedBox(height: AppSpacing.sectionGap),
      HomeCentersSection(
        state: home.centers,
        areaName: home.areaName,
        showChangeArea: home.contentEmpty,
        onRetry: notifier.retryCenters,
        onChangeArea: _chooseArea,
      ),
    ];
  }
}

class _Centered extends StatelessWidget {
  const _Centered({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppSpacing.maxContentWidth),
      child: child,
    ),
  );
}

/// The branded header: the dark logo and the location selector on Deep, with
/// the search field below them.
class _HomeHeader extends StatelessWidget {
  const _HomeHeader({
    required this.areaLabel,
    required this.onChooseArea,
    required this.caption,
  });

  final String? areaLabel;
  final VoidCallback onChooseArea;

  /// "Demo content", in demo builds only.
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final light = Theme.of(context);
    return Theme(
      data: AppTheme.dark(),
      child: Builder(
        builder: (context) => DecoratedBox(
          decoration: const BoxDecoration(
            color: ThanawiaPalette.deep,
            borderRadius: BorderRadius.vertical(
              bottom: Radius.circular(AppRadii.large),
            ),
          ),
          child: _Centered(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.pageMargin,
                0,
                AppSpacing.pageMargin,
                AppSpacing.s16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _BrandBar(areaLabel: areaLabel, onChooseArea: onChooseArea),
                  if (caption != null)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.s4),
                      child: Text(caption!, style: context.appText.caption),
                    ),
                  const SizedBox(height: AppSpacing.s12),
                  // The search field stays a white field on the Deep header.
                  Theme(
                    data: light,
                    child: AppSearchField(
                      hintText: l10n.searchPlaceholder,
                      shortHintText: l10n.searchPlaceholderShort,
                      semanticLabel: l10n.searchA11y,
                      // Opens Explore with the keyboard up (H-4).
                      onTap: () => context.go(
                        RoutePaths.explore(focusSearchField: true),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The brand mark and the location selector (S04 §4.1). When both do not fit
/// on one line, the selector wraps below the brand mark, left-aligned; the area
/// name is never truncated.
class _BrandBar extends StatelessWidget {
  const _BrandBar({required this.areaLabel, required this.onChooseArea});

  final String? areaLabel;
  final VoidCallback onChooseArea;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final label = areaLabel;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                header: true,
                child: ThanawiaLogo(width: 132, semanticLabel: l10n.appTitle),
              ),
            ],
          ),
        ),
        AppPressable(
          onTap: onChooseArea,
          semanticLabel: label == null
              ? l10n.homeAreaChoose
              : l10n.homeAreaA11y(label),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s8,
              vertical: AppSpacing.s12,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.location_on_outlined,
                  size: 20,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: AppSpacing.s4),
                Flexible(
                  child: Text(
                    label ?? l10n.homeAreaChoose,
                    style: context.appText.labelLarge,
                  ),
                ),
                const SizedBox(width: AppSpacing.s4),
                Icon(
                  Icons.expand_more,
                  size: 20,
                  color: context.appColors.textPrimary,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
