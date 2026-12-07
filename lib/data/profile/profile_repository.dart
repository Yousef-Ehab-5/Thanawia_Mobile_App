import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/listings/study_fit.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/ids.dart';

/// The student's study details: the default scope of Home and Explore (S04
/// §4.1, S05 E-1) and what onboarding asks for (S03). Every field may be `null`,
/// meaning "not chosen yet"; whether the details are **complete** is decided by
/// the catalog (`checkStudy`), never here.
///
/// - [gradeId], [areaId]: always required for a complete profile.
/// - [systemChoice]: a decided system, or [UndecidedSystem] (Secondary 1 only).
/// - [trackId]: only when the (system, grade) pair has tracks, and **never
///   chosen by the app**.
final class StudentPreferences {
  const StudentPreferences({
    this.areaId,
    this.gradeId,
    this.systemChoice,
    this.trackId,
  });

  final AreaId? areaId;
  final GradeId? gradeId;
  final SystemChoice? systemChoice;
  final AcademicTrackId? trackId;

  /// A copy with a new area; pass `null` to clear it. Grade, system and track
  /// are untouched (the Home area picker never changes them).
  StudentPreferences withArea(AreaId? areaId) => StudentPreferences(
    areaId: areaId,
    gradeId: gradeId,
    systemChoice: systemChoice,
    trackId: trackId,
  );

  @override
  bool operator ==(Object other) =>
      other is StudentPreferences &&
      other.areaId == areaId &&
      other.gradeId == gradeId &&
      other.systemChoice == systemChoice &&
      other.trackId == trackId;

  @override
  int get hashCode => Object.hash(areaId, gradeId, systemChoice, trackId);

  @override
  String toString() =>
      'StudentPreferences($areaId, $gradeId, $systemChoice, $trackId)';
}

/// What reading the saved study details found (S03 §9). Reading **never**
/// changes what is stored.
enum StudyRecovery {
  /// Nothing to recover: a genuine first run (no record) or a valid record.
  none,

  /// A recognizable version 1 record with some invalid or missing fields: the
  /// individually valid selections were kept, in dependency order.
  partlyInvalid,

  /// A corrupted, unreadable, wrong-type or unsupported-version record, or a
  /// read that failed: **nothing** was interpreted or recovered.
  unreadable,
}

/// The result of loading the saved study details.
final class StudyLoad {
  const StudyLoad(
    this.preferences, {
    this.recovery = StudyRecovery.none,
    this.firstRun = false,
  });

  /// The valid selections only; empty after a first run or an unreadable record.
  final StudentPreferences preferences;
  final StudyRecovery recovery;

  /// Nothing was stored: a genuine first run (no warning is shown).
  final bool firstRun;
}

/// Reads and stores the student's study details (ADR-001, S03 §9).
///
/// - `DeviceProfileRepository`: the device storage, used in **every** build.
///   It holds the student's own choices, not demo data.
/// - `DemoProfileRepository`: in memory, for tests; it starts empty.
/// - The signed-in profile (Phase 8) implements the same contract.
abstract interface class ProfileRepository {
  /// Reads the saved details. Never throws, never writes.
  Future<StudyLoad> load();

  /// Persists [preferences]; callers publish them only after [Ok]. A real
  /// implementation refuses details that are not complete and valid (a draft is
  /// never stored) and reports a failed write as an [Err].
  Future<Result<StudentPreferences>> save(StudentPreferences preferences);
}

/// The [ProfileRepository] in use, chosen in `bootstrap.dart`.
final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => throw UnimplementedError(
    'profileRepositoryProvider must be overridden in bootstrap.dart or in '
    'the test.',
  ),
);

/// The student's current study details, shared by every screen.
///
/// Writes persist first, then publish (ADR-001): the state changes only after
/// the repository confirms. Kept alive for the whole session.
final studentPreferencesProvider =
    AsyncNotifierProvider<StudentPreferencesNotifier, StudentPreferences>(
      StudentPreferencesNotifier.new,
    );

/// The ID of the signed-in account whose details these are, or `null` when the
/// app runs without accounts (tests, device-only storage). The composition root
/// overrides it with the account; when it changes (sign in, sign out) the study
/// details are read again for the new student.
final accountScopeProvider = Provider<String?>((ref) => null);

class StudentPreferencesNotifier extends AsyncNotifier<StudentPreferences> {
  StudyLoad _loaded = const StudyLoad(StudentPreferences());

  /// What the start-up read found, for the recovery notice (S03 §8).
  StudyRecovery get recovery => _loaded.recovery;

  /// Whether the start-up read found nothing stored (a genuine first run).
  bool get firstRun => _loaded.firstRun;

  @override
  Future<StudentPreferences> build() async {
    // Reading it makes the details reload for another student.
    ref.watch(accountScopeProvider);
    _loaded = await ref.read(profileRepositoryProvider).load();
    return _loaded.preferences;
  }

  /// Changes the area only (the Home area picker, S03 §6.4); `null` clears it.
  /// Returns the failure if it could not be saved (the state is then
  /// unchanged).
  Future<Failure?> changeArea(AreaId? areaId) async =>
      saveAll((await future).withArea(areaId));

  /// Replaces all study details (onboarding and Study preferences). Returns the
  /// failure if it could not be saved: the state is then unchanged and nothing
  /// was published.
  Future<Failure?> saveAll(StudentPreferences preferences) async {
    final result = await ref.read(profileRepositoryProvider).save(preferences);
    switch (result) {
      case Ok(:final value):
        state = AsyncData(value);
        return null;
      case Err(:final failure):
        return failure;
    }
  }
}

/// The area the student is looking at on Home, when it is not their own:
/// browsing never changes the saved (residential) area, which only Study
/// preferences and sign-up do. Held for the running session only; it goes back
/// to the saved area when that area is changed or another account signs in.
final browsingAreaProvider = NotifierProvider<BrowsingAreaNotifier, AreaId?>(
  BrowsingAreaNotifier.new,
);

class BrowsingAreaNotifier extends Notifier<AreaId?> {
  @override
  AreaId? build() {
    ref.watch(accountScopeProvider);
    ref.listen(studentPreferencesProvider.select((p) => p.value?.areaId), (
      before,
      after,
    ) {
      if (before != null && before != after) state = null;
    });
    return null;
  }

  /// Looks at [area] instead of the saved one; the saved one (or `null`) ends
  /// the browsing.
  void show(AreaId? area) {
    final saved = ref.read(studentPreferencesProvider).value?.areaId;
    state = area == saved ? null : area;
  }
}

/// What discovery (Home, Explore, the profiles) works with: the saved details,
/// in the area being [browsing] when there is one.
StudentPreferences discoveryPreferences(
  StudentPreferences saved,
  AreaId? browsing,
) => browsing == null ? saved : saved.withArea(browsing);

/// The student's studies for matching classes, or null while the system (or
/// grade) is not chosen: then no class is ranked by fit.
StudyProfile? studyProfileOf(StudentPreferences p) {
  final grade = p.gradeId;
  return switch (p.systemChoice) {
    DecidedSystem(:final id) when grade != null => StudyProfile(
      systemId: id,
      gradeId: grade,
      trackId: p.trackId,
    ),
    _ => null,
  };
}
