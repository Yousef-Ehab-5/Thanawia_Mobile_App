import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia_dashboard_kit/class_catalog.dart';

// The same combinations as supabase/tests/class_classification_test.sql, so the
// forms explain a refusal exactly as the server would.
ClassCatalog _catalog() => ClassCatalog.fromJson({
  'systems': [
    {'id': 'ta', 'name': 'Thanaweya Amma'},
    {'id': 'eb', 'name': 'Egyptian Baccalaureate'},
  ],
  'grades': [
    {'id': 's1', 'name': 'Secondary 1', 'level': 1},
    {'id': 's2', 'name': 'Secondary 2', 'level': 2},
    {'id': 's3', 'name': 'Secondary 3', 'level': 3},
  ],
  'subjects': [
    {'id': 'physics', 'name': 'Physics'},
    {'id': 'biology', 'name': 'Biology'},
    {'id': 'math', 'name': 'Math'},
  ],
  'tracks': [
    {
      'id': 'science',
      'name': 'Science',
      'system_id': 'ta',
      'subjects': ['physics', 'biology'],
      'has_subject_list': true,
    },
    {
      'id': 'mathematics',
      'name': 'Mathematics',
      'system_id': 'ta',
      'subjects': ['physics', 'math'],
      'has_subject_list': true,
    },
    {
      'id': 'scientific',
      'name': 'Scientific',
      'system_id': 'ta',
      'subjects': null,
      'has_subject_list': false,
    },
    {
      'id': 'business',
      'name': 'Business',
      'system_id': 'eb',
      'subjects': ['math'],
      'has_subject_list': true,
    },
  ],
  'options': [
    {'system_id': 'ta', 'grade_id': 's3', 'track_id': 'science'},
    {'system_id': 'ta', 'grade_id': 's3', 'track_id': 'mathematics'},
    {'system_id': 'ta', 'grade_id': 's2', 'track_id': 'scientific'},
    {'system_id': 'eb', 'grade_id': 's3', 'track_id': 'business'},
  ],
  'years': [
    {'id': 'y', 'label': '2026–2027'},
  ],
});

void main() {
  final c = _catalog();
  String? p(
    String? system,
    List<String> grades,
    TrackScope? scope,
    List<String> tracks,
    String? subject,
  ) => c.problem(
    systemId: system,
    gradeIds: grades,
    scope: scope,
    trackIds: tracks,
    subjectId: subject,
    yearId: 'y',
  );

  test('refusals match the server', () {
    expect(p('x', ['s3'], TrackScope.all, [], 'physics'), 'invalid_system');
    expect(p('ta', [], TrackScope.none, [], 'physics'), 'invalid_grades');
    expect(p('ta', ['s3'], TrackScope.none, [], 'physics'), 'tracks_required');
    expect(
      p('ta', ['s1'], TrackScope.all, [], 'physics'),
      'tracks_not_applicable',
    );
    expect(
      p('ta', ['s3'], TrackScope.listed, ['business'], 'math'),
      'invalid_tracks',
    );
    expect(
      p('ta', ['s2', 's3'], TrackScope.listed, ['science'], 'physics'),
      'tracks_missing_for_grade',
    );
    expect(
      p('ta', ['s3'], TrackScope.listed, ['mathematics'], 'biology'),
      'subject_not_in_tracks',
    );
    expect(
      c.problem(
        systemId: 'ta',
        gradeIds: ['s1'],
        scope: TrackScope.none,
        trackIds: [],
        subjectId: 'physics',
        yearId: 'old',
      ),
      'invalid_year',
    );
  });

  test('valid combinations pass', () {
    expect(p('ta', ['s1'], TrackScope.none, [], 'biology'), isNull);
    expect(p('ta', ['s3'], TrackScope.all, [], 'biology'), isNull);
    expect(
      p('ta', ['s3'], TrackScope.listed, ['science', 'mathematics'], 'physics'),
      isNull,
    );
    expect(
      p('ta', ['s2'], TrackScope.listed, ['scientific'], 'biology'),
      isNull,
    );
  });

  test('dependent choices', () {
    expect(c.scopesFor('ta', ['s1']), [TrackScope.none]);
    expect(c.scopesFor('ta', ['s1', 's3']), [
      TrackScope.all,
      TrackScope.listed,
    ]);
    expect(c.tracksFor('ta', ['s3']).map((t) => t.id), [
      'science',
      'mathematics',
    ]);
    expect(
      c
          .subjectsFor('ta', ['s3'], TrackScope.listed, ['mathematics'])
          .map((s) => s.id),
      ['physics', 'math'],
    );
    expect(
      c.describe(
        const ClassClassification(
          systemId: 'ta',
          trackScope: TrackScope.listed,
          trackIds: ['science'],
          academicYearId: 'y',
        ),
      ),
      'Thanaweya Amma · Science · 2026–2027',
    );
  });
}
