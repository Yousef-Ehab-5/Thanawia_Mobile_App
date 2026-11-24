import 'package:thanawia/core/calendar_math.dart';
import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/ids.dart';

// Annual center registration (R3, plan §4.1): a student's record at one center
// for one academic year. Registration does not reserve a class seat; booking
// does (booking.dart).

/// An academic year of a center's registration, e.g. "2026–2027". The center
/// defines it (RB-8); the app never assumes dates.
final class AcademicYear with ValueEquality {
  AcademicYear({
    required this.id,
    required this.label,
    required this.startsOn,
    required this.endsOn,
  }) {
    if (label.trim().isEmpty) {
      throw ArgumentError.value(label, 'label', 'must not be blank');
    }
    if (endsOn.isBefore(startsOn)) {
      throw ArgumentError('The year ends before it starts.');
    }
  }

  final AcademicYearId id;

  /// "2026–2027".
  final String label;
  final CalendarDate startsOn;
  final CalendarDate endsOn;

  /// Whether [date] falls inside the year.
  bool contains(CalendarDate date) =>
      date.isOnOrAfter(startsOn) && date.isOnOrBefore(endsOn);

  @override
  List<Object?> get props => [id, label, startsOn, endsOn];
}

/// Registration statuses (plan §4.1). *Expired* is derived when the year ends;
/// a correction request is a flag, not a status.
enum RegistrationStatus { pending, confirmed, rejected, canceled }

/// The fee is information, separate from the status (RB-5): it never changes
/// the status and the app never takes money.
enum FeeStatus { notApplicable, due, received }

/// Who ended a registration or a booking.
enum EndedBy { student, center, system }

/// What a student can say about themselves on the registration form (R3 §3,
/// RB-9: minimum data, no national ID, no photo, no address).
///
/// The guardian's details are **contact data**: they create no account and give
/// the guardian no access to any record.
final class RegistrationForm with ValueEquality {
  const RegistrationForm({
    required this.studentName,
    required this.gradeId,
    required this.systemChoice,
    required this.areaId,
    required this.guardianName,
    required this.guardianPhone,
    this.trackId,
    this.studentPhone,
    this.school,
    this.note,
  });

  final String studentName;
  final GradeId gradeId;
  final SystemChoice systemChoice;
  final AcademicTrackId? trackId;
  final AreaId areaId;
  final String guardianName;

  /// An Egyptian mobile number, normalized to `01XXXXXXXXX` by
  /// [normalizeEgyptianMobile].
  final String guardianPhone;
  final String? studentPhone;
  final String? school;
  final String? note;

  /// A copy with the given fields replaced. `null` keeps a field; use the
  /// `clear…` flags to remove an optional one.
  RegistrationForm copyWith({
    String? studentName,
    GradeId? gradeId,
    SystemChoice? systemChoice,
    AcademicTrackId? trackId,
    AreaId? areaId,
    String? guardianName,
    String? guardianPhone,
    String? studentPhone,
    String? school,
    String? note,
    bool clearTrack = false,
    bool clearStudentPhone = false,
    bool clearSchool = false,
    bool clearNote = false,
  }) => RegistrationForm(
    studentName: studentName ?? this.studentName,
    gradeId: gradeId ?? this.gradeId,
    systemChoice: systemChoice ?? this.systemChoice,
    trackId: clearTrack ? null : (trackId ?? this.trackId),
    areaId: areaId ?? this.areaId,
    guardianName: guardianName ?? this.guardianName,
    guardianPhone: guardianPhone ?? this.guardianPhone,
    studentPhone: clearStudentPhone
        ? null
        : (studentPhone ?? this.studentPhone),
    school: clearSchool ? null : (school ?? this.school),
    note: clearNote ? null : (note ?? this.note),
  );

  @override
  List<Object?> get props => [
    studentName,
    gradeId,
    systemChoice,
    trackId,
    areaId,
    guardianName,
    guardianPhone,
    studentPhone,
    school,
    note,
  ];
}

/// The consent the student gave to share the form with the center (R3 §3).
final class ConsentRecord with ValueEquality {
  const ConsentRecord({required this.textVersion, required this.givenAt});

  /// Which wording the student agreed to.
  final String textVersion;
  final DateTime givenAt;

  @override
  List<Object?> get props => [textVersion, givenAt];
}

/// One saved state of a registration form (R3 §6.2): every save of a pending
/// application is a new version.
final class RegistrationVersion with ValueEquality {
  const RegistrationVersion({
    required this.number,
    required this.form,
    required this.savedAt,
  });

  /// 1, 2, 3 …
  final int number;
  final RegistrationForm form;
  final DateTime savedAt;

  @override
  List<Object?> get props => [number, form, savedAt];
}

/// What the student sends to register (R3).
final class RegistrationSubmission with ValueEquality {
  const RegistrationSubmission({
    required this.centerId,
    required this.form,
    required this.consent,
    required this.idempotencyKey,
    this.previousId,
  });

  final CenterId centerId;
  final RegistrationForm form;
  final ConsentRecord consent;

  /// Makes a retry after a lost response safe: the same key returns the same
  /// registration, never a second one.
  final String idempotencyKey;

  /// The rejected application this one corrects, when resubmitting.
  final RegistrationId? previousId;

  @override
  List<Object?> get props => [
    centerId,
    form,
    consent,
    idempotencyKey,
    previousId,
  ];
}

/// A student's registration at one center for one year.
final class Registration with ValueEquality {
  Registration({
    required this.id,
    required this.studentId,
    required this.centerId,
    required this.yearId,
    required this.status,
    required Iterable<RegistrationVersion> versions,
    required this.submittedAt,
    required this.consent,
    this.feeStatus = FeeStatus.notApplicable,
    this.feeAmount,
    this.feeReceivedOn,
    this.decidedAt,
    this.decidedVersion,
    this.decisionReason,
    this.correctionMessage,
    this.endedBy,
    this.previousId,
    this.isDemo = false,
  }) : versions = List.unmodifiable(versions) {
    if (this.versions.isEmpty) {
      throw ArgumentError('A registration has at least one version.');
    }
  }

  final RegistrationId id;
  final StudentId studentId;
  final CenterId centerId;
  final AcademicYearId yearId;
  final RegistrationStatus status;

  /// Oldest first; never empty.
  final List<RegistrationVersion> versions;
  final DateTime submittedAt;
  final ConsentRecord consent;

  /// Information only (RB-5): it never changes [status].
  final FeeStatus feeStatus;
  final Money? feeAmount;
  final CalendarDate? feeReceivedOn;

  final DateTime? decidedAt;

  /// The version number the decision applied to.
  final int? decidedVersion;

  /// Why it was rejected or canceled, when a reason was given.
  final String? decisionReason;

  /// Set while the center has asked for a correction (R3 §6.3); the status stays
  /// [RegistrationStatus.pending].
  final String? correctionMessage;
  final EndedBy? endedBy;
  final RegistrationId? previousId;
  final bool isDemo;

  RegistrationVersion get latest => versions.last;
  RegistrationForm get form => latest.form;
  int get versionNumber => latest.number;

  bool get correctionRequested => correctionMessage != null;

  /// Pending or confirmed: the record that stops a second one (plan §4.1).
  bool get isActive =>
      status == RegistrationStatus.pending ||
      status == RegistrationStatus.confirmed;

  /// A copy with changes. Fields keep their value unless replaced; use the
  /// `clear…` flags to remove an optional one.
  Registration copyWith({
    RegistrationStatus? status,
    Iterable<RegistrationVersion>? versions,
    FeeStatus? feeStatus,
    Money? feeAmount,
    CalendarDate? feeReceivedOn,
    DateTime? decidedAt,
    int? decidedVersion,
    String? decisionReason,
    String? correctionMessage,
    EndedBy? endedBy,
    bool clearCorrection = false,
  }) => Registration(
    id: id,
    studentId: studentId,
    centerId: centerId,
    yearId: yearId,
    status: status ?? this.status,
    versions: versions ?? this.versions,
    submittedAt: submittedAt,
    consent: consent,
    feeStatus: feeStatus ?? this.feeStatus,
    feeAmount: feeAmount ?? this.feeAmount,
    feeReceivedOn: feeReceivedOn ?? this.feeReceivedOn,
    decidedAt: decidedAt ?? this.decidedAt,
    decidedVersion: decidedVersion ?? this.decidedVersion,
    decisionReason: decisionReason ?? this.decisionReason,
    correctionMessage: clearCorrection
        ? null
        : (correctionMessage ?? this.correctionMessage),
    endedBy: endedBy ?? this.endedBy,
    previousId: previousId,
    isDemo: isDemo,
  );

  @override
  List<Object?> get props => [
    id,
    studentId,
    centerId,
    yearId,
    status,
    versions,
    submittedAt,
    consent,
    feeStatus,
    feeAmount,
    feeReceivedOn,
    decidedAt,
    decidedVersion,
    decisionReason,
    correctionMessage,
    endedBy,
    previousId,
    isDemo,
  ];
}

/// A center's registration settings for one academic year (set by the center,
/// recorded by staff; never assumed by the app).
final class RegistrationPolicy with ValueEquality {
  RegistrationPolicy({
    required this.centerId,
    required this.year,
    required this.enabled,
    required this.opensOn,
    required this.closesOn,
    this.fee,
    this.submissionLimit = defaultSubmissionLimit,
    this.holdHours = defaultHoldHours,
    this.cancelNoticeHours = minCancelNoticeHours,
    this.isDemo = false,
  }) {
    if (closesOn.isBefore(opensOn)) {
      throw ArgumentError('Registration closes before it opens.');
    }
    if (submissionLimit < 1) {
      throw ArgumentError.value(
        submissionLimit,
        'submissionLimit',
        'must be at least 1',
      );
    }
    if (holdHours < minHoldHours || holdHours > maxHoldHours) {
      throw ArgumentError.value(
        holdHours,
        'holdHours',
        'must be $minHoldHours to $maxHoldHours (RB-3)',
      );
    }
    if (cancelNoticeHours < minCancelNoticeHours) {
      throw ArgumentError.value(
        cancelNoticeHours,
        'cancelNoticeHours',
        'must be at least $minCancelNoticeHours (RB-4)',
      );
    }
  }

  /// Pilot defaults (RB-21, RB-3, RB-4).
  static const int defaultSubmissionLimit = 3;
  static const int defaultHoldHours = 48;
  static const int minHoldHours = 12;
  static const int maxHoldHours = 72;
  static const int minCancelNoticeHours = 24;

  final CenterId centerId;
  final AcademicYear year;

  /// Whether the center takes registrations in the app. **Off unless a written
  /// agreement exists** (RB-16, D1); the demo switches it on for demo centers.
  final bool enabled;
  final CalendarDate opensOn;
  final CalendarDate closesOn;

  /// The registration fee, collected by the center outside the app (RB-5);
  /// `null` when there is none.
  final Money? fee;

  /// How many submissions one student may make for this center and year
  /// (configurable, RB-21). Staff can allow more (R6).
  final int submissionLimit;

  /// How long a pending booking holds a seat (RB-3, configurable 12–72).
  final int holdHours;

  /// How long before a period's first session an in-app cancellation stops
  /// (RB-4): at least 24.
  final int cancelNoticeHours;
  final bool isDemo;

  /// Whether the window is open on [today].
  bool isOpenOn(CalendarDate today) =>
      enabled && today.isOnOrAfter(opensOn) && today.isOnOrBefore(closesOn);

  @override
  List<Object?> get props => [
    centerId,
    year,
    enabled,
    opensOn,
    closesOn,
    fee,
    submissionLimit,
    holdHours,
    cancelNoticeHours,
    isDemo,
  ];
}

/// A student's request to correct a **confirmed** registration's name, grade,
/// system or track (R3 §6.5). Staff apply it with an audit entry; the student
/// never edits those fields directly after confirmation.
final class CorrectionRequest with ValueEquality {
  const CorrectionRequest({
    required this.id,
    required this.registrationId,
    required this.proposed,
    required this.note,
    required this.createdAt,
    this.appliedAt,
  });

  final String id;
  final RegistrationId registrationId;
  final RegistrationForm proposed;
  final String note;
  final DateTime createdAt;

  /// When staff applied it; `null` while it waits.
  final DateTime? appliedAt;

  bool get isOpen => appliedAt == null;

  @override
  List<Object?> get props => [
    id,
    registrationId,
    proposed,
    note,
    createdAt,
    appliedAt,
  ];
}

/// A student's request that the center allow **another submission** after the
/// submission limit was reached (RB-21): the staff-assisted retry path, so no
/// legitimate student is permanently blocked.
final class RetryRequest with ValueEquality {
  const RetryRequest({
    required this.id,
    required this.centerId,
    required this.yearId,
    required this.createdAt,
    this.message,
    this.answeredAt,
  });

  final String id;
  final CenterId centerId;
  final AcademicYearId yearId;
  final DateTime createdAt;
  final String? message;

  /// When staff allowed another submission; `null` while it waits.
  final DateTime? answeredAt;

  bool get isOpen => answeredAt == null;

  @override
  List<Object?> get props => [
    id,
    centerId,
    yearId,
    createdAt,
    message,
    answeredAt,
  ];
}
