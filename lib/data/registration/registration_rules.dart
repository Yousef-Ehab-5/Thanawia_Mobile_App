import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/data/profile/study_rules.dart';

// The registration rules as pure functions (R3, plan §4.1). The server enforces
// the same rules and is authoritative; these let the app and the demo behave
// identically and be tested without any I/O. Nothing here reads the clock: the
// caller passes `now` and `today`.

/// Why a registration request was refused. Refusals are **normal outcomes**,
/// not failures (ADR-001 amendment A1.3).
enum RegistrationRefusal {
  /// The center does not take registrations in the app (no agreement, RB-16).
  centerNotEnabled,

  /// The registration window is closed.
  windowClosed,

  /// The student already has a pending or confirmed registration for this
  /// center and year.
  alreadyActive,

  /// The center's submission limit is reached: the student can ask the center to
  /// allow another submission (RB-21), never permanently blocked.
  submissionLimitReached,

  /// The form is invalid (see [RegistrationRefused.issues]).
  invalidForm,

  /// The student did not consent to share the form with the center.
  consentMissing,

  /// No such registration for this student.
  notFound,

  /// The registration is not pending.
  notPending,

  /// The registration is not confirmed.
  notConfirmed,

  /// The decision names an older version than the latest (the student edited
  /// meanwhile): nothing is decided on stale data.
  versionConflict,

  /// A correction was requested and has not been resubmitted.
  correctionPending,

  /// A reason or message is required.
  reasonRequired,
}

/// The result of a registration action.
sealed class RegistrationOutcome with ValueEquality {
  const RegistrationOutcome();
}

/// The action was accepted; [registration] is the new state.
final class RegistrationAccepted extends RegistrationOutcome {
  const RegistrationAccepted(this.registration);

  final Registration registration;

  @override
  List<Object?> get props => [registration];
}

/// The action was refused for [reason].
final class RegistrationRefused extends RegistrationOutcome {
  const RegistrationRefused(this.reason, {this.issues = const []});

  final RegistrationRefusal reason;

  /// For [RegistrationRefusal.invalidForm]: what is wrong, field by field.
  final List<FormIssue> issues;

  @override
  List<Object?> get props => [reason, issues];
}

/// A field of the registration form.
enum FormField {
  studentName,
  study,
  area,
  guardianName,
  guardianPhone,
  studentPhone,
  school,
  note,
}

/// What is wrong with a field.
enum IssueKind { required, invalid, tooLong }

/// One problem with the form.
final class FormIssue with ValueEquality {
  const FormIssue(this.field, this.kind);

  final FormField field;
  final IssueKind kind;

  @override
  List<Object?> get props => [field, kind];
}

/// How many submissions a student has used for one center and year.
final class SubmissionAllowance with ValueEquality {
  const SubmissionAllowance({
    required this.used,
    required this.limit,
    required this.granted,
  });

  /// Registrations submitted for this center and year (any status).
  final int used;

  /// The center's configurable limit (RB-21).
  final int limit;

  /// Extra submissions staff allowed (R6).
  final int granted;

  int get total => limit + granted;
  int get remaining => total - used;
  bool get exhausted => remaining <= 0;

  @override
  List<Object?> get props => [used, limit, granted];
}

/// An Egyptian mobile number as `01XXXXXXXXX`, or `null` when [raw] is not one.
/// Accepts spaces and dashes and the `+20` or `0020` prefixes.
String? normalizeEgyptianMobile(String raw) {
  var digits = raw.replaceAll(RegExp(r'[\s\-().]'), '');
  if (digits.startsWith('+20')) {
    digits = '0${digits.substring(3)}';
  } else if (digits.startsWith('0020')) {
    digits = '0${digits.substring(4)}';
  }
  return RegExp(r'^01[0125]\d{8}$').hasMatch(digits) ? digits : null;
}

const int _maxName = 80;
const int _maxSchool = 80;
const int _maxNote = 300;

/// What is wrong with [form] (R3 §3). Empty when it can be submitted. The
/// study details must be complete and valid by the same rules as onboarding
/// (S03): nothing is guessed or substituted.
List<FormIssue> validateRegistrationForm(
  RegistrationForm form,
  StudyCatalog catalog,
) {
  final issues = <FormIssue>[];
  final name = form.studentName.trim();
  if (name.length < 2) {
    issues.add(const FormIssue(FormField.studentName, IssueKind.required));
  } else if (name.length > _maxName) {
    issues.add(const FormIssue(FormField.studentName, IssueKind.tooLong));
  }

  final check = checkStudy(
    catalog,
    StudentPreferences(
      areaId: form.areaId,
      gradeId: form.gradeId,
      systemChoice: form.systemChoice,
      trackId: form.trackId,
    ),
  );
  if (!check.complete || check.clearedAny) {
    issues.add(const FormIssue(FormField.study, IssueKind.invalid));
  }
  if (catalog.area(form.areaId) == null) {
    issues.add(const FormIssue(FormField.area, IssueKind.invalid));
  }

  if (form.guardianName.trim().length < 2) {
    issues.add(const FormIssue(FormField.guardianName, IssueKind.required));
  } else if (form.guardianName.trim().length > _maxName) {
    issues.add(const FormIssue(FormField.guardianName, IssueKind.tooLong));
  }
  if (form.guardianPhone.trim().isEmpty) {
    issues.add(const FormIssue(FormField.guardianPhone, IssueKind.required));
  } else if (normalizeEgyptianMobile(form.guardianPhone) == null) {
    issues.add(const FormIssue(FormField.guardianPhone, IssueKind.invalid));
  }
  final studentPhone = form.studentPhone?.trim();
  if (studentPhone != null &&
      studentPhone.isNotEmpty &&
      normalizeEgyptianMobile(studentPhone) == null) {
    issues.add(const FormIssue(FormField.studentPhone, IssueKind.invalid));
  }
  if ((form.school?.trim().length ?? 0) > _maxSchool) {
    issues.add(const FormIssue(FormField.school, IssueKind.tooLong));
  }
  if ((form.note?.trim().length ?? 0) > _maxNote) {
    issues.add(const FormIssue(FormField.note, IssueKind.tooLong));
  }
  return issues;
}

/// [form] with text trimmed, phones normalized and blank optionals removed: the
/// shape that is saved. Call only on a form that passed
/// [validateRegistrationForm].
RegistrationForm cleanedForm(RegistrationForm form) {
  String? optional(String? value) {
    final text = value?.trim();
    return text == null || text.isEmpty ? null : text;
  }

  final studentPhone = optional(form.studentPhone);
  return RegistrationForm(
    studentName: form.studentName.trim(),
    gradeId: form.gradeId,
    systemChoice: form.systemChoice,
    trackId: form.trackId,
    areaId: form.areaId,
    guardianName: form.guardianName.trim(),
    guardianPhone:
        normalizeEgyptianMobile(form.guardianPhone) ?? form.guardianPhone,
    studentPhone: studentPhone == null
        ? null
        : (normalizeEgyptianMobile(studentPhone) ?? studentPhone),
    school: optional(form.school),
    note: optional(form.note),
  );
}

/// The submissions of [studentId] for [centerId] and [yearId] among
/// [registrations], with the center's limit and the extra staff allowed.
SubmissionAllowance submissionAllowance({
  required Iterable<Registration> registrations,
  required StudentId studentId,
  required CenterId centerId,
  required AcademicYearId yearId,
  required int limit,
  required int granted,
}) => SubmissionAllowance(
  used: registrations
      .where(
        (r) =>
            r.studentId == studentId &&
            r.centerId == centerId &&
            r.yearId == yearId,
      )
      .length,
  limit: limit,
  granted: granted,
);

/// The student's active (pending or confirmed) registration for the center and
/// year, if any. At most one can exist (plan §4.1).
Registration? activeRegistration(
  Iterable<Registration> registrations, {
  required StudentId studentId,
  required CenterId centerId,
  required AcademicYearId yearId,
}) {
  for (final r in registrations) {
    if (r.studentId == studentId &&
        r.centerId == centerId &&
        r.yearId == yearId &&
        r.isActive) {
      return r;
    }
  }
  return null;
}

/// Whether a student may submit a registration now; `null` = allowed.
RegistrationRefusal? checkSubmission({
  required RegistrationPolicy policy,
  required CalendarDate today,
  required Registration? active,
  required SubmissionAllowance allowance,
}) {
  if (!policy.enabled) return RegistrationRefusal.centerNotEnabled;
  if (!policy.isOpenOn(today)) return RegistrationRefusal.windowClosed;
  if (active != null) return RegistrationRefusal.alreadyActive;
  if (allowance.exhausted) return RegistrationRefusal.submissionLimitReached;
  return null;
}

/// A new pending registration (version 1). The caller has already passed
/// [checkSubmission] and [validateRegistrationForm].
Registration newRegistration({
  required RegistrationId id,
  required StudentId studentId,
  required RegistrationSubmission submission,
  required RegistrationPolicy policy,
  required DateTime now,
  bool isDemo = false,
}) => Registration(
  id: id,
  studentId: studentId,
  centerId: submission.centerId,
  yearId: policy.year.id,
  status: RegistrationStatus.pending,
  versions: [
    RegistrationVersion(
      number: 1,
      form: cleanedForm(submission.form),
      savedAt: now,
    ),
  ],
  submittedAt: now,
  consent: submission.consent,
  feeStatus: policy.fee == null ? FeeStatus.notApplicable : FeeStatus.due,
  feeAmount: policy.fee,
  previousId: submission.previousId,
  isDemo: isDemo,
);

/// A pending application edited by the student: **a new version**, status still
/// pending (R3 §6.2). The correction flag is kept until the student resubmits
/// for review.
RegistrationOutcome editPending(
  Registration registration,
  RegistrationForm form,
  StudyCatalog catalog,
  DateTime now,
) {
  if (registration.status != RegistrationStatus.pending) {
    return const RegistrationRefused(RegistrationRefusal.notPending);
  }
  final issues = validateRegistrationForm(form, catalog);
  if (issues.isNotEmpty) {
    return RegistrationRefused(RegistrationRefusal.invalidForm, issues: issues);
  }
  return RegistrationAccepted(
    registration.copyWith(
      versions: [
        ...registration.versions,
        RegistrationVersion(
          number: registration.versionNumber + 1,
          form: cleanedForm(form),
          savedAt: now,
        ),
      ],
    ),
  );
}

/// The student's answer to "return for correction": a new version and the flag
/// cleared (R3 §6.3).
RegistrationOutcome resubmitForReview(
  Registration registration,
  RegistrationForm form,
  StudyCatalog catalog,
  DateTime now,
) {
  if (registration.status != RegistrationStatus.pending) {
    return const RegistrationRefused(RegistrationRefusal.notPending);
  }
  final edited = editPending(registration, form, catalog, now);
  return switch (edited) {
    RegistrationAccepted(:final registration) => RegistrationAccepted(
      registration.copyWith(clearCorrection: true),
    ),
    RegistrationRefused() => edited,
  };
}

/// Staff return an application for correction (R6 §4.1). Names the version
/// seen; a message is required.
RegistrationOutcome returnForCorrection(
  Registration registration, {
  required int version,
  required String message,
}) {
  if (registration.status != RegistrationStatus.pending) {
    return const RegistrationRefused(RegistrationRefusal.notPending);
  }
  if (version != registration.versionNumber) {
    return const RegistrationRefused(RegistrationRefusal.versionConflict);
  }
  if (message.trim().isEmpty) {
    return const RegistrationRefused(RegistrationRefusal.reasonRequired);
  }
  return RegistrationAccepted(
    registration.copyWith(correctionMessage: message.trim()),
  );
}

/// Staff confirm the version they reviewed. Refused on a newer version, while a
/// correction is pending, or when the registration is not pending. **The fee
/// plays no part** (RB-5).
RegistrationOutcome confirmRegistration(
  Registration registration, {
  required int version,
  required DateTime now,
}) {
  if (registration.status != RegistrationStatus.pending) {
    return const RegistrationRefused(RegistrationRefusal.notPending);
  }
  if (version != registration.versionNumber) {
    return const RegistrationRefused(RegistrationRefusal.versionConflict);
  }
  if (registration.correctionRequested) {
    return const RegistrationRefused(RegistrationRefusal.correctionPending);
  }
  return RegistrationAccepted(
    registration.copyWith(
      status: RegistrationStatus.confirmed,
      decidedAt: now,
      decidedVersion: version,
    ),
  );
}

/// Staff reject the version they reviewed, with a reason the student sees.
RegistrationOutcome rejectRegistration(
  Registration registration, {
  required int version,
  required String reason,
  required DateTime now,
}) {
  if (registration.status != RegistrationStatus.pending) {
    return const RegistrationRefused(RegistrationRefusal.notPending);
  }
  if (version != registration.versionNumber) {
    return const RegistrationRefused(RegistrationRefusal.versionConflict);
  }
  if (reason.trim().isEmpty) {
    return const RegistrationRefused(RegistrationRefusal.reasonRequired);
  }
  return RegistrationAccepted(
    registration.copyWith(
      status: RegistrationStatus.rejected,
      decidedAt: now,
      decidedVersion: version,
      decisionReason: reason.trim(),
      endedBy: EndedBy.center,
    ),
  );
}

/// Cancels a pending or confirmed registration. A center must give a reason.
RegistrationOutcome cancelRegistration(
  Registration registration, {
  required EndedBy by,
  required DateTime now,
  String? reason,
}) {
  if (!registration.isActive) {
    return const RegistrationRefused(RegistrationRefusal.notPending);
  }
  if (by == EndedBy.center && (reason == null || reason.trim().isEmpty)) {
    return const RegistrationRefused(RegistrationRefusal.reasonRequired);
  }
  return RegistrationAccepted(
    registration.copyWith(
      status: RegistrationStatus.canceled,
      decidedAt: now,
      decisionReason: reason?.trim(),
      endedBy: by,
    ),
  );
}

/// After confirmation the student may edit **contact fields** directly (R3
/// §6.5): a new version that changes only those fields.
RegistrationOutcome updateContactDetails(
  Registration registration, {
  required DateTime now,
  String? guardianName,
  String? guardianPhone,
  String? studentPhone,
  String? school,
  String? note,
  StudyCatalog? catalog,
}) {
  if (registration.status != RegistrationStatus.confirmed) {
    return const RegistrationRefused(RegistrationRefusal.notConfirmed);
  }
  final next = registration.form.copyWith(
    guardianName: guardianName,
    guardianPhone: guardianPhone,
    studentPhone: studentPhone,
    school: school,
    note: note,
  );
  final issues = validateRegistrationForm(next, catalog ?? bundledStudyCatalog);
  if (issues.isNotEmpty) {
    return RegistrationRefused(RegistrationRefusal.invalidForm, issues: issues);
  }
  return RegistrationAccepted(
    registration.copyWith(
      versions: [
        ...registration.versions,
        RegistrationVersion(
          number: registration.versionNumber + 1,
          form: cleanedForm(next),
          savedAt: now,
        ),
      ],
    ),
  );
}

/// Staff apply a correction the student asked for after confirmation (name,
/// grade, system, track): a new version, audited by the caller (R6 §4.1).
RegistrationOutcome applyRequestedCorrection(
  Registration registration,
  RegistrationForm proposed,
  StudyCatalog catalog,
  DateTime now,
) {
  if (registration.status != RegistrationStatus.confirmed) {
    return const RegistrationRefused(RegistrationRefusal.notConfirmed);
  }
  final issues = validateRegistrationForm(proposed, catalog);
  if (issues.isNotEmpty) {
    return RegistrationRefused(RegistrationRefusal.invalidForm, issues: issues);
  }
  return RegistrationAccepted(
    registration.copyWith(
      versions: [
        ...registration.versions,
        RegistrationVersion(
          number: registration.versionNumber + 1,
          form: cleanedForm(proposed),
          savedAt: now,
        ),
      ],
    ),
  );
}

/// Staff record that the fee was received (information only, RB-5): the status
/// is untouched.
Registration markFeeReceived(Registration registration, CalendarDate on) =>
    registration.copyWith(feeStatus: FeeStatus.received, feeReceivedOn: on);

/// Whether a registration is past its academic year on [today] (derived).
bool isExpired(
  Registration registration,
  AcademicYear year,
  CalendarDate today,
) => registration.yearId == year.id && today.isAfter(year.endsOn);
