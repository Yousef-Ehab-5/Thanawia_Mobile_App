import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/booking/booking_repository.dart';
import 'package:thanawia/data/booking/booking_rules.dart';
import 'package:thanawia/data/booking/group_directory_repository.dart';
import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/group_summary.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/features/booking/presentation/booking_notifiers.dart';

// A real database answers slowly; a notifier can be rebuilt (a change anywhere
// in the app) or disposed (the student leaves) while it waits. Found on the
// emulator against the local database: the review screen used its ref after
// the wait and threw. These loaders now read their repositories first.

/// Every read waits for [gate].
final class _SlowBookings implements BookingRepository {
  final Completer<void> gate = Completer<void>();
  int groupCalls = 0;

  @override
  Future<Result<GroupBookingInfo>> group(OfferingId groupId) async {
    groupCalls++;
    await gate.future;
    return const Err(OfflineFailure());
  }

  @override
  Future<Result<List<BookingDetails>>> mine() async {
    await gate.future;
    return const Ok([]);
  }

  @override
  Future<Result<BookingDetails>> get(BookingId id) async {
    await gate.future;
    return const Err(NotFoundFailure());
  }

  @override
  Future<Result<BookingOutcome>> request(BookingRequest request) =>
      throw UnimplementedError();

  @override
  Future<Result<CancelOutcome>> cancel(BookingId id) =>
      throw UnimplementedError();
}

final class _EmptyDirectory implements GroupDirectoryRepository {
  @override
  Future<Result<Map<CenterId, String>>> centerNames() async => const Ok({});

  @override
  Future<Result<List<GroupSummary>>> forCenter(
    CenterId centerId, {
    bool includeUnlisted = false,
  }) async => const Ok([]);

  @override
  Future<Result<List<GroupSummary>>> forTeacher(TeacherId teacherId) async =>
      const Ok([]);

  @override
  Future<Result<Map<OfferingId, GroupSummary>>> summaries(
    Iterable<OfferingId> ids,
  ) async => const Ok({});
}

void main() {
  late _SlowBookings bookings;
  late ProviderContainer container;

  setUp(() {
    bookings = _SlowBookings();
    container = ProviderContainer(
      overrides: [
        clockProvider.overrideWithValue(
          FixedClock(DateTime.utc(2026, 11, 26, 10)),
        ),
        bookingRepositoryProvider.overrideWithValue(bookings),
        groupDirectoryRepositoryProvider.overrideWithValue(_EmptyDirectory()),
      ],
    );
    addTearDown(container.dispose);
  });

  const target = BookingTarget(OfferingId('g1'), PeriodId('p1'));

  test('the review survives a rebuild while the database answers', () async {
    final sub = container.listen(bookingReviewProvider(target), (_, _) {});
    // A change elsewhere rebuilds the notifier mid-load (the old ref is gone).
    container.read(dataRevisionProvider.notifier).changed();
    container.read(bookingReviewProvider(target));
    expect(bookings.groupCalls, 2);
    bookings.gate.complete();
    await pumpEventQueue();
    // No "Ref used after dispose" error reached the zone, and the live
    // notifier settled on its own answer.
    expect(
      container.read(bookingReviewProvider(target)),
      isA<BookingReviewFailed>(),
    );
    sub.close();
  });

  test('the review survives being left while the database answers', () async {
    final sub = container.listen(bookingReviewProvider(target), (_, _) {});
    sub.close();
    await pumpEventQueue();
    bookings.gate.complete();
    await pumpEventQueue();
  });
}
