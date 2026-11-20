import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/demo/demo_guard.dart';
import 'package:thanawia/data/profile/profile_repository.dart';

/// [ProfileRepository] in memory, for tests (and manual testing in debug and
/// profile builds). It forgets changes on restart and refuses to start in
/// release builds (DS-9).
///
/// **It starts empty**, like a genuine first run: no prefilled student. A test
/// that needs a complete profile passes an explicit one in [initial]; the
/// running app uses `DeviceProfileRepository` in every build instead.
final class DemoProfileRepository implements ProfileRepository {
  DemoProfileRepository({
    StudentPreferences initial = const StudentPreferences(),
    bool releaseBuild = isReleaseBuild,
  }) : _preferences = _start(initial, releaseBuild: releaseBuild);

  StudentPreferences _preferences;

  static StudentPreferences _start(
    StudentPreferences initial, {
    required bool releaseBuild,
  }) {
    ensureDemoDataAllowed(releaseBuild: releaseBuild);
    return initial;
  }

  @override
  Future<StudyLoad> load() async => StudyLoad(
    _preferences,
    firstRun: _preferences == const StudentPreferences(),
  );

  @override
  Future<Result<StudentPreferences>> save(
    StudentPreferences preferences,
  ) async {
    _preferences = preferences;
    return Ok(preferences);
  }
}
