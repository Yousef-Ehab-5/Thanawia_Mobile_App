import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/booking/booking_repository.dart';
import 'package:thanawia/data/booking/booking_rules.dart'
    show BookingOutcome, CancelOutcome;
import 'package:thanawia/data/booking/schedule_repository.dart';
import 'package:thanawia/data/demo/demo_booking_world.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/data/registration/registration_repository.dart';
import 'package:thanawia/data/registration/registration_rules.dart'
    show RegistrationOutcome;

// The Demo implementations of the registration, booking and Schedule
// repositories (ADR-001 amendment A1.3): thin adapters over one shared
// [DemoBookingWorld], a labelled local simulation. They send nothing anywhere.

/// Demo [RegistrationRepository] over the simulated world.
final class DemoRegistrationRepository implements RegistrationRepository {
  const DemoRegistrationRepository(this._world);

  final DemoBookingWorld _world;

  @override
  Future<Result<RegistrationOverview>> overview(CenterId centerId) async {
    final overview = _world.overview(centerId);
    return overview == null ? const Err(NotFoundFailure()) : Ok(overview);
  }

  @override
  Future<Result<List<Registration>>> mine() async =>
      Ok(List.unmodifiable(_world.registrations()));

  @override
  Future<Result<Registration>> get(RegistrationId id) async {
    final registration = _world.registrationById(id);
    return registration == null
        ? const Err(NotFoundFailure())
        : Ok(registration);
  }

  @override
  Future<Result<RegistrationOutcome>> submit(
    RegistrationSubmission submission,
  ) async => Ok(_world.submit(submission));

  @override
  Future<Result<RegistrationOutcome>> edit(
    RegistrationId id,
    RegistrationForm form,
  ) async => Ok(_world.edit(id, form));

  @override
  Future<Result<RegistrationOutcome>> resubmitForReview(
    RegistrationId id,
    RegistrationForm form,
  ) async => Ok(_world.resubmitForReview(id, form));

  @override
  Future<Result<RegistrationOutcome>> updateContact(
    RegistrationId id,
    ContactDetails details,
  ) async => Ok(_world.updateContact(id, details));

  @override
  Future<Result<CorrectionRequestOutcome>> requestCorrection(
    RegistrationId id,
    RegistrationForm proposed,
    String note,
  ) async => Ok(_world.requestCorrection(id, proposed, note));

  @override
  Future<Result<RegistrationOutcome>> cancel(RegistrationId id) async =>
      Ok(_world.cancelRegistration(id));

  @override
  Future<Result<RetryRequestOutcome>> requestRetry(
    CenterId centerId, {
    String? message,
  }) async => Ok(_world.requestRetry(centerId, message: message));
}

/// Demo [BookingRepository] over the simulated world.
final class DemoBookingRepository implements BookingRepository {
  const DemoBookingRepository(this._world);

  final DemoBookingWorld _world;

  @override
  Future<Result<GroupBookingInfo>> group(OfferingId groupId) async {
    final info = _world.group(groupId);
    return info == null ? const Err(NotFoundFailure()) : Ok(info);
  }

  @override
  Future<Result<BookingOutcome>> request(BookingRequest request) async =>
      Ok(_world.requestBooking(request));

  @override
  Future<Result<List<BookingDetails>>> mine() async =>
      Ok(List.unmodifiable(_world.bookings()));

  @override
  Future<Result<BookingDetails>> get(BookingId id) async {
    final details = _world.bookingById(id);
    return details == null ? const Err(NotFoundFailure()) : Ok(details);
  }

  @override
  Future<Result<CancelOutcome>> cancel(BookingId id) async =>
      Ok(_world.cancelBooking(id));
}

/// Demo [ScheduleRepository] over the simulated world.
final class DemoScheduleRepository implements ScheduleRepository {
  const DemoScheduleRepository(this._world);

  final DemoBookingWorld _world;

  @override
  Future<Result<ScheduleSnapshot>> schedule() async => Ok(_world.schedule());
}
