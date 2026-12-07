import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/number_format.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/catalog/subject_scope.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/tokens/app_text_scale.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_chips.dart';
import 'package:thanawia/design_system/widgets/app_location_picker.dart';
import 'package:thanawia/design_system/widgets/app_selector.dart';
import 'package:thanawia/design_system/widgets/app_sheet.dart';
import 'package:thanawia/display/display_providers.dart';
import 'package:thanawia/display/location_choices.dart';
import 'package:thanawia/features/explore/presentation/explore_notifier.dart';
import 'package:thanawia/features/explore/presentation/explore_state.dart';
import 'package:thanawia/features/explore/presentation/filter_draft_notifier.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

/// Opens the Filter sheet (S05 §4.7, S06). Changes are a draft until "Show {n}
/// teachers"; closing, a scrim tap, Android back or a swipe down discard them.
Future<void> showFilterSheet(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return showAppModalSheet<void>(
    context: context,
    title: l10n.filtersTitle,
    closeLabel: l10n.closeFilters,
    bodyBuilder: (_) => const _FilterBody(),
    footerBuilder: (_) => const _FilterFooter(),
  );
}

class _FilterBody extends ConsumerWidget {
  const _FilterBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final formatters = ref.watch(displayFormattersProvider);
    final reference = ref.watch(
      exploreNotifierProvider.select((s) => s.reference),
    );
    final teachers = ref.watch(
      exploreNotifierProvider.select((s) => s.isTeachers),
    );
    final draft = ref.watch(filterDraftProvider.select((s) => s.draft));
    final hasStudies = ref.watch(
      exploreNotifierProvider.select((s) => s.study != null),
    );
    final scoped = ref.watch(subjectScopeProvider);
    final trackId = ref.watch(
      exploreNotifierProvider.select((s) => s.study?.trackId),
    );
    final defaultGrade = ref.watch(
      exploreNotifierProvider.select((s) => s.defaultGradeId),
    );
    final notifier = ref.read(filterDraftProvider.notifier);
    if (reference == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasStudies)
          _Group(
            title: l10n.filterGroupStudies,
            note: l10n.studiesOnlyNote,
            chips: [
              AppChoiceChip(
                label: l10n.studiesOnlyChip,
                selected: draft.studiesOnly,
                onTap: notifier.toggleStudiesOnly,
              ),
            ],
          ),
        _SubjectGroup(
          options: reference.subjects,
          selected: draft.subjects,
          // The student's track narrows the list while the filter is on the
          // student's own grade; any subject can still be shown.
          scope: scoped && draft.gradeId == defaultGrade
              ? subjectsOfTrack(trackId, reference.trackSubjects)
              : null,
          onToggle: notifier.toggleSubject,
        ),
        _Group(
          title: l10n.filterGroupGrade,
          chips: [
            AppChoiceChip(
              label: l10n.allGrades,
              selected: draft.gradeId == null,
              singleChoice: true,
              onTap: () => notifier.selectGrade(null),
            ),
            for (final option in reference.grades)
              AppChoiceChip(
                label: option.label,
                selected: draft.gradeId == option.value,
                singleChoice: true,
                onTap: () => notifier.selectGrade(option.value),
              ),
          ],
        ),
        _AreaSelector(
          options: reference.areas,
          selected: draft.areaId,
          onChanged: notifier.selectArea,
        ),
        if (teachers) ...[
          _Group(
            title: l10n.filterGroupMode,
            chips: [
              for (final mode in modeChoices)
                AppChoiceChip(
                  label: formatters.modeLabel({mode}),
                  selected: draft.modes.contains(mode),
                  onTap: () => notifier.toggleMode(mode),
                ),
            ],
          ),
          _Group(
            title: l10n.filterGroupMaxPrice,
            note: l10n.maxPriceNote,
            chips: [
              AppChoiceChip(
                label: l10n.priceAny,
                selected: draft.maxPrice == null,
                singleChoice: true,
                onTap: () => notifier.selectMaxPrice(null),
              ),
              for (final pounds in maxPriceChoices)
                AppChoiceChip(
                  label: l10n.priceAmount(
                    formatPoundsAmount(Money.pounds(pounds)),
                  ),
                  selected: draft.maxPrice == Money.pounds(pounds),
                  singleChoice: true,
                  onTap: () => notifier.selectMaxPrice(Money.pounds(pounds)),
                ),
            ],
          ),
        ],
        _Group(
          title: l10n.filterGroupDay,
          chips: [
            for (final day in Weekday.values)
              AppChoiceChip(
                label: formatters.weekday(day),
                selected: draft.days.contains(day),
                onTap: () => notifier.toggleDay(day),
              ),
          ],
        ),
      ],
    );
  }
}

/// A titled group of chips. The title is a heading, and the chips announce
/// "selected"; single-choice groups read like radio groups (S05 §8).
/// The subject chips: the student's own first. Subjects outside the track are
/// one tap away, and a chosen one is always shown.
class _SubjectGroup extends StatefulWidget {
  const _SubjectGroup({
    required this.options,
    required this.selected,
    required this.scope,
    required this.onToggle,
  });

  final List<ChoiceOption<SubjectId>> options;
  final Set<SubjectId> selected;

  /// The track's subjects; `null` lists them all.
  final Set<SubjectId>? scope;
  final ValueChanged<SubjectId> onToggle;

  @override
  State<_SubjectGroup> createState() => _SubjectGroupState();
}

class _SubjectGroupState extends State<_SubjectGroup> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scope = widget.scope;
    final outside =
        scope != null && widget.options.any((o) => !scope.contains(o.value));
    final visible = [
      for (final o in widget.options)
        if (scope == null ||
            _showAll ||
            scope.contains(o.value) ||
            widget.selected.contains(o.value))
          o,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Group(
          title: l10n.filterGroupSubject,
          chips: [
            for (final option in visible)
              AppChoiceChip(
                label: option.label,
                selected: widget.selected.contains(option.value),
                onTap: () => widget.onToggle(option.value),
              ),
          ],
        ),
        if (outside)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.s16),
            child: AppTextLink(
              label: _showAll ? l10n.showMySubjects : l10n.showAllSubjects,
              onPressed: () => setState(() => _showAll = !_showAll),
            ),
          ),
      ],
    );
  }
}

/// The filter's area: one field that opens the two-level location picker, with
/// "All areas" above the governorates. The choice is part of the filter draft;
/// it never changes the student's saved area.
class _AreaSelector extends ConsumerWidget {
  const _AreaSelector({
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final List<ChoiceOption<AreaId>> options;
  final AreaId? selected;
  final ValueChanged<AreaId?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final current = options.where((o) => o.value == selected).firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The selector's own label says "Area", so no second heading.
          AppSelectorField(
            label: l10n.filterGroupArea,
            value: current?.label ?? l10n.allAreas,
            semanticLabel:
                '${l10n.filterGroupArea}: '
                '${current?.label ?? l10n.allAreas}',
            onTap: () => unawaited(() async {
              ref.read(refreshPlacesProvider)();
              // A sentinel for "All areas": a null result means the sheet was
              // dismissed and nothing changes.
              final chosen = await showAppModalSheet<String>(
                context: context,
                title: l10n.chooseAreaTitle,
                closeLabel: l10n.closeAreaOptions,
                fillHeight: true,
                bodyBuilder: (_) => Consumer(
                  builder: (context, ref, _) => AppLocationPicker(
                    view: ref.watch(locationViewProvider(selected)),
                    labels: locationPickerLabels(l10n, allAreas: true),
                    selectedKey: selected?.value,
                    onSelected: (key) => Navigator.of(context).pop(key),
                    onAll: () => Navigator.of(context).pop(_allAreasKey),
                    onRetry: ref.read(refreshPlacesProvider),
                  ),
                ),
              );
              if (chosen == null) return;
              onChanged(chosen == _allAreasKey ? null : AreaId(chosen));
            }()),
          ),
        ],
      ),
    );
  }
}

const String _allAreasKey = '__all_areas__';

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.chips, this.note});

  final String title;
  final List<Widget> chips;
  final String? note;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: context.appText.titleMedium),
          ),
          const SizedBox(height: AppSpacing.s8),
          Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s4,
            children: chips,
          ),
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s8),
              child: Text(
                note!,
                style: context.appText.bodyMedium.copyWith(
                  color: context.appColors.textSecondary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// "Reset" and "Show {n} teachers". Side by side, or stacked with the primary
/// button on top below 380 dp and at large text (S05 §4.7).
class _FilterFooter extends ConsumerWidget {
  const _FilterFooter();

  static const double _stackBelowWidth = 380;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final teachers = ref.watch(
      exploreNotifierProvider.select((s) => s.isTeachers),
    );
    final count = ref.watch(filterDraftProvider.select((s) => s.count));
    final notifier = ref.read(filterDraftProvider.notifier);

    final (String label, bool enabled) = switch (count) {
      DraftCountKnown(count: 0) => (
        teachers ? l10n.noMatchingTeachers : l10n.noMatchingCenters,
        false,
      ),
      DraftCountKnown(:final count) => (
        teachers
            ? l10n.showResultsTeachers(count)
            : l10n.showResultsCenters(count),
        true,
      ),
      DraftCountLoading() => (l10n.countingResults, false),
      DraftCountFailed() => (l10n.showResultsUnknown, true),
    };

    final show = AppPrimaryButton(
      label: label,
      expand: true,
      onPressed: enabled
          ? () {
              notifier.apply();
              Navigator.of(context).pop();
            }
          : null,
    );
    final reset = AppSecondaryButton(
      label: l10n.reset,
      expand: true,
      onPressed: notifier.reset,
    );
    final stacked =
        MediaQuery.sizeOf(context).width < _stackBelowWidth ||
        AppTextScale.isLarge(context);
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          show,
          const SizedBox(height: AppSpacing.s12),
          reset,
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: reset),
        const SizedBox(width: AppSpacing.s12),
        Expanded(flex: 2, child: show),
      ],
    );
  }
}
