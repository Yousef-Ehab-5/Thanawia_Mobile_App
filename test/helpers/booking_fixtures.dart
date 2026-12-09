import 'package:thanawia/core/cairo_time.dart';
import 'package:thanawia/core/calendar_math.dart';
import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/booking/booking_rules.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/data/models/schedule_slot.dart';

// Hand-built records for the registration and booking rules and contracts.
// Everything is fictional and lives in `test/`: nothing here reaches the app.

/// "Now" for most rule tests: Tuesday 24 Nov 2026, 12:00 in Cairo (10:00 UTC).
final DateTime fixtureNow = DateTime.utc(2026, 11, 24, 10);

/// Today in Cairo for [fixtureNow].
final CalendarDate fixtureToday = CalendarDate(2026, 11, 24);

const OfferingId fixtureGroup = OfferingId('fixture-group');
const CenterId fixtureCenterId = CenterId('fixture-center');
const StudentId fixtureStudent = StudentId('fixture-student');

/// Sunday and Tuesday, 6:00–7:30 PM.
final List<ScheduleSlot> fixtureSlots = [
  ScheduleSlot(
    day: Weekday.sunday,
    start: ClockTime(18),
    end: ClockTime(19, 30),
  ),
  ScheduleSlot(
    day: Weekday.tuesday,
    start: ClockTime(18),
    end: ClockTime(19, 30),
  ),
];

/// A month period of [fixtureGroup]: December 2026 by default (9 sessions).
BookingPeriod periodFixture({
  String id = 'dec',
  OfferingId groupId = fixtureGroup,
  PeriodKind kind = PeriodKind.month,
  CalendarDate? startsOn,
  CalendarDate? endsOn,
  CalendarDate? opensOn,
  int quota = 8,
  CalendarDate? quotaConfirmedOn,
  bool unconfirmed = false,
  bool bookingsOpen = true,
  DateTime? joinDeadline,
  Iterable<PeriodSession>? sessions,
  String? label,
  Money? price,
  PricingModel pricingModel = PricingModel.fixed,
  Money? sessionPrice,
}) {
  final start = startsOn ?? CalendarDate(2026, 12, 1);
  final end = endsOn ?? start.lastOfMonth;
  return BookingPeriod(
    id: PeriodId(id),
    groupId: groupId,
    kind: kind,
    label: label ?? 'December 2026',
    startsOn: start,
    endsOn: end,
    opensOn: opensOn ?? start.addDays(-monthOpensDaysBefore),
    sessions:
        sessions ??
        generateSessions(slots: fixtureSlots, startsOn: start, endsOn: end),
    price: price ?? Money.pounds(800),
    pricingModel: pricingModel,
    sessionPrice: sessionPrice,
    quota: quota,
    quotaConfirmedOn: unconfirmed ? null : (quotaConfirmedOn ?? fixtureToday),
    joinDeadline: joinDeadline,
    bookingsOpen: bookingsOpen,
  );
}

GroupBookingConfig configFixture({
  bool enabled = true,
  bool requiresRegistration = true,
  bool confirmingParty = true,
  OfferingId groupId = fixtureGroup,
}) => GroupBookingConfig(
  groupId: groupId,
  centerId: fixtureCenterId,
  bookingsEnabled: enabled,
  requiresRegistration: requiresRegistration,
  hasConfirmingParty: confirmingParty,
);

/// A pending booking requested at [requestedAt] (default [fixtureNow]) holding a
/// seat for [holdHours].
Booking bookingFixture({
  String id = 'b1',
  BookingStatus status = BookingStatus.pending,
  String period = 'dec',
  DateTime? requestedAt,
  int holdHours = 48,
  DateTime? holdEndsAt,
  StudentId student = fixtureStudent,
  Iterable<PeriodSession>? sessions,
}) {
  final at = requestedAt ?? fixtureNow;
  return Booking(
    id: BookingId(id),
    studentId: student,
    groupId: fixtureGroup,
    periodId: PeriodId(period),
    status: status,
    requestedAt: at,
    holdEndsAt: holdEndsAt ?? at.add(Duration(hours: holdHours)),
    idempotencyKey: 'key-$id',
    sessions: sessions,
  );
}

RegistrationForm formFixture({
  String name = 'Demo Student',
  GradeId grade = secondary3,
  SystemChoice system = const DecidedSystem(thanaweyaAmma),
  AcademicTrackId? track = taScience,
  AreaId area = shoubraArea,
  String guardianName = 'Demo Guardian',
  String guardianPhone = '01000000000',
  String? studentPhone,
  String? school,
  String? note,
}) => RegistrationForm(
  studentName: name,
  gradeId: grade,
  systemChoice: system,
  trackId: track,
  areaId: area,
  guardianName: guardianName,
  guardianPhone: guardianPhone,
  studentPhone: studentPhone,
  school: school,
  note: note,
);

final AcademicYear fixtureYear = AcademicYear(
  id: const AcademicYearId('2026-2027'),
  label: '2026–2027',
  startsOn: CalendarDate(2026, 9, 1),
  endsOn: CalendarDate(2027, 6, 30),
);

RegistrationPolicy policyFixture({
  bool enabled = true,
  CalendarDate? opensOn,
  CalendarDate? closesOn,
  Money? fee,
  int submissionLimit = 3,
  int holdHours = 48,
  int cancelNoticeHours = 24,
}) => RegistrationPolicy(
  centerId: fixtureCenterId,
  year: fixtureYear,
  enabled: enabled,
  opensOn: opensOn ?? CalendarDate(2026, 9, 1),
  closesOn: closesOn ?? CalendarDate(2026, 12, 31),
  fee: fee,
  submissionLimit: submissionLimit,
  holdHours: holdHours,
  cancelNoticeHours: cancelNoticeHours,
);

final ConsentRecord fixtureConsent = ConsentRecord(
  textVersion: 'fixture-1',
  givenAt: fixtureNow,
);

RegistrationSubmission submissionFixture({
  RegistrationForm? form,
  String key = 'reg-key-1',
  RegistrationId? previousId,
}) => RegistrationSubmission(
  centerId: fixtureCenterId,
  form: form ?? formFixture(),
  consent: fixtureConsent,
  idempotencyKey: key,
  previousId: previousId,
);

/// A registration in [status] (version 1 unless [versions] is given).
Registration registrationFixture({
  String id = 'r1',
  RegistrationStatus status = RegistrationStatus.pending,
  StudentId student = fixtureStudent,
  Iterable<RegistrationVersion>? versions,
  String? correction,
  Money? fee,
}) => Registration(
  id: RegistrationId(id),
  studentId: student,
  centerId: fixtureCenterId,
  yearId: fixtureYear.id,
  status: status,
  versions:
      versions ??
      [
        RegistrationVersion(
          number: 1,
          form: formFixture(),
          savedAt: fixtureNow,
        ),
      ],
  submittedAt: fixtureNow,
  consent: fixtureConsent,
  feeStatus: fee == null ? FeeStatus.notApplicable : FeeStatus.due,
  feeAmount: fee,
  correctionMessage: correction,
);

/// The Cairo instant of [session] start, for assertions.
DateTime startOf(CalendarDate date, [ClockTime? time]) =>
    cairoInstant(date, time ?? ClockTime(18));

/// Details of [booking] at [now], as the repositories build them.
BookingDetails detailsFixture(
  Booking booking,
  BookingPeriod period, {
  DateTime? now,
  int noticeHours = 24,
  RegistrationStatus? registration = RegistrationStatus.confirmed,
}) {
  final at = now ?? fixtureNow;
  return BookingDetails(
    booking: booking,
    period: period,
    view: bookingView(booking, period, at),
    cancelDeadline: cancellationDeadline(period, noticeHours),
    registrationStatus: registration,
  );
}
