import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_guard.dart';
import 'package:thanawia/data/profile/profile_repository.dart';

/// [ProfileRepository] in memory, for debug and profile builds. It starts with
/// the approved demo defaults (Shoubra, Secondary 3: S04, S05 §13) and forgets
/// changes on restart. Refuses to start in release builds (DS-9).
final class DemoProfileRepository implements ProfileRepository {
  DemoProfileRepository({
    StudentPreferences? initial,
    bool releaseBuild = isReleaseBuild,
  }) : _preferences = _start(initial, releaseBuild: releaseBuild);

  StudentPreferences _preferences;

  static StudentPreferences _start(
    StudentPreferences? initial, {
    required bool releaseBuild,
  }) {
    ensureDemoDataAllowed(releaseBuild: releaseBuild);
    return initial ??
        const StudentPreferences(
          areaId: DemoIds.shoubra,
          gradeId: DemoIds.secondary3,
        );
  }

  @override
  Future<StudentPreferences> load() async => _preferences;

  @override
  Future<Result<StudentPreferences>> save(
    StudentPreferences preferences,
  ) async {
    _preferences = preferences;
    return Ok(preferences);
  }
}
