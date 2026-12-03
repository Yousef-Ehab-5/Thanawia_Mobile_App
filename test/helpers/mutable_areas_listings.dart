import 'dart:async';

import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/listings/listing_query.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/listings/listings_repository.dart';
import 'package:thanawia/data/models/area.dart';
import 'package:thanawia/data/models/grade.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/subject.dart';

/// A catalog whose list of areas an administrator can change while the app is
/// open; everything else is the demo's.
final class MutableAreasListings implements ListingsRepository {
  MutableAreasListings(this._base, this.current);

  final ListingsRepository _base;
  List<Area> current;

  /// While set, `areas()` waits for it (the first read of the areas still
  /// running).
  Completer<void>? holdAreas;

  @override
  Future<Result<List<Area>>> areas() async {
    final wait = holdAreas;
    if (wait != null) await wait.future;
    return Ok(List.of(current));
  }

  @override
  Future<Result<List<Subject>>> subjects() => _base.subjects();

  @override
  Future<Result<List<Grade>>> grades() => _base.grades();

  @override
  Future<Result<Map<AcademicTrackId, Set<SubjectId>>?>> trackSubjects() =>
      _base.trackSubjects();

  @override
  Future<Result<ListingPage<TeacherSummary>>> searchTeachers(
    TeacherSearch search,
  ) => _base.searchTeachers(search);

  @override
  Future<Result<ListingPage<CenterSummary>>> searchCenters(
    CenterSearch search,
  ) => _base.searchCenters(search);

  @override
  Future<Result<TeacherProfile>> teacherProfile(TeacherId id) =>
      _base.teacherProfile(id);

  @override
  Future<Result<CenterProfile>> centerProfile(CenterId id) =>
      _base.centerProfile(id);
}
