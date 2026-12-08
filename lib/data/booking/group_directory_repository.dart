import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/models/group_summary.dart';
import 'package:thanawia/data/models/ids.dart';

/// Names and schedules of the class groups that can be booked, so lists of
/// bookings, registrations and classes can say what they are about. Read-only.
abstract interface class GroupDirectoryRepository {
  /// Every listed group of [teacherId].
  Future<Result<List<GroupSummary>>> forTeacher(TeacherId teacherId);

  /// Every listed group held at [centerId]. A center's own console passes
  /// [includeUnlisted] to see the others too.
  Future<Result<List<GroupSummary>>> forCenter(
    CenterId centerId, {
    bool includeUnlisted = false,
  });

  /// The groups named by [ids] (unknown ones are left out).
  Future<Result<Map<OfferingId, GroupSummary>>> summaries(
    Iterable<OfferingId> ids,
  );

  /// Center names by ID.
  Future<Result<Map<CenterId, String>>> centerNames();
}

/// The group directory. Throws until overridden (ADR-001).
final groupDirectoryRepositoryProvider = Provider<GroupDirectoryRepository>(
  (ref) => throw UnimplementedError(
    'groupDirectoryRepositoryProvider must be overridden in bootstrap.dart or '
    'in the test.',
  ),
);
