import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/listings/listing_query.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/models/area.dart';
import 'package:thanawia/data/models/grade.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/subject.dart';

/// Read access to teachers, centers, branches, offerings, schedules and prices
/// (ADR-001). Used by Home, Explore, the teacher profile and the center profile,
/// so all four show the same data.
///
/// Implementations:
/// - `DemoListingsRepository` (now): fictional, in-memory, debug/profile only;
/// - `SupabaseListingsRepository` (Phase 7): the same contract on the backend.
///
/// **Contract for every implementation**
/// - Only **published** teachers, centers, branches and offerings are returned.
///   A branch counts only while its center is published too.
/// - Only schedule slots that are **current today** are returned (FR-3).
/// - Prices are returned only when verified (T-4); missing information stays
///   `null` and is never filled in.
/// - Search matching and sorting follow S05 §4.6–§4.10 (R-1 to R-4).
/// - Errors are returned as [Err] with a [Failure], never thrown.
/// A repository that keeps a copy of the catalog for a while and can be told to
/// read it again (pull to refresh, the periodic refresh, opening a picker).
abstract interface class RefreshableListings {
  void refresh();
}

/// Makes the next read of [repository] go to the source, when it keeps a copy.
void refreshListings(ListingsRepository repository) {
  if (repository case final RefreshableListings refreshable) {
    refreshable.refresh();
  }
}

abstract interface class ListingsRepository {
  /// Subjects in curriculum order.
  Future<Result<List<Subject>>> subjects();

  /// Grades, lowest level first.
  Future<Result<List<Grade>>> grades();

  /// Areas in display order.
  Future<Result<List<Area>>> areas();

  /// Each track's subject list from the catalog tables (a track missing has
  /// no list: every subject), or null when the source has none.
  Future<Result<Map<AcademicTrackId, Set<SubjectId>>?>> trackSubjects();

  /// Teachers with at least one published offering that satisfies every
  /// active filter at once (S05 §4.10). Home uses this with the student's area
  /// and grade, in-person only, sorted by [TeacherSort.recentlyVerified].
  Future<Result<ListingPage<TeacherSummary>>> searchTeachers(
    TeacherSearch search,
  );

  /// Centers with a published branch in scope (and, when subject, grade or day
  /// filters are active, a matching offering at that branch, R-2).
  Future<Result<ListingPage<CenterSummary>>> searchCenters(CenterSearch search);

  /// The teacher profile; [NotFoundFailure] when the teacher is not listed.
  Future<Result<TeacherProfile>> teacherProfile(TeacherId id);

  /// The center profile; [NotFoundFailure] when the center is not listed.
  Future<Result<CenterProfile>> centerProfile(CenterId id);
}

/// The [ListingsRepository] in use. `bootstrap.dart` overrides it with the demo
/// or (Phase 7) the Supabase implementation; screens never choose. Kept alive
/// for the whole app session.
final listingsRepositoryProvider = Provider<ListingsRepository>(
  (ref) => throw UnimplementedError(
    'listingsRepositoryProvider must be overridden in bootstrap.dart or in '
    'the test.',
  ),
);
