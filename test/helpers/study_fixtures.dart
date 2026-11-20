import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/data/profile/study_storage.dart';

// Explicit fixtures for tests of study details. A COMPLETE profile is a fixture
// here, never an app default and never demo data: the running app starts empty
// (a genuine first run) and shows onboarding.

/// A complete Thanaweya Amma student: Shoubra, Secondary 3, Science (or the
/// given area and grade, with the grade's first Thanaweya Amma track when it
/// has any).
StudentPreferences studentFixture({
  AreaId area = shoubraArea,
  GradeId grade = secondary3,
}) => StudentPreferences(
  areaId: area,
  gradeId: grade,
  systemChoice: const DecidedSystem(thanaweyaAmma),
  trackId: switch (grade) {
    secondary3 => taScience,
    secondary2 => taScientific,
    _ => null,
  },
);

/// A storage fake that keeps one string, records every call, and can be told to
/// fail. The same instance given to a second repository simulates an app
/// restart.
class FakeStudyStorage implements StudyStorage {
  FakeStudyStorage([this.stored]);

  /// What is stored right now (`null` = nothing).
  String? stored;

  /// While true, reads throw (a storage read failure).
  bool failReads = false;

  /// While true, writes throw (a storage write failure).
  bool failWrites = false;

  int reads = 0;

  /// Every value written, in order.
  final List<String> writes = [];

  @override
  Future<String?> read() async {
    reads++;
    if (failReads) throw StateError('read failed');
    return stored;
  }

  @override
  Future<void> write(String value) async {
    if (failWrites) throw StateError('write failed');
    writes.add(value);
    stored = value;
  }
}
