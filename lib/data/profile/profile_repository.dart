import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/models/ids.dart';

/// The student's chosen area and grade: the default scope of Home and Explore
/// (S04 §4.1, S05 E-1). `null` means "not chosen yet" (Home then asks the
/// student to choose an area).
final class StudentPreferences {
  const StudentPreferences({this.areaId, this.gradeId});

  final AreaId? areaId;
  final GradeId? gradeId;

  /// A copy with a new area; pass `null` to clear it.
  StudentPreferences withArea(AreaId? areaId) =>
      StudentPreferences(areaId: areaId, gradeId: gradeId);

  /// A copy with a new grade; pass `null` to clear it.
  StudentPreferences withGrade(GradeId? gradeId) =>
      StudentPreferences(areaId: areaId, gradeId: gradeId);

  @override
  bool operator ==(Object other) =>
      other is StudentPreferences &&
      other.areaId == areaId &&
      other.gradeId == gradeId;

  @override
  int get hashCode => Object.hash(areaId, gradeId);

  @override
  String toString() => 'StudentPreferences($areaId, $gradeId)';
}

/// Reads and stores the student's preferences (ADR-001).
///
/// - `DemoProfileRepository` (now): in memory, with the approved demo defaults;
///   nothing survives a restart.
/// - Device storage (Phase 5, onboarding) and the signed-in profile (Phase 8)
///   implement the same contract.
abstract interface class ProfileRepository {
  /// The saved preferences, or the starting defaults.
  Future<StudentPreferences> load();

  /// Persists [preferences]; callers publish them only after [Ok].
  Future<Result<StudentPreferences>> save(StudentPreferences preferences);
}

/// The [ProfileRepository] in use, chosen in `bootstrap.dart`.
final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => throw UnimplementedError(
    'profileRepositoryProvider must be overridden in bootstrap.dart or in '
    'the test.',
  ),
);

/// The student's current preferences, shared by Home and Explore.
///
/// Writes persist first, then publish (ADR-001): the state changes only after
/// the repository confirms. Kept alive for the whole session.
final studentPreferencesProvider =
    AsyncNotifierProvider<StudentPreferencesNotifier, StudentPreferences>(
      StudentPreferencesNotifier.new,
    );

class StudentPreferencesNotifier extends AsyncNotifier<StudentPreferences> {
  @override
  Future<StudentPreferences> build() =>
      ref.read(profileRepositoryProvider).load();

  /// Changes the area; `null` clears it. Returns the failure if it could not
  /// be saved (the state is then unchanged).
  Future<Failure?> changeArea(AreaId? areaId) async =>
      _change((current) => current.withArea(areaId));

  /// Changes the grade; `null` clears it (all grades).
  Future<Failure?> changeGrade(GradeId? gradeId) async =>
      _change((current) => current.withGrade(gradeId));

  Future<Failure?> _change(
    StudentPreferences Function(StudentPreferences) change,
  ) async {
    final current = await future;
    final result = await ref
        .read(profileRepositoryProvider)
        .save(change(current));
    switch (result) {
      case Ok(:final value):
        state = AsyncData(value);
        return null;
      case Err(:final failure):
        return failure;
    }
  }
}
