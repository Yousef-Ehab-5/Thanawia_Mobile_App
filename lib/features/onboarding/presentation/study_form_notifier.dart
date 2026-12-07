import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/data/profile/study_draft.dart' as rules;
import 'package:thanawia/data/profile/study_draft.dart'
    show StudyField, StudyHint;
import 'package:thanawia/data/profile/study_rules.dart';
import 'package:thanawia/display/display_providers.dart';
import 'package:thanawia/display/study_form.dart';

/// Which of the two screens that share the form (S03 §4).
enum StudyFormMode {
  /// S03: first run, or saved details that are incomplete or invalid. No back
  /// button; the primary action is "Continue".
  onboarding,

  /// S03b: "Study preferences", opened from the Profile tab. Back discards the
  /// draft; the primary action is "Save changes".
  edit,
}

/// The form's state (S03 §5–§8). The draft lives here as a [StudentPreferences];
/// [data] is what the View shows, built from it by one function.
final class StudyFormState with ValueEquality {
  const StudyFormState({
    required this.loading,
    required this.draft,
    this.data,
    this.saving = false,
    this.showErrors = false,
    this.hint = StudyHint.none,
    this.recovery = StudyRecovery.none,
    this.showDemoCaption = false,
    this.savedToAccount = false,
  });

  const StudyFormState.loading()
    : this(loading: true, draft: const StudentPreferences());

  /// The saved details are being read (a brief neutral state, no network).
  final bool loading;
  final StudentPreferences draft;

  /// `null` while [loading].
  final StudyFormData? data;

  /// Continue / Save is writing: the form is not editable meanwhile.
  final bool saving;

  /// A Continue / Save failed validation: show the inline errors.
  final bool showErrors;
  final StudyHint hint;

  /// What reading the saved details found, for the recovery notice (onboarding
  /// only).
  final StudyRecovery recovery;

  /// Builds with demo listings show "Demo content" at the top, as Home does.
  final bool showDemoCaption;

  /// Whether saving writes to the signed-in account rather than only to this
  /// device, so the privacy line says what really happens.
  final bool savedToAccount;

  @override
  List<Object?> get props => [
    loading,
    draft,
    data,
    saving,
    showErrors,
    hint,
    recovery,
    showDemoCaption,
    savedToAccount,
  ];
}

/// How a Continue / Save ended.
enum StudySubmitKind { saved, invalid, failed, ignored }

final class StudySubmitResult {
  const StudySubmitResult(this.kind, {this.firstMissing, this.announcement});

  final StudySubmitKind kind;

  /// For [StudySubmitKind.invalid]: the first missing field in screen order, to
  /// take the focus.
  final StudyField? firstMissing;

  /// For [StudySubmitKind.invalid]: the errors, for the screen reader.
  final String? announcement;
}

/// The form's ViewModel (ADR-001, S03 §10): holds the draft, applies the S03 §7
/// rules through `study_draft.dart`, and saves through `studentPreferencesProvider`
/// (persist first, then publish). It never selects a system or a track for the
/// student, and never saves a draft that is not complete and valid.
final studyFormProvider = NotifierProvider.autoDispose
    .family<StudyFormNotifier, StudyFormState, StudyFormMode>(
      StudyFormNotifier.new,
    );

class StudyFormNotifier extends Notifier<StudyFormState> {
  StudyFormNotifier(this.mode);

  final StudyFormMode mode;

  StudentPreferences _draft = const StudentPreferences();
  StudyHint _hint = StudyHint.none;
  StudyRecovery _recovery = StudyRecovery.none;
  bool _showErrors = false;
  bool _saving = false;
  bool _loaded = false;

  @override
  StudyFormState build() {
    // The lists are the database's and may arrive after the form opens.
    ref.listen(studyCatalogProvider, (_, _) => _publish());
    scheduleMicrotask(_load);
    return const StudyFormState.loading();
  }

  StudyCatalog get _catalog => ref.read(studyCatalogProvider);

  Future<void> _load() async {
    StudentPreferences saved;
    try {
      saved = await ref.read(studentPreferencesProvider.future);
    } on Object {
      saved = const StudentPreferences();
    }
    if (!ref.mounted) return;
    _draft = saved;
    _recovery = mode == StudyFormMode.onboarding
        ? ref.read(studentPreferencesProvider.notifier).recovery
        : StudyRecovery.none;
    _loaded = true;
    _publish();
  }

  void _publish() {
    if (!_loaded) return;
    state = StudyFormState(
      loading: false,
      draft: _draft,
      saving: _saving,
      showErrors: _showErrors,
      hint: _hint,
      recovery: _recovery,
      showDemoCaption: ref.read(demoDataActiveProvider),
      savedToAccount: ref.read(accountScopeProvider) != null,
      data: buildStudyForm(
        catalog: _catalog,
        draft: _draft,
        l10n: ref.read(appLocalizationsProvider),
        formatters: ref.read(displayFormattersProvider),
        showErrors: _showErrors,
        hint: _hint,
        recovery: _recovery,
      ),
    );
  }

  bool get _editable => _loaded && !_saving;

  /// The student chose a grade. Returns the announcement for screen readers
  /// (S03 §7.1), or `null` when nothing changed.
  String? selectGrade(String key) {
    if (!_editable) return null;
    final id = gradeFromKey(key);
    final change = rules.selectGrade(_catalog, _draft, id);
    if (change.draft == _draft) return null;
    _draft = change.draft;
    _hint = change.hint;
    _publish();
    return studyHintAnnouncement(
      change.hint,
      ref.read(appLocalizationsProvider),
      gradeName: change.hint == StudyHint.trackOptionsChanged
          ? null
          : _catalog.grade(id)?.name,
    );
  }

  /// The student chose an education system (or "Not decided yet"). Returns the
  /// announcement when the change cleared the track.
  String? selectSystem(String key) {
    if (!_editable) return null;
    final change = rules.selectSystem(_catalog, _draft, systemFromKey(key));
    if (change.draft == _draft) return null;
    _draft = change.draft;
    _hint = change.hint;
    _publish();
    return change.hint == StudyHint.none
        ? null
        : studyHintAnnouncement(
            change.hint,
            ref.read(appLocalizationsProvider),
          );
  }

  void selectTrack(String key) {
    if (!_editable) return;
    final next = rules.selectTrack(_catalog, _draft, trackFromKey(key));
    if (next == _draft) return;
    _draft = next;
    if (_hint == StudyHint.trackOptionsChanged) _hint = StudyHint.none;
    _publish();
  }

  void selectArea(String key) {
    if (!_editable) return;
    final next = rules.selectArea(_catalog, _draft, areaFromKey(key));
    if (next == _draft) return;
    _draft = next;
    _publish();
  }

  /// Continue / Save changes. With something missing: nothing is saved and the
  /// inline errors show (S03 §6.3). With everything valid: persist first, then
  /// publish; a failure keeps the draft.
  Future<StudySubmitResult> submit() async {
    if (!_editable) return const StudySubmitResult(StudySubmitKind.ignored);
    final missing = rules.missingStudyFields(_catalog, _draft);
    if (missing.isNotEmpty || !checkStudy(_catalog, _draft).complete) {
      _showErrors = true;
      _publish();
      return StudySubmitResult(
        StudySubmitKind.invalid,
        firstMissing: missing.isEmpty ? null : missing.first,
        announcement: state.data?.errorAnnouncement,
      );
    }
    _saving = true;
    _publish();
    final failure = await ref
        .read(studentPreferencesProvider.notifier)
        .saveAll(_draft);
    if (!ref.mounted) return const StudySubmitResult(StudySubmitKind.saved);
    _saving = false;
    if (failure != null) {
      _publish();
      return const StudySubmitResult(StudySubmitKind.failed);
    }
    // The saved details are now the truth: no recovery notice any more.
    _recovery = StudyRecovery.none;
    _publish();
    return const StudySubmitResult(StudySubmitKind.saved);
  }
}
