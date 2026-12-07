import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/profile/study_draft.dart' show StudyField;
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_action_bar.dart';
import 'package:thanawia/design_system/widgets/app_action_bar_placement.dart';
import 'package:thanawia/design_system/widgets/app_chips.dart';
import 'package:thanawia/design_system/widgets/app_detail_bar.dart';
import 'package:thanawia/design_system/widgets/app_loading.dart';
import 'package:thanawia/design_system/widgets/app_location_picker.dart';
import 'package:thanawia/design_system/widgets/app_selector.dart';
import 'package:thanawia/design_system/widgets/app_sheet.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/display/location_choices.dart';
import 'package:thanawia/display/study_form.dart';
import 'package:thanawia/features/onboarding/presentation/study_form_notifier.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

/// Onboarding (S03) and Study preferences (S03b): one form, two entry points
/// (S03 §4). Field order: **Grade → Education system → Academic track → Area**.
///
/// This View renders [StudyFormState] and forwards taps to [StudyFormNotifier]
/// (ADR-001). It formats nothing and decides nothing: which options exist, what
/// is cleared when an answer changes, and whether the details can be saved are
/// all in the ViewModel and the pure rules behind it. It never selects a system
/// or a track for the student.
class StudyFormScreen extends ConsumerStatefulWidget {
  const StudyFormScreen({required this.mode, super.key});

  final StudyFormMode mode;

  @override
  ConsumerState<StudyFormScreen> createState() => _StudyFormScreenState();
}

class _StudyFormScreenState extends ConsumerState<StudyFormScreen> {
  /// Where the action bar is, so a failure message floats above it (D-1).
  final ActionBarAnchor _anchor = ActionBarAnchor();

  /// One focus target per field: after a failed Continue, the first missing
  /// field takes the focus (S03 §6.3).
  final Map<StudyField, FocusNode> _focus = {
    for (final field in StudyField.values)
      field: FocusNode(debugLabel: 'study-${field.name}'),
  };

  StudyFormMode get _mode => widget.mode;

  StudyFormNotifier get _notifier =>
      ref.read(studyFormProvider(_mode).notifier);

  @override
  void dispose() {
    for (final node in _focus.values) {
      node.dispose();
    }
    super.dispose();
  }

  void _announce(String? message) {
    if (message == null) return;
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        message,
        Directionality.of(context),
      ),
    );
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(RoutePaths.homePath);
    }
  }

  Future<void> _submit() async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final result = await _notifier.submit();
    if (!mounted) return;
    switch (result.kind) {
      case StudySubmitKind.invalid:
        _announce(result.announcement);
        final first = result.firstMissing;
        if (first != null) {
          final node = _focus[first]!;
          node.requestFocus();
          final target = node.context;
          if (target != null && target.mounted) {
            unawaited(Scrollable.ensureVisible(target, alignment: 0.1));
          }
        }
      case StudySubmitKind.failed:
        // Above the action bar, so Continue / Save changes can be pressed again
        // at once (D-1).
        showAppSnackBar(
          messenger,
          l10n.studyPreferencesSaveFailed,
          above: _anchor,
        );
      case StudySubmitKind.saved:
        // Onboarding: the gate sees complete details and moves on to the page
        // the student was heading for. Study preferences: back, with a message.
        if (_mode == StudyFormMode.edit) {
          // The message belongs to the screen we go back to, so it is not tied
          // to this screen's bar (and opening Study preferences again clears it).
          showAppSnackBar(messenger, l10n.studyPreferencesUpdated);
          _back();
        }
      case StudySubmitKind.ignored:
        break;
    }
  }

  Future<void> _chooseArea(StudyFormData data) async {
    final l10n = AppLocalizations.of(context);
    final key = data.areaKey;
    final current = key == null ? null : AreaId(key);
    ref.read(refreshPlacesProvider)();
    final chosen = await showAppModalSheet<String>(
      context: context,
      title: l10n.chooseAreaTitle,
      closeLabel: l10n.closeAreaOptions,
      fillHeight: true,
      bodyBuilder: (_) => Consumer(
        builder: (context, ref, _) => AppLocationPicker(
          view: ref.watch(locationViewProvider(current)),
          labels: locationPickerLabels(l10n),
          selectedKey: key,
          onSelected: (chosen) => Navigator.of(context).pop(chosen),
          onRetry: ref.read(refreshPlacesProvider),
        ),
      ),
    );
    if (chosen == null || !mounted) return;
    _notifier.selectArea(chosen);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(studyFormProvider(_mode));
    final data = state.data;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            if (_mode == StudyFormMode.edit)
              AppDetailBar(
                backLabel: l10n.back,
                onBack: _back,
                title: l10n.studyPreferencesTitle,
              ),
            Expanded(
              child: data == null
                  ? _loading(l10n)
                  : AppActionBarPlacement(
                      anchor: _anchor,
                      bar: AppActionBar(
                        primary: AppBarAction(
                          label: _mode == StudyFormMode.onboarding
                              ? l10n.continueAction
                              : l10n.saveChangesAction,
                          loading: state.saving,
                          onPressed: state.saving
                              ? null
                              : () => unawaited(_submit()),
                        ),
                      ),
                      contentBuilder: (context, barAtEnd) => ListView(
                        padding: EdgeInsets.zero,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.pageMargin,
                              0,
                              AppSpacing.pageMargin,
                              AppSpacing.sectionGap,
                            ),
                            child: Align(
                              alignment: Alignment.topCenter,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: AppSpacing.maxContentWidth,
                                ),
                                child: _content(context, l10n, state, data),
                              ),
                            ),
                          ),
                          ?barAtEnd,
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _loading(AppLocalizations l10n) => ListView(
    padding: const EdgeInsets.all(AppSpacing.pageMargin),
    children: [
      AppLoadingRegion(
        semanticLabel: l10n.loadingStudyA11y,
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppSkeleton(width: 240, height: 32),
            SizedBox(height: AppSpacing.s16),
            AppSkeleton(height: 16),
            SizedBox(height: AppSpacing.sectionGap),
            AppSkeleton(width: 120, height: 24),
            SizedBox(height: AppSpacing.s12),
            AppSkeleton(height: 36),
            SizedBox(height: AppSpacing.sectionGap),
            AppSkeleton(width: 160, height: 24),
            SizedBox(height: AppSpacing.s12),
            AppSkeleton(height: 36),
          ],
        ),
      ),
    ],
  );

  Widget _content(
    BuildContext context,
    AppLocalizations l10n,
    StudyFormState state,
    StudyFormData data,
  ) {
    final text = context.appText;
    final colors = context.appColors;
    final saving = state.saving;
    final onboarding = _mode == StudyFormMode.onboarding;

    Widget chips(
      List<StudyChoiceData> choices,
      void Function(String key) onChoose,
    ) => Wrap(
      spacing: AppSpacing.s8,
      runSpacing: AppSpacing.s8,
      children: [
        for (final choice in choices)
          AppChoiceChip(
            label: choice.label,
            selected: choice.selected,
            singleChoice: true,
            onTap: saving ? null : () => onChoose(choice.key),
          ),
      ],
    );

    Widget section(StudyField field, String heading, List<Widget> children) =>
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sectionGap),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Focus(
                focusNode: _focus[field],
                child: Semantics(
                  header: true,
                  child: Text(heading, style: text.titleMedium),
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              ...children,
            ],
          ),
        );

    Widget caption(String message) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.s8),
      child: Text(
        message,
        style: text.bodyMedium.copyWith(color: colors.textSecondary),
      ),
    );

    Widget hint(String message) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.s8),
      child: Semantics(
        liveRegion: true,
        child: Text(message, style: text.bodyMedium),
      ),
    );

    Widget error(String message) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.s8),
      child: Semantics(
        liveRegion: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: Icon(
                Icons.error_outline,
                size: 20,
                color: Theme.of(context).colorScheme.error,
              ),
            ),
            const SizedBox(width: AppSpacing.s8),
            Expanded(
              child: Text(
                message,
                style: text.bodyMedium.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.s16),
        if (state.showDemoCaption)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.s8),
            child: Text(l10n.demoContentCaption, style: text.caption),
          ),
        if (onboarding) ...[
          Semantics(
            header: true,
            child: Text(l10n.onboardingTitle, style: text.display),
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            l10n.onboardingIntro,
            style: text.bodyLarge.copyWith(color: colors.textSecondary),
          ),
        ],
        if (data.banner != null) ...[
          const SizedBox(height: AppSpacing.s16),
          AppMessageBanner(message: data.banner!, tone: AppBannerTone.warning),
        ],
        section(StudyField.grade, l10n.gradeHeading, [
          chips(
            data.gradeChoices,
            (key) => _announce(_notifier.selectGrade(key)),
          ),
          if (data.gradeError != null) error(data.gradeError!),
        ]),
        section(StudyField.system, l10n.systemHeading, [
          chips(
            data.systemChoices,
            (key) => _announce(_notifier.selectSystem(key)),
          ),
          // Onboarding only: on Study preferences the caption would repeat the
          // name of the screen it is on (D-3).
          if (onboarding) caption(l10n.systemChangeLaterCaption),
          if (data.systemHint != null) hint(data.systemHint!),
          if (data.systemError != null) error(data.systemError!),
        ]),
        if (data.showTrackSection)
          section(StudyField.track, l10n.trackHeading, [
            chips(data.trackChoices, _notifier.selectTrack),
            if (data.trackHint != null) hint(data.trackHint!),
            if (data.trackError != null) error(data.trackError!),
          ])
        else if (data.noTrackNote != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sectionGap),
            child: Focus(
              focusNode: _focus[StudyField.track],
              child: Text(
                data.noTrackNote!,
                style: text.bodyMedium.copyWith(color: colors.textSecondary),
              ),
            ),
          ),
        section(StudyField.area, l10n.areaHeading, [
          AppSelectorField(
            label: l10n.areaHeading,
            value: data.areaValue,
            semanticLabel: data.areaSemanticLabel,
            isPlaceholder: data.areaIsPlaceholder,
            onTap: saving ? null : () => unawaited(_chooseArea(data)),
          ),
          if (data.areaError != null) error(data.areaError!),
        ]),
        const SizedBox(height: AppSpacing.sectionGap),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: Icon(
                Icons.info_outline,
                size: 20,
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(width: AppSpacing.s8),
            Expanded(
              child: Text(
                state.savedToAccount
                    ? l10n.privacyInAccount
                    : l10n.privacyOnDevice,
                style: text.caption.copyWith(color: colors.textSecondary),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
