import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/catalog/subject_scope.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_data_set.dart';
import 'package:thanawia/data/demo/demo_guard.dart';
import 'package:thanawia/data/listings/listing_query.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/listings/listings_repository.dart';
import 'package:thanawia/data/listings/snapshot_listings_repository.dart';
import 'package:thanawia/data/models/area.dart';
import 'package:thanawia/data/models/grade.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/subject.dart';

/// [ListingsRepository] over fictional, in-memory demo data.
///
/// Used in debug and profile builds when no backend is configured, and as the
/// fake in tests (ADR-001). It refuses to start in release builds (DS-9).
///
/// The matching and sorting are the shared [SnapshotListingsRepository], so a
/// teacher's schedule and price are identical on Home, Explore, the teacher
/// profile and the center profile, and identical to what the Supabase
/// repository shows for the same records.
final class DemoListingsRepository implements ListingsRepository {
  /// [data] defaults to the approved demo data set. [releaseBuild] exists so
  /// tests can check the release guard.
  DemoListingsRepository({
    required Clock clock,
    DemoDataSet? data,
    bool releaseBuild = isReleaseBuild,
  }) : _engine = SnapshotListingsRepository(
         clock: clock,
         snapshot: _load(data, releaseBuild: releaseBuild).toSnapshot(),
       );

  final SnapshotListingsRepository _engine;

  static DemoDataSet _load(DemoDataSet? data, {required bool releaseBuild}) {
    ensureDemoDataAllowed(releaseBuild: releaseBuild);
    return data ?? approvedDemoData();
  }

  @override
  Future<Result<List<Subject>>> subjects() => _engine.subjects();

  @override
  Future<Result<List<Grade>>> grades() => _engine.grades();

  @override
  Future<Result<List<Area>>> areas() => _engine.areas();

  /// The fictional demo world uses the bundled track table (no database).
  @override
  Future<Result<Map<AcademicTrackId, Set<SubjectId>>?>> trackSubjects() async =>
      Ok(subjectsByTrack);

  @override
  Future<Result<ListingPage<TeacherSummary>>> searchTeachers(
    TeacherSearch search,
  ) => _engine.searchTeachers(search);

  @override
  Future<Result<ListingPage<CenterSummary>>> searchCenters(
    CenterSearch search,
  ) => _engine.searchCenters(search);

  @override
  Future<Result<TeacherProfile>> teacherProfile(TeacherId id) =>
      _engine.teacherProfile(id);

  @override
  Future<Result<CenterProfile>> centerProfile(CenterId id) =>
      _engine.centerProfile(id);
}
