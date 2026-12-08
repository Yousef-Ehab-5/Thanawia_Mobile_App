import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/catalog/catalog_snapshot.dart';
import 'package:thanawia/data/listings/listing_matching.dart';
import 'package:thanawia/data/listings/listing_query.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/listings/listings_repository.dart';
import 'package:thanawia/data/models/area.dart';
import 'package:thanawia/data/models/branch.dart';
import 'package:thanawia/data/models/education_center.dart';
import 'package:thanawia/data/models/grade.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/data/models/subject.dart';
import 'package:thanawia/data/models/teacher.dart';
import 'package:thanawia/data/models/verification.dart';

/// [ListingsRepository] over a [CatalogSnapshot]: the one implementation of
/// "which published teachers, centers and offerings match this search, in which
/// order". Both the demo repository (fictional in-memory data) and the Supabase
/// repository (rows read from the database) use it, so Home, Explore and both
/// profiles behave identically whatever the data source is.
///
/// The snapshot may contain unpublished records; they are never returned.
final class SnapshotListingsRepository implements ListingsRepository {
  SnapshotListingsRepository({
    required this._clock,
    required CatalogSnapshot snapshot,
  }) : _data = snapshot;

  final Clock _clock;
  final CatalogSnapshot _data;

  late final Map<SubjectId, Subject> _subjects = {
    for (final s in _data.subjects) s.id: s,
  };
  late final Map<GradeId, Grade> _grades = {
    for (final g in _data.grades) g.id: g,
  };
  late final Map<AreaId, Area> _areas = {for (final a in _data.areas) a.id: a};
  late final Map<CenterId, EducationCenter> _centers = {
    for (final c in _data.centers) c.id: c,
  };
  late final Map<BranchId, Branch> _branches = {
    for (final b in _data.branches) b.id: b,
  };
  late final Map<TeacherId, Teacher> _teachers = {
    for (final t in _data.teachers) t.id: t,
  };

  @override
  Future<Result<List<Subject>>> subjects() async => Ok(
    List.unmodifiable(
      _data.subjects.toList()
        ..sort((a, b) => a.curriculumOrder.compareTo(b.curriculumOrder)),
    ),
  );

  @override
  Future<Result<List<Grade>>> grades() async => Ok(
    List.unmodifiable(
      _data.grades.toList()..sort((a, b) => a.level.compareTo(b.level)),
    ),
  );

  @override
  Future<Result<List<Area>>> areas() async => Ok(
    List.unmodifiable(
      _data.areas.toList()..sort((a, b) => a.sortOrder.compareTo(b.sortOrder)),
    ),
  );

  @override
  Future<Result<Map<AcademicTrackId, Set<SubjectId>>?>> trackSubjects() async =>
      Ok(_data.trackSubjects);

  @override
  Future<Result<ListingPage<TeacherSummary>>> searchTeachers(
    TeacherSearch search,
  ) async {
    final today = _clock.today();
    final matches = [
      for (final teacher in _data.teachers)
        if (teacher.isPublished)
          ?matchTeacher(
            teacher: teacher,
            mainSubject: _subjects[teacher.mainSubjectId]!,
            offerings: _teacherOfferings(teacher, today),
            search: search,
          ),
    ];
    final sorted = sortTeachers(
      matches,
      search.sort,
      query: search.filters.query,
      study: search.filters.study,
    );
    return Ok(_page(sorted, search.page));
  }

  @override
  Future<Result<ListingPage<CenterSummary>>> searchCenters(
    CenterSearch search,
  ) async {
    final today = _clock.today();
    final matches = [
      for (final center in _data.centers)
        if (center.isPublished)
          ?matchCenter(
            center: center,
            branches: _publishedBranchesOf(center),
            offeringsAt: (branchId) => _offeringsAtBranch(branchId, today),
            filters: search.filters,
          ),
    ];
    final sorted = sortCenters(
      matches,
      search.sort,
      query: search.filters.query,
      study: search.filters.study,
    );
    return Ok(_page(sorted, search.page));
  }

  @override
  Future<Result<TeacherProfile>> teacherProfile(TeacherId id) async {
    final teacher = _teachers[id];
    if (teacher == null || !teacher.isPublished) {
      return const Err(NotFoundFailure());
    }
    final byLocation = <TeachingLocation, List<OfferingInfo>>{};
    for (final offering in _teacherOfferings(teacher, _clock.today())) {
      byLocation
          .putIfAbsent(offering.offering.location, () => [])
          .add(offering);
    }
    final locations = [
      for (final MapEntry(key: location, value: offerings)
          in byLocation.entries)
        TeachingLocationDetails(
          location: location,
          branch: offerings.first.branch,
          offerings: offerings..sort(_byFirstSlot),
        ),
    ]..sort(_byLocationOrder);
    return Ok(
      TeacherProfile(
        teacher: teacher,
        mainSubject: _subjects[teacher.mainSubjectId]!,
        locations: locations,
        subjects: [for (final id in teacher.subjectIds) ?_subjects[id]]
          ..sort((a, b) => a.curriculumOrder.compareTo(b.curriculumOrder)),
      ),
    );
  }

  @override
  Future<Result<CenterProfile>> centerProfile(CenterId id) async {
    final center = _centers[id];
    if (center == null || !center.isPublished) {
      return const Err(NotFoundFailure());
    }
    final today = _clock.today();
    return Ok(
      CenterProfile(
        center: center,
        branches: [
          for (final branch in _publishedBranchesOf(center))
            _branchProfile(branch, today),
        ],
      ),
    );
  }

  BranchProfile _branchProfile(BranchInfo info, CalendarDate today) {
    final byTeacher = <TeacherId, List<OfferingInfo>>{};
    for (final offering in _offeringsAtBranch(info.branch.id, today)) {
      byTeacher
          .putIfAbsent(offering.offering.teacherId, () => [])
          .add(offering);
    }
    final teachers = [
      for (final MapEntry(key: teacherId, value: offerings)
          in byTeacher.entries)
        BranchTeacher(
          teacher: _teachers[teacherId]!,
          mainSubject: _subjects[_teachers[teacherId]!.mainSubjectId]!,
          offerings: offerings..sort(_byFirstSlot),
          lastVerifiedOn: latestDate(
            _teacherOfferings(
              _teachers[teacherId]!,
              today,
            ).map((o) => o.verifiedOn),
          ),
        ),
    ];
    teachers.sort((a, b) {
      final byDate = compareMostRecentFirst(a.lastVerifiedOn, b.lastVerifiedOn);
      if (byDate != 0) return byDate;
      final byName = compareNames(a.teacher.name, b.teacher.name);
      if (byName != 0) return byName;
      return a.teacher.id.value.compareTo(b.teacher.id.value);
    });
    return BranchProfile(info: info, teachers: teachers);
  }

  // ---------------------------------------------------------------------------
  // Joins. Only published records pass; only current slots are kept.

  /// All of the center's branches (any status), in the center's order.
  List<Branch> _branchesOf(EducationCenter center) =>
      _data.branches.where((b) => b.centerId == center.id).toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

  List<BranchInfo> _publishedBranchesOf(EducationCenter center) => [
    for (final branch in _branchesOf(center))
      if (branch.isPublished) _branchInfo(branch, center),
  ];

  BranchInfo _branchInfo(Branch branch, EducationCenter center) =>
      BranchInfo(branch: branch, area: _areas[branch.areaId]!, center: center);

  /// The branch with its center, or `null` unless both are published.
  BranchInfo? _publishedBranch(BranchId id) {
    final branch = _branches[id]!;
    final center = _centers[branch.centerId]!;
    if (!branch.isPublished || !center.isPublished) return null;
    return _branchInfo(branch, center);
  }

  /// The published teacher's published offerings at listed locations.
  List<OfferingInfo> _teacherOfferings(Teacher teacher, CalendarDate today) => [
    for (final offering in _data.offerings)
      if (offering.teacherId == teacher.id) ?_offeringInfo(offering, today),
  ];

  /// Published offerings of published teachers at a branch.
  List<OfferingInfo> _offeringsAtBranch(BranchId id, CalendarDate today) => [
    for (final offering in _data.offerings)
      if (offering.location == BranchLocation(id) &&
          _teachers[offering.teacherId]!.isPublished)
        ?_offeringInfo(offering, today),
  ];

  OfferingInfo? _offeringInfo(Offering offering, CalendarDate today) {
    if (!offering.isPublished) return null;
    BranchInfo? branch;
    Area? groupArea;
    switch (offering.location) {
      case BranchLocation(:final branchId):
        branch = _publishedBranch(branchId);
        if (branch == null) return null;
      case PrivateGroupLocation(:final areaId):
        groupArea = areaId == null ? null : _areas[areaId];
      case OnlineLocation():
        break;
    }
    return OfferingInfo(
      offering: offering,
      subject: _subjects[offering.subjectId]!,
      grades: [for (final id in offering.gradeIds) _grades[id]!]
        ..sort((a, b) => a.level.compareTo(b.level)),
      currentSlots: offering.slots.where((slot) => slot.isCurrentOn(today)),
      branch: branch,
      groupArea: groupArea,
    );
  }

  // ---------------------------------------------------------------------------
  // Ordering.

  /// Offerings with a current slot first, by their first slot; then by group.
  static int _byFirstSlot(OfferingInfo a, OfferingInfo b) {
    final aSlot = a.currentSlots.firstOrNull;
    final bSlot = b.currentSlots.firstOrNull;
    if (aSlot != null && bSlot != null) {
      final bySlot = aSlot.compareTo(bSlot);
      if (bySlot != 0) return bySlot;
    } else if (aSlot != null || bSlot != null) {
      return aSlot != null ? -1 : 1;
    }
    final byGroup = (a.offering.groupLabel ?? '').compareTo(
      b.offering.groupLabel ?? '',
    );
    return byGroup != 0 ? byGroup : a.id.value.compareTo(b.id.value);
  }

  /// Branches by center name, then the center's branch order; then private
  /// groups by name; Online last.
  static int _byLocationOrder(
    TeachingLocationDetails a,
    TeachingLocationDetails b,
  ) {
    final aBranch = a.branch;
    final bBranch = b.branch;
    if (aBranch == null || bBranch == null) {
      int rank(TeachingLocationDetails d) => switch (d.location) {
        BranchLocation() => 0,
        PrivateGroupLocation() => 1,
        OnlineLocation() => 2,
      };
      final byKind = rank(a) - rank(b);
      if (byKind != 0) return byKind;
      return switch ((a.location, b.location)) {
        (
          PrivateGroupLocation(name: final x),
          PrivateGroupLocation(name: final y),
        ) =>
          compareNames(x, y),
        _ => 0,
      };
    }
    final byCenter = compareNames(aBranch.center.name, bBranch.center.name);
    if (byCenter != 0) return byCenter;
    return aBranch.branch.sortOrder.compareTo(bBranch.branch.sortOrder);
  }

  static ListingPage<T> _page<T>(List<T> sorted, PageRequest page) =>
      ListingPage(
        items: sorted.skip(page.offset).take(page.limit),
        totalCount: sorted.length,
        offset: page.offset,
      );
}
