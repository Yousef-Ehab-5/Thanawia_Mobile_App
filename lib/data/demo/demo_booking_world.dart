import 'package:thanawia/core/calendar_math.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/booking/booking_repository.dart';
import 'package:thanawia/data/booking/booking_rules.dart' as rules;
import 'package:thanawia/data/booking/booking_rules.dart'
    show
        BookingCanceled,
        BookingDecided,
        BookingDecision,
        BookingDecisionRefused,
        BookingOutcome,
        BookingRefusal,
        BookingRefused,
        BookingRequested,
        CancelAllowed,
        CancelOutcome,
        CancelRefused,
        ConfirmRefusal,
        RegistrationGate;
import 'package:thanawia/data/booking/conflict_rules.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_data_set.dart';
import 'package:thanawia/data/demo/demo_guard.dart';
import 'package:thanawia/data/demo/prototype_demo_data.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/branch.dart';
import 'package:thanawia/data/models/education_center.dart';
import 'package:thanawia/data/models/group_summary.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/data/registration/registration_repository.dart';
import 'package:thanawia/data/registration/registration_rules.dart' as reg;
import 'package:thanawia/data/registration/registration_rules.dart'
    show
        RegistrationAccepted,
        RegistrationOutcome,
        RegistrationRefusal,
        RegistrationRefused,
        SubmissionAllowance;

// A clearly labelled LOCAL SIMULATION of registration, booking and Schedule
// (plan §10, FR-21). Nothing here talks to a network, a server, a payment
// provider, a notification service or the operating system, and a policy test
// keeps it so. Everything in it is fictional (`isDemo`): the center, the
// periods, the quotas, the fee, the student. It is refused in release builds
// (DS-9). It exists so every screen and state of the journey can be reviewed
// before any real service exists; it is not a staff tool and not a product.

/// A clock the demo can move forward ("advance the demo clock") to show hold
/// expiry, session starts and reminders. It starts from the injected clock.
final class DemoClock implements Clock {
  DemoClock(this._base);

  final Clock _base;
  Duration _offset = Duration.zero;

  @override
  DateTime now() => _base.now().add(_offset);

  /// Moves the demo clock forward by [by].
  void advance(Duration by) => _offset += by;

  /// Back to the injected clock.
  void reset() => _offset = Duration.zero;
}

/// The simulated student: no account, no sign-in, no real person.
abstract final class DemoStudent {
  static const StudentId id = StudentId('demo-student');
  static const String name = 'Demo Student';
}

const List<String> _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// The in-memory state behind the three Demo repositories and the Demo
/// controls. Create one per app run (or per test); it is not shared between
/// runs and never saved.
final class DemoBookingWorld {
  DemoBookingWorld({
    required Clock clock,
    DemoDataSet? data,
    StudyCatalog? catalog,
    bool releaseBuild = isReleaseBuild,
  }) : clock = clock is DemoClock ? clock : DemoClock(clock),
       _catalog = catalog ?? bundledStudyCatalog,
       _data = data ?? approvedDemoData() {
    ensureDemoDataAllowed(releaseBuild: releaseBuild);
    _seed();
  }

  /// Advanceable by the Demo controls.
  final DemoClock clock;
  final StudyCatalog _catalog;
  final DemoDataSet _data;

  final Map<CenterId, RegistrationPolicy> _policies = {};
  final Map<OfferingId, GroupBookingConfig> _configs = {};
  final Map<PeriodId, BookingPeriod> _periods = {};
  final List<Registration> _registrations = [];
  final List<Booking> _bookings = [];
  final List<CorrectionRequest> _corrections = [];
  final List<RetryRequest> _retries = [];
  final Map<(CenterId, AcademicYearId), int> _granted = {};
  final Map<String, RegistrationId> _registrationKeys = {};
  final Map<String, BookingId> _bookingKeys = {};
  int _serial = 0;

  String _next(String prefix) => 'demo-$prefix-${++_serial}';

  // ------------------------------------------------------------------ seed

  /// (Re)builds the fictional demo world from the approved demo data: one
  /// center with a registration window and fee, periods in several states
  /// (open, the last seat, no seats left, quota not confirmed, started,
  /// a course, an online group with a representative, a group not enabled).
  void _seed() {
    _policies.clear();
    _configs.clear();
    _periods.clear();
    _registrations.clear();
    _bookings.clear();
    _corrections.clear();
    _retries.clear();
    _granted.clear();
    _registrationKeys.clear();
    _bookingKeys.clear();
    _serial = 0;

    final today = clock.today();
    final startYear = today.month >= 8 ? today.year : today.year - 1;
    final year = AcademicYear(
      id: AcademicYearId('demo-$startYear-${startYear + 1}'),
      label: '$startYear–${startYear + 1}',
      startsOn: CalendarDate(startYear, 9, 1),
      endsOn: CalendarDate(startYear + 1, 6, 30),
    );
    _policies[DemoIds.horizon] = RegistrationPolicy(
      centerId: DemoIds.horizon,
      year: year,
      enabled: true,
      opensOn: CalendarDate(startYear, 8, 1),
      closesOn: CalendarDate(startYear + 1, 1, 31),
      fee: Money.pounds(150),
      isDemo: true,
    );
    // Prototype centers (only present in the prototype data set): one takes
    // registrations with a small fee, one does not take them in the app yet.
    for (final c in _data.centers) {
      if (c.id == DemoIds.horizon) continue;
      final takes = c.id != PrototypeIds.deltaHub;
      _policies[c.id] = RegistrationPolicy(
        centerId: c.id,
        year: year,
        enabled: takes,
        opensOn: CalendarDate(startYear, 8, 1),
        closesOn: CalendarDate(startYear + 1, 1, 31),
        fee: takes ? Money.pounds(100) : null,
        isDemo: true,
      );
    }

    final centerOfBranch = {for (final b in _data.branches) b.id: b.centerId};
    for (final offering in _data.offerings) {
      final location = offering.location;
      final center = location is BranchLocation
          ? centerOfBranch[location.branchId]
          : null;
      final withoutRepresentative = offering.id == DemoIds.ahmedOnline;
      _configs[offering.id] = GroupBookingConfig(
        groupId: offering.id,
        centerId: center,
        bookingsEnabled: center != PrototypeIds.deltaHub,
        requiresRegistration: center != null,
        hasConfirmingParty: !withoutRepresentative,
        isDemo: true,
      );
    }

    final m0 = today.firstOfMonth;
    final m1 = m0.firstOfNextMonth;
    final m2 = m1.firstOfNextMonth;
    _month(DemoIds.omarShoubra, m0, quota: 8, pounds: 700);
    _month(DemoIds.omarShoubra, m1, quota: 8, pounds: 700);
    _month(DemoIds.omarShoubra, m2, quota: 8, pounds: 700);
    _month(DemoIds.mariamShoubraRegular, m1, quota: 1, pounds: 600);
    _month(DemoIds.mariamShoubraRegular, m2, quota: 6, pounds: 600);
    _month(DemoIds.mariamShoubraRevision, m1, quota: 0, pounds: 800);
    _month(
      DemoIds.ahmedShoubra,
      m1,
      quota: 6,
      pounds: 650,
      confirmedDaysAgo: 20,
    );
    _course(
      DemoIds.ahmedAinShams,
      label: 'Winter course',
      startsOn: m1,
      endsOn: m1.addDays(55),
      quota: 10,
      pounds: 2400,
    );
    _month(DemoIds.omarOnline, m1, quota: 5, pounds: 900);
    _month(DemoIds.ahmedOnline, m1, quota: 5, pounds: 900);

    // Any other group of the data set (the prototype's extra teachers) gets
    // two open months, so the journey works for every teacher.
    var extra = 0;
    for (final o in _data.offerings) {
      if (_periods.values.any((p) => p.groupId == o.id)) continue;
      final pounds = 600 + 50 * extra++;
      _month(o.id, m1, quota: 6, pounds: pounds);
      _month(o.id, m2, quota: 6, pounds: pounds);
    }
  }

  Offering _offering(OfferingId id) =>
      _data.offerings.firstWhere((o) => o.id == id);

  void _month(
    OfferingId groupId,
    CalendarDate month, {
    required int quota,
    required int pounds,
    int? confirmedDaysAgo = 0,
  }) {
    final sessions = rules.generateSessions(
      slots: _offering(groupId).slots,
      startsOn: month,
      endsOn: month.lastOfMonth,
    );
    if (sessions.isEmpty) return;
    final id = PeriodId(
      'demo-period-${groupId.value}-${month.year}-${month.month}',
    );
    _periods[id] = BookingPeriod(
      id: id,
      groupId: groupId,
      kind: PeriodKind.month,
      label: '${_monthNames[month.month - 1]} ${month.year}',
      startsOn: month,
      endsOn: month.lastOfMonth,
      opensOn: month.addDays(-rules.monthOpensDaysBefore),
      sessions: sessions,
      price: Money.pounds(pounds),
      quota: quota,
      quotaConfirmedOn: confirmedDaysAgo == null
          ? null
          : clock.today().addDays(-confirmedDaysAgo),
      isDemo: true,
    );
  }

  void _course(
    OfferingId groupId, {
    required String label,
    required CalendarDate startsOn,
    required CalendarDate endsOn,
    required int quota,
    required int pounds,
  }) {
    final sessions = rules.generateSessions(
      slots: _offering(groupId).slots,
      startsOn: startsOn,
      endsOn: endsOn,
    );
    if (sessions.isEmpty) return;
    final id = PeriodId('demo-period-${groupId.value}-course');
    _periods[id] = BookingPeriod(
      id: id,
      groupId: groupId,
      kind: PeriodKind.course,
      label: label,
      startsOn: startsOn,
      endsOn: endsOn,
      opensOn: startsOn.addDays(-rules.monthOpensDaysBefore),
      sessions: sessions,
      price: Money.pounds(pounds),
      quota: quota,
      quotaConfirmedOn: clock.today(),
      isDemo: true,
    );
  }

  // ------------------------------------------------------------ helpers

  DateTime get _now => clock.now();
  CalendarDate get _today => clock.today();

  Iterable<Registration> get _mineRegistrations =>
      _registrations.where((r) => r.studentId == DemoStudent.id);

  Iterable<Booking> get _mineBookings =>
      _bookings.where((b) => b.studentId == DemoStudent.id);

  RegistrationPolicy? _policyOf(CenterId? center) =>
      center == null ? null : _policies[center];

  List<Registration> _forCenterYear(CenterId center, AcademicYearId year) => [
    for (final r in _mineRegistrations)
      if (r.centerId == center && r.yearId == year) r,
  ];

  Registration? _active(CenterId center, AcademicYearId year) =>
      reg.activeRegistration(
        _mineRegistrations,
        studentId: DemoStudent.id,
        centerId: center,
        yearId: year,
      );

  Registration? _latest(CenterId center, AcademicYearId year) {
    Registration? latest;
    for (final r in _forCenterYear(center, year)) {
      if (latest == null || r.submittedAt.isAfter(latest.submittedAt)) {
        latest = r;
      }
    }
    return latest;
  }

  SubmissionAllowance _allowance(RegistrationPolicy policy) =>
      reg.submissionAllowance(
        registrations: _mineRegistrations,
        studentId: DemoStudent.id,
        centerId: policy.centerId,
        yearId: policy.year.id,
        limit: policy.submissionLimit,
        granted: _granted[(policy.centerId, policy.year.id)] ?? 0,
      );

  void _replaceRegistration(Registration updated) {
    final i = _registrations.indexWhere((r) => r.id == updated.id);
    _registrations[i] = updated;
  }

  void _replaceBooking(Booking updated) {
    final i = _bookings.indexWhere((b) => b.id == updated.id);
    _bookings[i] = updated;
  }

  Registration? _registration(RegistrationId id) {
    for (final r in _mineRegistrations) {
      if (r.id == id) return r;
    }
    return null;
  }

  Booking? _booking(BookingId id) {
    for (final b in _mineBookings) {
      if (b.id == id) return b;
    }
    return null;
  }

  RegistrationGate _gateFor(GroupBookingConfig config) {
    final center = config.centerId;
    final policy = _policyOf(center);
    if (!config.requiresRegistration || center == null || policy == null) {
      return RegistrationGate.notRequired;
    }
    final registration =
        _active(center, policy.year.id) ?? _latest(center, policy.year.id);
    return rules.registrationGate(config: config, registration: registration);
  }

  int _holdHours(GroupBookingConfig config) =>
      _policyOf(config.centerId)?.holdHours ??
      RegistrationPolicy.defaultHoldHours;

  int _noticeHours(GroupBookingConfig config) =>
      _policyOf(config.centerId)?.cancelNoticeHours ??
      RegistrationPolicy.minCancelNoticeHours;

  Iterable<Booking> _ofPeriod(PeriodId id) =>
      _bookings.where((b) => b.periodId == id);

  // ------------------------------------------------------ registration API

  RegistrationOverview? overview(CenterId centerId) {
    final policy = _policies[centerId];
    if (policy == null) return null;
    RetryRequest? open;
    for (final r in _retries) {
      if (r.centerId == centerId && r.yearId == policy.year.id && r.isOpen) {
        open = r;
      }
    }
    return RegistrationOverview(
      policy: policy,
      active: _active(centerId, policy.year.id),
      latest: _latest(centerId, policy.year.id),
      allowance: _allowance(policy),
      retryRequest: open,
    );
  }

  List<Registration> registrations() =>
      [..._mineRegistrations]
        ..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));

  Registration? registrationById(RegistrationId id) => _registration(id);

  RegistrationOutcome submit(RegistrationSubmission submission) {
    final known = _registrationKeys[submission.idempotencyKey];
    if (known != null) return RegistrationAccepted(_registration(known)!);
    final policy = _policies[submission.centerId];
    if (policy == null) {
      return const RegistrationRefused(RegistrationRefusal.centerNotEnabled);
    }
    if (submission.consent.textVersion.trim().isEmpty) {
      return const RegistrationRefused(RegistrationRefusal.consentMissing);
    }
    final issues = reg.validateRegistrationForm(submission.form, _catalog);
    if (issues.isNotEmpty) {
      return RegistrationRefused(
        RegistrationRefusal.invalidForm,
        issues: issues,
      );
    }
    final previousId = submission.previousId;
    if (previousId != null && _registration(previousId) == null) {
      return const RegistrationRefused(RegistrationRefusal.notFound);
    }
    final refusal = reg.checkSubmission(
      policy: policy,
      today: _today,
      active: _active(policy.centerId, policy.year.id),
      allowance: _allowance(policy),
    );
    if (refusal != null) return RegistrationRefused(refusal);
    final created = reg.newRegistration(
      id: RegistrationId(_next('registration')),
      studentId: DemoStudent.id,
      submission: submission,
      policy: policy,
      now: _now,
      isDemo: true,
    );
    _registrations.add(created);
    _registrationKeys[submission.idempotencyKey] = created.id;
    return RegistrationAccepted(created);
  }

  RegistrationOutcome _change(
    RegistrationId id,
    RegistrationOutcome Function(Registration) apply,
  ) {
    final current = _registration(id);
    if (current == null) {
      return const RegistrationRefused(RegistrationRefusal.notFound);
    }
    final outcome = apply(current);
    if (outcome is RegistrationAccepted) {
      _replaceRegistration(outcome.registration);
    }
    return outcome;
  }

  RegistrationOutcome edit(RegistrationId id, RegistrationForm form) =>
      _change(id, (r) => reg.editPending(r, form, _catalog, _now));

  RegistrationOutcome resubmitForReview(
    RegistrationId id,
    RegistrationForm form,
  ) => _change(id, (r) => reg.resubmitForReview(r, form, _catalog, _now));

  RegistrationOutcome updateContact(
    RegistrationId id,
    ContactDetails details,
  ) => _change(
    id,
    (r) => reg.updateContactDetails(
      r,
      now: _now,
      guardianName: details.guardianName,
      guardianPhone: details.guardianPhone,
      studentPhone: details.studentPhone,
      school: details.school,
      note: details.note,
      catalog: _catalog,
    ),
  );

  RegistrationOutcome cancelRegistration(RegistrationId id) {
    final outcome = _change(
      id,
      (r) => reg.cancelRegistration(r, by: EndedBy.student, now: _now),
    );
    if (outcome is RegistrationAccepted) {
      _cascadeRegistrationEnded(outcome.registration, 'Registration canceled');
    }
    return outcome;
  }

  CorrectionRequestOutcome requestCorrection(
    RegistrationId id,
    RegistrationForm proposed,
    String note,
  ) {
    final current = _registration(id);
    if (current == null) {
      return const CorrectionRefused(RegistrationRefusal.notFound);
    }
    if (current.status != RegistrationStatus.confirmed) {
      return const CorrectionRefused(RegistrationRefusal.notConfirmed);
    }
    final issues = reg.validateRegistrationForm(proposed, _catalog);
    if (issues.isNotEmpty) {
      return CorrectionRefused(RegistrationRefusal.invalidForm, issues: issues);
    }
    final request = CorrectionRequest(
      id: _next('correction'),
      registrationId: id,
      proposed: reg.cleanedForm(proposed),
      note: note.trim(),
      createdAt: _now,
    );
    _corrections.add(request);
    return CorrectionRequested(request);
  }

  RetryRequestOutcome requestRetry(CenterId centerId, {String? message}) {
    final policy = _policies[centerId];
    if (policy == null || !policy.enabled) {
      return const RetryRefused(RetryRefusal.centerNotEnabled);
    }
    if (!policy.isOpenOn(_today)) {
      return const RetryRefused(RetryRefusal.windowClosed);
    }
    if (_active(centerId, policy.year.id) != null) {
      return const RetryRefused(RetryRefusal.alreadyActive);
    }
    if (!_allowance(policy).exhausted) {
      return const RetryRefused(RetryRefusal.notNeeded);
    }
    for (final r in _retries) {
      if (r.centerId == centerId && r.yearId == policy.year.id && r.isOpen) {
        return RetryRequested(r);
      }
    }
    final request = RetryRequest(
      id: _next('retry'),
      centerId: centerId,
      yearId: policy.year.id,
      createdAt: _now,
      message: message?.trim().isEmpty ?? true ? null : message!.trim(),
    );
    _retries.add(request);
    return RetryRequested(request);
  }

  /// When a registration ends, the bookings that depend on it end with it.
  void _cascadeRegistrationEnded(Registration ended, String reason) {
    final rejected = ended.status == RegistrationStatus.rejected;
    for (final booking in [..._mineBookings]) {
      final config = _configs[booking.groupId];
      if (config == null ||
          config.centerId != ended.centerId ||
          !config.requiresRegistration) {
        continue;
      }
      if (booking.status == BookingStatus.pending ||
          booking.status == BookingStatus.confirmed) {
        _replaceBooking(
          booking.copyWith(
            status: rejected ? BookingStatus.rejected : BookingStatus.canceled,
            endedBy: EndedBy.system,
            reason: reason,
            decidedAt: _now,
          ),
        );
      }
    }
  }

  // ------------------------------------------------------------ booking API

  GroupBookingInfo? group(OfferingId groupId) {
    final config = _configs[groupId];
    if (config == null) return null;
    final policy = _policyOf(config.centerId);
    final registration = policy == null
        ? null
        : (_active(policy.centerId, policy.year.id) ??
              _latest(policy.centerId, policy.year.id));
    final offers = [
      for (final period in _periods.values.where((p) => p.groupId == groupId))
        _offer(period, config),
    ]..sort((a, b) => a.period.startsOn.compareTo(b.period.startsOn));
    return GroupBookingInfo(
      config: config,
      offers: offers,
      registrationGate: _gateFor(config),
      registration: registration,
      registrationPolicy: policy,
    );
  }

  PeriodOffer _offer(BookingPeriod period, GroupBookingConfig config) {
    BookingId? mine;
    for (final b in _mineBookings) {
      if (b.periodId == period.id && rules.holdsSeat(b, _now)) mine = b.id;
    }
    return PeriodOffer(
      period: period,
      availability: rules.periodAvailability(
        period: period,
        config: config,
        periodBookings: _ofPeriod(period.id),
        today: _today,
        now: _now,
      ),
      cancelDeadline: rules.cancellationDeadline(period, _noticeHours(config)),
      holdHours: _holdHours(config),
      studentBookingId: mine,
    );
  }

  BookingOutcome requestBooking(BookingRequest request) {
    final known = _bookingKeys[request.idempotencyKey];
    if (known != null) return BookingRequested(_booking(known)!);
    final config = _configs[request.groupId];
    if (config == null) {
      return const BookingRefused(BookingRefusal.groupNotFound);
    }
    final period = _periods[request.periodId];
    if (period == null || period.groupId != request.groupId) {
      return const BookingRefused(BookingRefusal.periodNotFound);
    }
    final availability = rules.periodAvailability(
      period: period,
      config: config,
      periodBookings: _ofPeriod(period.id),
      today: _today,
      now: _now,
    );
    final refusal = rules.checkBookingRequest(
      config: config,
      period: period,
      availability: availability,
      gate: _gateFor(config),
      studentBookings: [
        for (final b in _mineBookings)
          if (b.groupId == request.groupId) (b, _periods[b.periodId]!),
      ],
      now: _now,
    );
    if (refusal != null) return BookingRefused(refusal);
    // The price and lectures the student reviewed must still be the real ones.
    if ((request.expectedPrice != null &&
            request.expectedPrice != period.price) ||
        (request.expectedSessions != null &&
            request.expectedSessions != period.sessionCount)) {
      return const BookingRefused(BookingRefusal.termsChanged);
    }
    // Two classes of different teachers at the same hours cannot both be
    // attended: refused. (Back-to-back classes are allowed; the screens warn.)
    final clashes = findConflicts(
      candidate: period.sessions,
      held: _heldSessions(excluding: period.id),
    );
    if (clashes.any((c) => c.kind == ConflictKind.overlap)) {
      return const BookingRefused(BookingRefusal.timeConflict);
    }
    final created = rules.newBooking(
      id: BookingId(_next('booking')),
      studentId: DemoStudent.id,
      period: period,
      idempotencyKey: request.idempotencyKey,
      now: _now,
      holdHours: _holdHours(config),
      isDemo: true,
    );
    _bookings.add(created);
    _bookingKeys[request.idempotencyKey] = created.id;
    return BookingRequested(created);
  }

  /// The sessions of the student's other live bookings (pending requests whose
  /// hold has not ended and confirmed bookings), for the clash check.
  List<(BookingId, List<PeriodSession>)> _heldSessions({PeriodId? excluding}) =>
      [
        for (final b in _mineBookings)
          if (rules.holdsSeat(b, _now) && b.periodId != excluding)
            (b.id, b.sessions ?? _periods[b.periodId]!.sessions),
      ];

  BookingDetails _details(Booking booking) {
    final period = _periods[booking.periodId]!;
    final config = _configs[booking.groupId]!;
    final gate = _gateFor(config);
    final view = rules.bookingView(booking, period, _now);
    final policy = _policyOf(config.centerId);
    final registration = policy == null
        ? null
        : (_active(policy.centerId, policy.year.id) ??
              _latest(policy.centerId, policy.year.id));
    return BookingDetails(
      booking: booking,
      period: period,
      view: view,
      cancelDeadline: rules.cancellationDeadline(period, _noticeHours(config)),
      registrationStatus: registration?.status,
      awaitingRegistration:
          view == BookingView.awaiting && gate == RegistrationGate.pending,
    );
  }

  List<BookingDetails> bookings() => [
    for (final b in _mineBookings) _details(b),
  ]..sort((a, b) => b.booking.requestedAt.compareTo(a.booking.requestedAt));

  BookingDetails? bookingById(BookingId id) {
    final booking = _booking(id);
    return booking == null ? null : _details(booking);
  }

  CancelOutcome cancelBooking(BookingId id) {
    final booking = _booking(id);
    if (booking == null) return const CancelRefused(rules.NotCancelable());
    final period = _periods[booking.periodId]!;
    final config = _configs[booking.groupId]!;
    final decision = rules.cancellationDecision(
      booking,
      period,
      _now,
      _noticeHours(config),
    );
    if (decision is! CancelAllowed) return CancelRefused(decision);
    final canceled = rules.canceledBooking(
      booking,
      by: EndedBy.student,
      now: _now,
    );
    _replaceBooking(canceled);
    return BookingCanceled(canceled);
  }

  ScheduleSnapshot schedule() => rules.buildSchedule(
    bookings: bookings(),
    registrations: _mineRegistrations,
    now: _now,
  );

  // ------------------------------------------------------- Demo controls
  //
  // Simulated decisions, for reviewing every status and state. They are NOT a
  // staff tool and are never reachable in release builds.

  /// Simulated staff confirm a pending registration (the latest version, unless
  /// [version] says what staff saw).
  RegistrationOutcome confirmRegistration(RegistrationId id, {int? version}) =>
      _change(
        id,
        (r) => reg.confirmRegistration(
          r,
          version: version ?? r.versionNumber,
          now: _now,
        ),
      );

  RegistrationOutcome rejectRegistration(
    RegistrationId id,
    String reason, {
    int? version,
  }) {
    final outcome = _change(
      id,
      (r) => reg.rejectRegistration(
        r,
        version: version ?? r.versionNumber,
        reason: reason,
        now: _now,
      ),
    );
    if (outcome is RegistrationAccepted) {
      _cascadeRegistrationEnded(
        outcome.registration,
        'Registration not approved',
      );
    }
    return outcome;
  }

  RegistrationOutcome returnForCorrection(
    RegistrationId id,
    String message, {
    int? version,
  }) => _change(
    id,
    (r) => reg.returnForCorrection(
      r,
      version: version ?? r.versionNumber,
      message: message,
    ),
  );

  RegistrationOutcome cancelRegistrationByCenter(
    RegistrationId id,
    String reason,
  ) {
    final outcome = _change(
      id,
      (r) => reg.cancelRegistration(
        r,
        by: EndedBy.center,
        now: _now,
        reason: reason,
      ),
    );
    if (outcome is RegistrationAccepted) {
      _cascadeRegistrationEnded(outcome.registration, reason);
    }
    return outcome;
  }

  /// Staff record that the fee was received at the center (information only).
  void markRegistrationFeeReceived(RegistrationId id) {
    final r = _registration(id);
    if (r != null) _replaceRegistration(reg.markFeeReceived(r, _today));
  }

  /// Staff apply the student's open correction request for [id].
  RegistrationOutcome applyCorrection(RegistrationId id) {
    for (final request in _corrections) {
      if (request.registrationId == id && request.isOpen) {
        final outcome = _change(
          id,
          (r) =>
              reg.applyRequestedCorrection(r, request.proposed, _catalog, _now),
        );
        if (outcome is RegistrationAccepted) {
          final i = _corrections.indexOf(request);
          _corrections[i] = CorrectionRequest(
            id: request.id,
            registrationId: request.registrationId,
            proposed: request.proposed,
            note: request.note,
            createdAt: request.createdAt,
            appliedAt: _now,
          );
        }
        return outcome;
      }
    }
    return const RegistrationRefused(RegistrationRefusal.notFound);
  }

  /// Staff allow one more submission and answer the open retry request.
  void allowAnotherSubmission(CenterId centerId) {
    final policy = _policies[centerId];
    if (policy == null) return;
    final key = (centerId, policy.year.id);
    _granted[key] = (_granted[key] ?? 0) + 1;
    for (var i = 0; i < _retries.length; i++) {
      final r = _retries[i];
      if (r.centerId == centerId && r.yearId == policy.year.id && r.isOpen) {
        _retries[i] = RetryRequest(
          id: r.id,
          centerId: r.centerId,
          yearId: r.yearId,
          createdAt: r.createdAt,
          message: r.message,
          answeredAt: _now,
        );
      }
    }
  }

  /// Simulated staff confirm a pending booking.
  BookingDecision confirmBookingByCenter(BookingId id) {
    final booking = _booking(id);
    if (booking == null) {
      return const BookingDecisionRefused(ConfirmRefusal.notFound);
    }
    final outcome = rules.confirmBooking(
      booking,
      _periods[booking.periodId]!,
      gate: _gateFor(_configs[booking.groupId]!),
      now: _now,
    );
    if (outcome is BookingDecided) _replaceBooking(outcome.booking);
    return outcome;
  }

  BookingDecision rejectBookingByCenter(BookingId id, String reason) {
    final booking = _booking(id);
    if (booking == null) {
      return const BookingDecisionRefused(ConfirmRefusal.notFound);
    }
    final outcome = rules.rejectBooking(booking, reason: reason, now: _now);
    if (outcome is BookingDecided) _replaceBooking(outcome.booking);
    return outcome;
  }

  /// The center cancels a booking (a reason is required).
  void cancelBookingByCenter(BookingId id, String reason) {
    final booking = _booking(id);
    if (booking == null) return;
    if (booking.status == BookingStatus.pending ||
        booking.status == BookingStatus.confirmed) {
      _replaceBooking(
        rules.canceledBooking(
          booking,
          by: EndedBy.center,
          now: _now,
          reason: reason,
        ),
      );
    }
  }

  /// The cleanup job: records unanswered, expired holds. **Nothing depends on
  /// it running:** expired holds are already excluded from every check at read
  /// time. Returns how many it recorded.
  int runExpiryCleanup() {
    var recorded = 0;
    for (final booking in [..._bookings]) {
      if (booking.status == BookingStatus.pending &&
          !_now.isBefore(booking.holdEndsAt)) {
        _replaceBooking(
          booking.copyWith(
            status: BookingStatus.canceled,
            endedBy: EndedBy.system,
            reason: 'No decision in time',
            expiredHold: true,
            decidedAt: _now,
          ),
        );
        recorded++;
      }
    }
    return recorded;
  }

  /// Moves the demo clock forward.
  void advanceClock(Duration by) => clock.advance(by);

  /// Other (fictional) students take [count] seats of [periodId], to show
  /// "the last seat" and "no seats left through Thanawia".
  void takeSeatsByOthers(
    PeriodId periodId,
    int count, {
    bool confirmed = true,
  }) {
    final period = _periods[periodId];
    if (period == null) return;
    for (var i = 0; i < count; i++) {
      final id = BookingId(_next('booking'));
      _bookings.add(
        Booking(
          id: id,
          studentId: StudentId('demo-other-$_serial'),
          groupId: period.groupId,
          periodId: periodId,
          status: confirmed ? BookingStatus.confirmed : BookingStatus.pending,
          requestedAt: _now,
          holdEndsAt: _now.add(const Duration(hours: 48)),
          idempotencyKey: 'demo-other-$id',
          sessions: confirmed ? period.sessions : null,
          decidedAt: confirmed ? _now : null,
          isDemo: true,
        ),
      );
    }
  }

  /// Sets the period's Thanawia quota. Refused (returns `false`) when it would
  /// fall below the seats already consumed.
  bool setQuota(PeriodId id, int quota) {
    final period = _periods[id];
    if (period == null) return false;
    if (quota < rules.seatsConsumed(_ofPeriod(id), _now)) return false;
    _periods[id] = period.copyWith(quota: quota, quotaConfirmedOn: _today);
    return true;
  }

  /// Staff confirm the quota unchanged (today).
  void confirmQuota(PeriodId id) {
    final period = _periods[id];
    if (period != null) {
      _periods[id] = period.copyWith(quotaConfirmedOn: _today);
    }
  }

  /// Makes the quota confirmation older than the freshness limit.
  void markQuotaStale(PeriodId id) {
    final period = _periods[id];
    if (period != null) {
      _periods[id] = period.copyWith(
        quotaConfirmedOn: _today.addDays(-(rules.quotaFreshnessDays + 1)),
      );
    }
  }

  /// Closes or reopens a period for new bookings.
  void setBookingsOpen(PeriodId id, {required bool open}) {
    final period = _periods[id];
    if (period != null) _periods[id] = period.copyWith(bookingsOpen: open);
  }

  /// Staff cancel the session on [date]: it leaves the period and every
  /// confirmed booking of it (no refunds or credits in the app).
  bool cancelSession(PeriodId id, CalendarDate date) {
    final period = _periods[id];
    if (period == null) return false;
    final remaining = [
      for (final s in period.sessions)
        if (s.date != date) s,
    ];
    if (remaining.isEmpty || remaining.length == period.sessions.length) {
      return false;
    }
    _periods[id] = period.copyWith(sessions: remaining);
    for (final booking in [..._ofPeriod(id)]) {
      final fixed = booking.sessions;
      if (booking.status == BookingStatus.confirmed && fixed != null) {
        _replaceBooking(
          booking.copyWith(
            sessions: [
              for (final s in fixed)
                if (s.date != date) s,
            ],
          ),
        );
      }
    }
    return true;
  }

  /// Staff add a make-up session to a period and its confirmed bookings.
  bool addSession(PeriodId id, PeriodSession session) {
    final period = _periods[id];
    if (period == null ||
        session.date.isBefore(period.startsOn) ||
        session.date.isAfter(period.endsOn)) {
      return false;
    }
    _periods[id] = period.copyWith(sessions: [...period.sessions, session]);
    for (final booking in [..._ofPeriod(id)]) {
      final fixed = booking.sessions;
      if (booking.status == BookingStatus.confirmed && fixed != null) {
        _replaceBooking(booking.copyWith(sessions: [...fixed, session]));
      }
    }
    return true;
  }

  /// Opens or closes the registration window of [centerId].
  void setRegistrationWindowOpen(CenterId centerId, {required bool open}) {
    final p = _policies[centerId];
    if (p == null) return;
    _policies[centerId] = RegistrationPolicy(
      centerId: p.centerId,
      year: p.year,
      enabled: p.enabled,
      opensOn: open
          ? CalendarDate(p.year.startsOn.year, 8, 1)
          : _today.addDays(-30),
      closesOn: open
          ? CalendarDate(p.year.endsOn.year, 1, 31)
          : _today.addDays(-1),
      fee: p.fee,
      submissionLimit: p.submissionLimit,
      holdHours: p.holdHours,
      cancelNoticeHours: p.cancelNoticeHours,
      isDemo: p.isDemo,
    );
  }

  /// Sets the center's submission limit (configurable, RB-21).
  void setSubmissionLimit(CenterId centerId, int limit) {
    final p = _policies[centerId];
    if (p == null) return;
    _policies[centerId] = RegistrationPolicy(
      centerId: p.centerId,
      year: p.year,
      enabled: p.enabled,
      opensOn: p.opensOn,
      closesOn: p.closesOn,
      fee: p.fee,
      submissionLimit: limit,
      holdHours: p.holdHours,
      cancelNoticeHours: p.cancelNoticeHours,
      isDemo: p.isDemo,
    );
  }

  /// Every group the world can book.
  List<OfferingId> get groupIds => List.unmodifiable(_configs.keys);

  /// Center names by ID.
  Map<CenterId, String> centerNames() => {
    for (final c in _data.centers) c.id: c.name,
  };

  /// What the student sees to recognise [id] in a list (names only).
  GroupSummary? groupSummary(OfferingId id) {
    final offering = _data.offerings.where((o) => o.id == id).firstOrNull;
    if (offering == null) return null;
    final teacher = _data.teachers.firstWhere(
      (t) => t.id == offering.teacherId,
    );
    final subject = _data.subjects.firstWhere(
      (s) => s.id == offering.subjectId,
    );
    final grades = [
      for (final g in _data.grades)
        if (offering.gradeIds.contains(g.id)) g.name,
    ];
    final location = offering.location;
    Branch? branch;
    EducationCenter? center;
    String? area;
    if (location is BranchLocation) {
      branch = _data.branches.firstWhere((b) => b.id == location.branchId);
      center = _data.centers.firstWhere((c) => c.id == branch!.centerId);
      area = _data.areas.where((a) => a.id == branch!.areaId).firstOrNull?.name;
    }
    return GroupSummary(
      groupId: id,
      teacherId: teacher.id,
      teacherName: teacher.name,
      subjectName: subject.name,
      gradeNames: grades.join(', '),
      slots: offering.slots,
      isOnline: location is OnlineLocation,
      groupLabel: offering.groupLabel,
      centerId: center?.id,
      centerName: center?.name,
      branchId: branch?.id,
      branchName: branch?.name,
      areaName: area,
    );
  }

  /// Summaries of every bookable group.
  List<GroupSummary> groupSummaries() => [
    for (final id in _configs.keys) ?groupSummary(id),
  ];

  /// Every period of every group with its seats, soonest first.
  List<(OfferingId, PeriodOffer)> allOffers() => [
    for (final id in _configs.keys)
      for (final offer in group(id)?.offers ?? const <PeriodOffer>[])
        (id, offer),
  ];

  /// The period ids of [groupId], soonest first (for the demo controls and
  /// tests).
  List<PeriodId> periodIds(OfferingId groupId) => [
    for (final p
        in (_periods.values.where((p) => p.groupId == groupId).toList()
          ..sort((a, b) => a.startsOn.compareTo(b.startsOn))))
      p.id,
  ];

  BookingPeriod? periodById(PeriodId id) => _periods[id];

  /// Back to the freshly seeded demo world and the injected clock.
  void reset() {
    clock.reset();
    _seed();
  }
}
