import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/booking/booking_rules.dart'
    show
        BookingDecided,
        BookingDecision,
        BookingDecisionRefused,
        ConfirmRefusal;
import 'package:thanawia/data/booking/group_directory_repository.dart';
import 'package:thanawia/data/booking/notification_rules.dart';
import 'package:thanawia/data/booking/notifications_repository.dart';
import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/demo/demo_booking_world.dart';
import 'package:thanawia/data/models/group_summary.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/registration/registration_rules.dart'
    show RegistrationAccepted, RegistrationOutcome, RegistrationRefused;

// Prototype adapters over the shared [DemoBookingWorld] (a labelled local
// simulation; nothing is sent anywhere): the group directory, the in-app
// notification feed, and the simulated center-staff console.

/// Demo [GroupDirectoryRepository].
final class DemoGroupDirectoryRepository implements GroupDirectoryRepository {
  const DemoGroupDirectoryRepository(this._world);

  final DemoBookingWorld _world;

  @override
  Future<Result<List<GroupSummary>>> forTeacher(TeacherId teacherId) async =>
      Ok([
        for (final g in _world.groupSummaries())
          if (g.teacherId == teacherId) g,
      ]);

  @override
  Future<Result<List<GroupSummary>>> forCenter(
    CenterId centerId, {
    bool includeUnlisted = false,
  }) async => Ok([
    for (final g in _world.groupSummaries())
      if (g.centerId == centerId) g,
  ]);

  @override
  Future<Result<Map<OfferingId, GroupSummary>>> summaries(
    Iterable<OfferingId> ids,
  ) async => Ok({for (final id in ids) id: ?_world.groupSummary(id)});

  @override
  Future<Result<Map<CenterId, String>>> centerNames() async =>
      Ok(_world.centerNames());
}

/// Demo [NotificationsRepository]: the feed is derived from the student's own
/// records at the demo clock's "now".
final class DemoNotificationsRepository implements NotificationsRepository {
  const DemoNotificationsRepository(this._world);

  final DemoBookingWorld _world;

  @override
  Future<Result<List<AppNotification>>> feed() async {
    final bookings = _world.bookings();
    return Ok(
      buildNotifications(
        registrations: _world.registrations(),
        bookings: bookings,
        groups: {
          for (final b in bookings)
            b.booking.groupId: ?_world.groupSummary(b.booking.groupId),
        },
        centerNames: _world.centerNames(),
        now: _world.clock.now(),
      ),
    );
  }
}

/// Demo [StaffRepository]: simulated decisions on the student's requests.
final class DemoStaffRepository implements StaffRepository {
  const DemoStaffRepository(this._world);

  final DemoBookingWorld _world;

  @override
  Future<Result<StaffConsole>> console() async {
    final groups = {for (final g in _world.groupSummaries()) g.groupId: g};
    return Ok(
      StaffConsole(
        now: _world.clock.now(),
        registrations: _world.registrations(),
        bookings: _world.bookings(),
        groups: groups,
        centerNames: _world.centerNames(),
        periods: [
          for (final (id, offer) in _world.allOffers())
            if (groups[id] case final g?)
              StaffPeriodRow(
                group: g,
                period: offer.period,
                availability: offer.availability,
              ),
        ],
      ),
    );
  }

  Result<StaffResult> _registration(RegistrationOutcome outcome, String done) =>
      Ok(switch (outcome) {
        RegistrationAccepted() => StaffResult(ok: true, message: done),
        RegistrationRefused(:final reason) => StaffResult(
          ok: false,
          message: 'Not done: ${reason.name}.',
        ),
      });

  Result<StaffResult> _booking(BookingDecision outcome, String done) =>
      Ok(switch (outcome) {
        BookingDecided() => StaffResult(ok: true, message: done),
        BookingDecisionRefused(:final reason) => StaffResult(
          ok: false,
          message: switch (reason) {
            ConfirmRefusal.registrationNotConfirmed =>
              'Confirm the student\'s registration first.',
            ConfirmRefusal.expired =>
              'The hold expired, so this request can\'t be confirmed.',
            ConfirmRefusal.notPending => 'This request is no longer pending.',
            ConfirmRefusal.notFound => 'Request not found.',
            ConfirmRefusal.noSeats =>
              'No seat is left in this period, so it can\'t be confirmed.',
            ConfirmRefusal.reasonRequired =>
              'Give the student a reason for the rejection.',
          },
        ),
      });

  @override
  Future<Result<StaffResult>> confirmRegistration(RegistrationId id) async =>
      _registration(_world.confirmRegistration(id), 'Registration confirmed.');

  @override
  Future<Result<StaffResult>> rejectRegistration(
    RegistrationId id,
    String reason,
  ) async => _registration(
    _world.rejectRegistration(id, reason),
    'Registration rejected.',
  );

  @override
  Future<Result<StaffResult>> returnForCorrection(
    RegistrationId id,
    String message,
  ) async => _registration(
    _world.returnForCorrection(id, message),
    'Returned to the student for correction.',
  );

  @override
  Future<Result<StaffResult>> markFeeReceived(RegistrationId id) async {
    _world.markRegistrationFeeReceived(id);
    return const Ok(
      StaffResult(ok: true, message: 'Fee recorded as received.'),
    );
  }

  @override
  Future<Result<StaffResult>> confirmBooking(BookingId id) async =>
      _booking(_world.confirmBookingByCenter(id), 'Booking confirmed.');

  @override
  Future<Result<StaffResult>> rejectBooking(
    BookingId id,
    String reason,
  ) async =>
      _booking(_world.rejectBookingByCenter(id, reason), 'Booking rejected.');

  @override
  Future<Result<StaffResult>> cancelBooking(BookingId id, String reason) async {
    _world.cancelBookingByCenter(id, reason);
    return const Ok(StaffResult(ok: true, message: 'Booking canceled.'));
  }

  @override
  Future<Result<StaffResult>> setQuota(PeriodId id, int quota) async {
    final ok = _world.setQuota(id, quota);
    return Ok(
      StaffResult(
        ok: ok,
        message: ok
            ? 'Seats updated.'
            : 'That is fewer than the seats already taken.',
      ),
    );
  }

  @override
  Future<Result<StaffResult>> advanceClock(Duration by) async {
    _world.clock.advance(by);
    return Ok(
      StaffResult(
        ok: true,
        message: 'Demo clock moved forward ${by.inHours} hours.',
      ),
    );
  }

  @override
  Future<Result<StaffResult>> reset() async {
    _world.reset();
    return const Ok(
      StaffResult(ok: true, message: 'Demo data reset to the start.'),
    );
  }
}
