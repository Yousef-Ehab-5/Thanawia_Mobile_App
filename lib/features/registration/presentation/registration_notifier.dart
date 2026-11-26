import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/booking/group_directory_repository.dart';
import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/data/registration/registration_repository.dart';
import 'package:thanawia/data/registration/registration_rules.dart';
import 'package:thanawia/display/display_providers.dart';

/// Which registration flow: a new one at [centerId], or the edit of
/// [registrationId] (a pending application or one returned for correction).
final class RegistrationRequest with ValueEquality {
  const RegistrationRequest(this.centerId, [this.registrationId]);

  final CenterId centerId;
  final RegistrationId? registrationId;

  @override
  List<Object?> get props => [centerId, registrationId];
}

/// What the student has typed.
final class RegistrationValues {
  const RegistrationValues({
    this.studentName = '',
    this.guardianName = '',
    this.guardianPhone = '',
    this.studentPhone = '',
    this.school = '',
    this.note = '',
    this.consent = false,
  });

  final String studentName;
  final String guardianName;
  final String guardianPhone;
  final String studentPhone;
  final String school;
  final String note;
  final bool consent;

  RegistrationValues copyWith({
    String? studentName,
    String? guardianName,
    String? guardianPhone,
    String? studentPhone,
    String? school,
    String? note,
    bool? consent,
  }) => RegistrationValues(
    studentName: studentName ?? this.studentName,
    guardianName: guardianName ?? this.guardianName,
    guardianPhone: guardianPhone ?? this.guardianPhone,
    studentPhone: studentPhone ?? this.studentPhone,
    school: school ?? this.school,
    note: note ?? this.note,
    consent: consent ?? this.consent,
  );
}

sealed class RegistrationFlowState {
  const RegistrationFlowState();
}

final class RegistrationFlowLoading extends RegistrationFlowState {
  const RegistrationFlowLoading();
}

final class RegistrationFlowFailed extends RegistrationFlowState {
  const RegistrationFlowFailed({required this.offline});

  final bool offline;
}

/// The form, or its result.
final class RegistrationFlowReady extends RegistrationFlowState {
  const RegistrationFlowReady({
    required this.centerName,
    required this.policy,
    required this.studySummary,
    required this.values,
    this.editing,
    this.blockedReason,
    this.issues = const {},
    this.submitting = false,
    this.message,
    this.done,
  });

  final String centerName;
  final RegistrationPolicy policy;
  final String? studySummary;
  final RegistrationValues values;

  /// The registration being edited, if any.
  final Registration? editing;

  /// Why a new registration can't be sent now (window closed, already
  /// registered, limit reached), or `null`.
  final String? blockedReason;
  final Map<FormField, String> issues;
  final bool submitting;

  /// A refusal or failure to show above the button.
  final String? message;

  /// Set once the registration was sent: the success page shows it.
  final Registration? done;

  RegistrationFlowReady copyWith({
    RegistrationValues? values,
    Map<FormField, String>? issues,
    bool? submitting,
    String? message,
    bool clearMessage = false,
    Registration? done,
  }) => RegistrationFlowReady(
    centerName: centerName,
    policy: policy,
    studySummary: studySummary,
    values: values ?? this.values,
    editing: editing,
    blockedReason: blockedReason,
    issues: issues ?? this.issues,
    submitting: submitting ?? this.submitting,
    message: clearMessage ? null : (message ?? this.message),
    done: done ?? this.done,
  );
}

final registrationFlowProvider = NotifierProvider.autoDispose
    .family<RegistrationNotifier, RegistrationFlowState, RegistrationRequest>(
      RegistrationNotifier.new,
    );

/// The registration form's ViewModel (R3, prototype): loads the center's
/// settings and the student's standing, validates through the repository and
/// reports the result in plain words.
class RegistrationNotifier extends Notifier<RegistrationFlowState> {
  RegistrationNotifier(this.request);

  final RegistrationRequest request;
  late final String _key =
      'reg-${ref.read(clockProvider).now().microsecondsSinceEpoch}';

  @override
  RegistrationFlowState build() {
    unawaited(_load());
    return const RegistrationFlowLoading();
  }

  Future<void> retry() async {
    state = const RegistrationFlowLoading();
    await _load();
  }

  Future<void> _load() async {
    // Read once, before any wait (the notifier may be disposed meanwhile).
    final registrations = ref.read(registrationRepositoryProvider);
    final directory = ref.read(groupDirectoryRepositoryProvider);
    final overview = await registrations.overview(request.centerId);
    final names = await directory.centerNames();
    Registration? editing;
    final editId = request.registrationId;
    if (editId != null) {
      final got = await registrations.get(editId);
      if (got case Ok(:final value)) editing = value;
    }
    if (!ref.mounted) return;
    switch (overview) {
      case Err(:final failure):
        state = RegistrationFlowFailed(offline: failure is OfflineFailure);
      case Ok(:final value):
        final centerName = switch (names) {
          Ok(value: final n) => n[request.centerId] ?? 'this center',
          Err() => 'this center',
        };
        String? blocked;
        if (editing == null) {
          blocked = _blocked(value);
        }
        final form = editing?.form;
        state = RegistrationFlowReady(
          centerName: centerName,
          policy: value.policy,
          studySummary: ref.read(studySummaryProvider),
          editing: editing,
          blockedReason: blocked,
          values: RegistrationValues(
            studentName: form?.studentName ?? '',
            guardianName: form?.guardianName ?? '',
            guardianPhone: form?.guardianPhone ?? '',
            studentPhone: form?.studentPhone ?? '',
            school: form?.school ?? '',
            note: form?.note ?? '',
            consent: editing != null,
          ),
        );
    }
  }

  String? _blocked(RegistrationOverview o) {
    if (!o.policy.enabled) {
      return 'Online registration isn\'t available for this center yet.';
    }
    if (o.active != null) {
      return 'You already have a registration at this center for '
          '${o.policy.year.label}.';
    }
    if (o.allowance.exhausted) {
      return 'You have used all your submissions for this year. Ask the '
          'center to allow another one.';
    }
    return null;
  }

  void setValues(RegistrationValues values) {
    final s = state;
    if (s is RegistrationFlowReady && !s.submitting) {
      state = s.copyWith(values: values, clearMessage: true);
    }
  }

  Future<void> submit() async {
    final s = state;
    if (s is! RegistrationFlowReady || s.submitting) return;
    final repo = ref.read(registrationRepositoryProvider);
    final clock = ref.read(clockProvider);
    final prefs = await ref.read(studentPreferencesProvider.future);
    if (!ref.mounted) return;
    final grade = prefs.gradeId;
    final area = prefs.areaId;
    final system = prefs.systemChoice;
    if (grade == null || area == null || system == null) {
      state = s.copyWith(
        message: 'Complete your study details in Profile first.',
      );
      return;
    }
    if (!s.values.consent) {
      state = s.copyWith(
        issues: const {},
        message: 'Please agree to share the form with the center.',
      );
      return;
    }
    state = s.copyWith(submitting: true, clearMessage: true, issues: const {});
    final v = s.values;
    final form = RegistrationForm(
      studentName: v.studentName,
      gradeId: grade,
      systemChoice: system,
      trackId: prefs.trackId,
      areaId: area,
      guardianName: v.guardianName,
      guardianPhone: v.guardianPhone,
      studentPhone: v.studentPhone,
      school: v.school,
      note: v.note,
    );
    final editing = s.editing;
    final Result<RegistrationOutcome> result;
    if (editing != null) {
      result = editing.correctionRequested
          ? await repo.resubmitForReview(editing.id, form)
          : await repo.edit(editing.id, form);
    } else {
      result = await repo.submit(
        RegistrationSubmission(
          centerId: request.centerId,
          form: form,
          consent: ConsentRecord(
            textVersion: 'prototype-1',
            givenAt: clock.now(),
          ),
          idempotencyKey: _key,
        ),
      );
    }
    if (!ref.mounted) return;
    switch (result) {
      case Err():
        state = s.copyWith(
          submitting: false,
          message: 'We couldn\'t send it. Check your connection and try again.',
        );
      case Ok(:final value):
        switch (value) {
          case RegistrationAccepted(:final registration):
            ref.read(dataRevisionProvider.notifier).changed();
            state = s.copyWith(submitting: false, done: registration);
          case RegistrationRefused(:final reason, :final issues):
            state = s.copyWith(
              submitting: false,
              issues: {for (final i in issues) i.field: _issueText(i)},
              message: issues.isNotEmpty
                  ? 'Please fix the fields marked below.'
                  : _refusalText(reason),
            );
        }
    }
  }

  String _issueText(FormIssue i) => switch ((i.field, i.kind)) {
    (FormField.studentName, _) => 'Enter the student\'s full name.',
    (FormField.guardianName, _) => 'Enter the guardian\'s name.',
    (FormField.guardianPhone, IssueKind.required) =>
      'Enter the guardian\'s mobile number.',
    (FormField.guardianPhone, _) =>
      'Enter an Egyptian mobile number, like 01012345678.',
    (FormField.studentPhone, _) =>
      'Enter an Egyptian mobile number, like 01012345678, or leave it empty.',
    (FormField.study, _) =>
      'Complete your study details in Profile, then try again.',
    (FormField.area, _) => 'Choose your area in Profile.',
    (FormField.school, _) => 'That school name is too long.',
    (FormField.note, _) => 'That note is too long (300 characters at most).',
  };

  String _refusalText(RegistrationRefusal r) => switch (r) {
    RegistrationRefusal.centerNotEnabled =>
      'Online registration isn\'t available for this center yet.',
    RegistrationRefusal.windowClosed => 'Registration is closed right now.',
    RegistrationRefusal.alreadyActive =>
      'You already have a registration at this center for this year.',
    RegistrationRefusal.submissionLimitReached =>
      'You have used all your submissions for this year.',
    RegistrationRefusal.consentMissing =>
      'Please agree to share the form with the center.',
    RegistrationRefusal.versionConflict =>
      'The center is reviewing a different version. Reload and try again.',
    _ => 'We couldn\'t send your registration. Please try again.',
  };
}
