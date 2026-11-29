import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/catalog/catalog_rows.dart';
import 'package:thanawia/data/listings/listing_query.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/listings/snapshot_listings_repository.dart';
import 'package:thanawia/data/listings/study_fit.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';

// Phase 7A: how a class's education classification fits a student, and how
// the database rows carry it. Pure functions; the server rules for valid
// classifications are tested in supabase/tests/class_classification_test.sql.

const _ta = EducationSystemId('thanaweya-amma');
const _eb = EducationSystemId('egyptian-baccalaureate');
const _s3 = GradeId('secondary-3');
const _s1 = GradeId('secondary-1');
const _science = AcademicTrackId('ta-science');
const _maths = AcademicTrackId('ta-mathematics');

Offering _class({
  OfferingClassification? classification,
  List<GradeId> grades = const [_s3],
}) => Offering(
  id: const OfferingId('o'),
  teacherId: const TeacherId('t'),
  location: const OnlineLocation(),
  subjectId: const SubjectId('physics'),
  gradeIds: grades,
  classification: classification,
);

OfferingClassification _c(
  TrackScope scope, {
  EducationSystemId system = _ta,
  List<AcademicTrackId> tracks = const [],
}) => OfferingClassification(
  systemId: system,
  trackScope: scope,
  trackIds: tracks,
  academicYearId: '2026-2027',
);

void main() {
  const scienceStudent = StudyProfile(
    systemId: _ta,
    gradeId: _s3,
    trackId: _science,
  );

  test('an unclassified class may fit anyone', () {
    expect(studyFit(_class(), scienceStudent), StudyFit.unknown);
  });

  test('system, grade and track decide the fit', () {
    expect(
      studyFit(
        _class(classification: _c(TrackScope.listed, tracks: [_science])),
        scienceStudent,
      ),
      StudyFit.matches,
    );
    expect(
      studyFit(
        _class(classification: _c(TrackScope.listed, tracks: [_maths])),
        scienceStudent,
      ),
      StudyFit.other,
    );
    expect(
      studyFit(_class(classification: _c(TrackScope.all)), scienceStudent),
      StudyFit.matches,
    );
    expect(
      studyFit(
        _class(classification: _c(TrackScope.all, system: _eb)),
        scienceStudent,
      ),
      StudyFit.other,
    );
    expect(
      studyFit(
        _class(classification: _c(TrackScope.none), grades: [_s1]),
        scienceStudent,
      ),
      StudyFit.other,
    );
    // A student without a track yet: a class for some tracks may fit.
    expect(
      studyFit(
        _class(classification: _c(TrackScope.listed, tracks: [_science])),
        const StudyProfile(systemId: _ta, gradeId: _s3),
      ),
      StudyFit.unknown,
    );
  });

  test('the best fit of several classes', () {
    expect(bestFit([StudyFit.other, StudyFit.matches]), StudyFit.matches);
    expect(bestFit([StudyFit.other, StudyFit.unknown]), StudyFit.unknown);
    expect(bestFit(const []), StudyFit.other);
  });

  test('a classification lists tracks exactly when its scope says so', () {
    expect(() => _c(TrackScope.listed), throwsArgumentError);
    expect(() => _c(TrackScope.all, tracks: [_science]), throwsArgumentError);
  });

  test('database rows carry the classification and track subjects', () {
    const rows = CatalogRows(
      subjects: [
        {'id': 'physics', 'name': 'Physics', 'curriculum_order': 1},
      ],
      areas: [],
      grades: [
        {'id': 'secondary-3', 'name': 'Secondary 3', 'level': 3},
      ],
      centers: [],
      branches: [],
      teachers: [
        {
          'id': 't',
          'name': 'T',
          'main_subject_id': 'physics',
          'status': 'published',
          'is_demo': true,
        },
      ],
      offerings: [
        {
          'id': 'classified',
          'teacher_id': 't',
          'branch_id': null,
          'subject_id': 'physics',
          'center_handles_inquiries': false,
          'status': 'published',
          'is_demo': true,
          'system_id': 'thanaweya-amma',
          'track_scope': 'listed',
          'track_ids': ['ta-science', 'ta-mathematics'],
          'academic_year_id': '2026-2027',
          'offering_grades': [
            {'grade_id': 'secondary-3'},
          ],
          'schedule_slots': [],
        },
        {
          'id': 'legacy',
          'teacher_id': 't',
          'branch_id': null,
          'subject_id': 'physics',
          'center_handles_inquiries': false,
          'status': 'published',
          'is_demo': true,
          'system_id': null,
          'track_scope': null,
          'track_ids': [],
          'academic_year_id': null,
          'offering_grades': [
            {'grade_id': 'secondary-3'},
          ],
          'schedule_slots': [],
        },
      ],
      trackSubjects: [
        {'track_id': 'ta-science', 'subject_id': 'physics', 'active': true},
        {'track_id': 'ta-science', 'subject_id': 'biology', 'active': false},
        {'track_id': 'ta-literary', 'subject_id': 'arabic', 'active': true},
      ],
    );
    final snapshot = snapshotFromRows(rows);
    final classified = snapshot.offerings.firstWhere(
      (o) => o.id.value == 'classified',
    );
    expect(classified.classification!.trackIds, {_science, _maths});
    expect(classified.classification!.academicYearId, '2026-2027');
    expect(
      snapshot.offerings
          .firstWhere((o) => o.id.value == 'legacy')
          .classification,
      isNull,
    );
    // Turned-off rows leave a track's list but not the subject.
    expect(snapshot.trackSubjects![_science], {const SubjectId('physics')});
    expect(snapshot.trackSubjects![const AcademicTrackId('ta-literary')], {
      const SubjectId('arabic'),
    });
  });

  test(
    'the engine ranks fitting classes first and can hide other ones',
    () async {
      Map<String, Object?> teacher(String id, String name) => {
        'id': id,
        'name': name,
        'main_subject_id': 'physics',
        'status': 'published',
        'is_demo': true,
      };
      Map<String, Object?> offering(String id, String teacher, String track) =>
          {
            'id': id,
            'teacher_id': teacher,
            'branch_id': null,
            'subject_id': 'physics',
            'center_handles_inquiries': false,
            'status': 'published',
            'is_demo': true,
            'system_id': 'thanaweya-amma',
            'track_scope': 'listed',
            'track_ids': [track],
            'academic_year_id': '2026-2027',
            'offering_grades': [
              {'grade_id': 'secondary-3'},
            ],
            'schedule_slots': const [],
          };
      final engine = SnapshotListingsRepository(
        clock: FixedClock(DateTime.utc(2026, 11, 29, 10)),
        snapshot: snapshotFromRows(
          CatalogRows(
            subjects: [
              {'id': 'physics', 'name': 'Physics', 'curriculum_order': 1},
            ],
            areas: const [],
            grades: [
              {'id': 'secondary-3', 'name': 'Secondary 3', 'level': 3},
            ],
            centers: const [],
            branches: const [],
            teachers: [teacher('a', 'Ahmed'), teacher('z', 'Zeina')],
            offerings: [
              offering('oa', 'a', 'ta-mathematics'),
              offering('oz', 'z', 'ta-science'),
            ],
          ),
        ),
      );
      Future<List<String>> names(
        ListingFilters filters,
        TeacherSort sort,
      ) async {
        final page = await engine.searchTeachers(
          TeacherSearch(filters: filters, sort: sort),
        );
        return [
          for (final t in (page as Ok<ListingPage<TeacherSummary>>).value.items)
            t.teacher.name,
        ];
      }

      // Recommendations: the class for the student's track first.
      expect(
        await names(
          ListingFilters(study: scienceStudent),
          TeacherSort.mostRelevant,
        ),
        ['Zeina', 'Ahmed'],
      );
      // An explicit order stays the student's choice.
      expect(
        await names(
          ListingFilters(study: scienceStudent),
          TeacherSort.nameAToZ,
        ),
        ['Ahmed', 'Zeina'],
      );
      // "Classes for my studies" hides the other track; exploring stays possible.
      expect(
        await names(
          ListingFilters(study: scienceStudent, studiesOnly: true),
          TeacherSort.nameAToZ,
        ),
        ['Zeina'],
      );
      expect(await names(ListingFilters(), TeacherSort.nameAToZ), [
        'Ahmed',
        'Zeina',
      ]);
    },
  );
}
