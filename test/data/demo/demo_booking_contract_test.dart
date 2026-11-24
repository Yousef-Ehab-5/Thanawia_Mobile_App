import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/data/booking/booking_repository.dart';
import 'package:thanawia/data/booking/booking_rules.dart';
import 'package:thanawia/data/booking/schedule_repository.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_booking_repositories.dart';
import 'package:thanawia/data/demo/demo_booking_world.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/registration/registration_repository.dart';
import 'package:thanawia/data/registration/registration_rules.dart';

import '../../helpers/registration_booking_contract.dart';

// The Demo implementation against the shared contract. The world starts on a
// fixed day (Tuesday 24 Nov 2026, noon in Cairo), so the periods are:
// November (started), December (open), January (opens 18 Dec).

/// Wires the demo world to the contract.
final class DemoContractHarness implements ContractHarness {
  DemoContractHarness()
    : world = DemoBookingWorld(
        clock: FixedClock(DateTime.utc(2026, 11, 24, 10)),
      ) {
    registrations = DemoRegistrationRepository(world);
    bookings = DemoBookingRepository(world);
    schedule = DemoScheduleRepository(world);
    staff = _DemoStaff(world);
  }

  final DemoBookingWorld world;

  @override
  late final RegistrationRepository registrations;

  @override
  late final BookingRepository bookings;

  @override
  late final ScheduleRepository schedule;

  @override
  late final ContractStaff staff;

  @override
  Clock get clock => world.clock;

  PeriodId _period(OfferingId group, int index) =>
      world.periodIds(group)[index];

  @override
  ContractScenario get scenario => ContractScenario(
    centerId: DemoIds.horizon,
    group: DemoIds.omarShoubra,
    startedPeriod: _period(DemoIds.omarShoubra, 0),
    openPeriod: _period(DemoIds.omarShoubra, 1),
    notYetOpenPeriod: _period(DemoIds.omarShoubra, 2),
    lastSeatGroup: DemoIds.mariamShoubraRegular,
    lastSeatPeriod: _period(DemoIds.mariamShoubraRegular, 0),
    staleQuotaGroup: DemoIds.ahmedShoubra,
    staleQuotaPeriod: _period(DemoIds.ahmedShoubra, 0),
    notEnabledGroup: DemoIds.ahmedOnline,
    notEnabledPeriod: _period(DemoIds.ahmedOnline, 0),
    noRegistrationGroup: DemoIds.omarOnline,
    noRegistrationPeriod: _period(DemoIds.omarOnline, 0),
  );
}

final class _DemoStaff implements ContractStaff {
  _DemoStaff(this._world);

  final DemoBookingWorld _world;

  @override
  Future<RegistrationOutcome> confirmRegistration(
    RegistrationId id, {
    int? version,
  }) async => _world.confirmRegistration(id, version: version);

  @override
  Future<RegistrationOutcome> rejectRegistration(
    RegistrationId id,
    String reason, {
    int? version,
  }) async => _world.rejectRegistration(id, reason, version: version);

  @override
  Future<RegistrationOutcome> returnForCorrection(
    RegistrationId id,
    String message,
  ) async => _world.returnForCorrection(id, message);

  @override
  Future<RegistrationOutcome> applyCorrection(RegistrationId id) async =>
      _world.applyCorrection(id);

  @override
  Future<void> allowAnotherSubmission(CenterId centerId) async =>
      _world.allowAnotherSubmission(centerId);

  @override
  Future<void> setRegistrationWindowOpen({required bool open}) async =>
      _world.setRegistrationWindowOpen(DemoIds.horizon, open: open);

  @override
  Future<BookingDecision> confirmBooking(BookingId id) async =>
      _world.confirmBookingByCenter(id);

  @override
  Future<void> cancelBookingByCenter(BookingId id, String reason) async =>
      _world.cancelBookingByCenter(id, reason);

  @override
  Future<void> takeSeatsByOthers(PeriodId period, int count) async =>
      _world.takeSeatsByOthers(period, count);

  @override
  Future<void> markQuotaStale(PeriodId period) async =>
      _world.markQuotaStale(period);

  @override
  Future<void> confirmQuota(PeriodId period) async =>
      _world.confirmQuota(period);

  @override
  Future<void> advance(Duration by) async => _world.advanceClock(by);

  @override
  Future<int> runExpiryCleanup() async => _world.runExpiryCleanup();
}

void main() {
  registrationBookingContract(
    'Demo (local simulation)',
    DemoContractHarness.new,
  );
}
