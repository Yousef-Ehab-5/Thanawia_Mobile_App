// The education catalog a class form chooses from (the server's class_catalog
// function, migration 21) and the same combination rules the server applies in
// class_classification_problem. The forms use them to offer only valid choices
// and to explain a refusal before sending; the server checks everything again.

typedef Json = Map<String, dynamic>;

final class CatalogItem {
  const CatalogItem(this.id, this.name);

  final String id;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is CatalogItem && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);
}

final class CatalogTrack {
  const CatalogTrack({
    required this.id,
    required this.name,
    required this.systemId,
    required this.subjectIds,
    required this.hasSubjectList,
  });

  final String id;
  final String name;
  final String systemId;

  /// The subjects on this track's list (active ones).
  final Set<String> subjectIds;

  /// False when the catalog gives the track no subject list: then any subject
  /// is allowed for it.
  final bool hasSubjectList;

  bool allows(String subjectId) =>
      !hasSubjectList || subjectIds.contains(subjectId);
}

final class CatalogYear {
  const CatalogYear(this.id, this.label);

  final String id;
  final String label;
}

/// How a class covers the tracks of its grades.
enum TrackScope {
  /// The chosen grades have no track in the system.
  none('none'),

  /// Every track of the chosen grades.
  all('all'),

  /// Only the listed tracks.
  listed('listed');

  const TrackScope(this.key);

  final String key;

  static TrackScope? fromKey(String? key) =>
      values.where((s) => s.key == key).firstOrNull;
}

/// A class's education classification (null fields: not classified yet).
final class ClassClassification {
  const ClassClassification({
    required this.systemId,
    required this.trackScope,
    required this.trackIds,
    required this.academicYearId,
  });

  final String systemId;
  final TrackScope trackScope;
  final List<String> trackIds;
  final String academicYearId;
}

final class ClassCatalog {
  ClassCatalog({
    required this.systems,
    required this.grades,
    required this.subjects,
    required this.tracks,
    required Iterable<(String, String, String)> options,
    required this.years,
  }) : _options = Set.unmodifiable(options);

  factory ClassCatalog.fromJson(Json j) {
    List<Json> list(String k) => [
      for (final x in j[k] as List<dynamic>? ?? const []) x as Json,
    ];
    return ClassCatalog(
      systems: [
        for (final s in list('systems'))
          CatalogItem(s['id'] as String, s['name'] as String),
      ],
      grades: [
        for (final g in list('grades'))
          CatalogItem(g['id'] as String, g['name'] as String),
      ],
      subjects: [
        for (final s in list('subjects'))
          CatalogItem(s['id'] as String, s['name'] as String),
      ],
      tracks: [
        for (final t in list('tracks'))
          CatalogTrack(
            id: t['id'] as String,
            name: t['name'] as String,
            systemId: t['system_id'] as String,
            subjectIds: {
              for (final s in t['subjects'] as List<dynamic>? ?? const []) '$s',
            },
            hasSubjectList: t['has_subject_list'] as bool? ?? false,
          ),
      ],
      options: [
        for (final o in list('options'))
          (
            o['system_id'] as String,
            o['grade_id'] as String,
            o['track_id'] as String,
          ),
      ],
      years: [
        for (final y in list('years'))
          CatalogYear(y['id'] as String, y['label'] as String),
      ],
    );
  }

  final List<CatalogItem> systems;
  final List<CatalogItem> grades;
  final List<CatalogItem> subjects;
  final List<CatalogTrack> tracks;
  final List<CatalogYear> years;

  /// (system, grade, track) options.
  final Set<(String, String, String)> _options;

  CatalogTrack? track(String id) => tracks.where((t) => t.id == id).firstOrNull;

  String? nameOf(String id) =>
      [
        ...systems,
        ...grades,
        ...subjects,
      ].where((x) => x.id == id).firstOrNull?.name ??
      track(id)?.name ??
      years.where((y) => y.id == id).firstOrNull?.label;

  /// The tracks offered for any of [gradeIds] in [systemId].
  List<CatalogTrack> tracksFor(String systemId, Iterable<String> gradeIds) {
    final grades = gradeIds.toSet();
    final ids = {
      for (final (s, g, t) in _options)
        if (s == systemId && grades.contains(g)) t,
    };
    return [
      for (final t in tracks)
        if (ids.contains(t.id)) t,
    ];
  }

  /// Whether [gradeId] has tracks in [systemId].
  bool gradeHasTracks(String systemId, String gradeId) =>
      _options.any((o) => o.$1 == systemId && o.$2 == gradeId);

  /// The scopes that can apply to these grades.
  List<TrackScope> scopesFor(String systemId, Iterable<String> gradeIds) =>
      gradeIds.any((g) => gradeHasTracks(systemId, g))
      ? const [TrackScope.all, TrackScope.listed]
      : const [TrackScope.none];

  /// The subjects allowed with this choice of tracks.
  List<CatalogItem> subjectsFor(
    String systemId,
    Iterable<String> gradeIds,
    TrackScope scope,
    Iterable<String> trackIds,
  ) => [
    for (final s in subjects)
      if (_subjectAllowed(systemId, gradeIds, scope, trackIds, s.id)) s,
  ];

  bool _subjectAllowed(
    String systemId,
    Iterable<String> gradeIds,
    TrackScope scope,
    Iterable<String> trackIds,
    String subjectId,
  ) => switch (scope) {
    TrackScope.none => true,
    TrackScope.all => tracksFor(
      systemId,
      gradeIds,
    ).any((t) => t.allows(subjectId)),
    TrackScope.listed =>
      trackIds.isEmpty ||
          trackIds.every((id) => track(id)?.allows(subjectId) ?? false),
  };

  /// The reason the server would give for this classification, or null when
  /// it is valid (the same rules as class_classification_problem).
  String? problem({
    required String? systemId,
    required List<String> gradeIds,
    required TrackScope? scope,
    required List<String> trackIds,
    required String? subjectId,
    required String? yearId,
  }) {
    if (systemId == null || !systems.any((s) => s.id == systemId)) {
      return 'invalid_system';
    }
    if (gradeIds.isEmpty ||
        !gradeIds.every((g) => grades.any((x) => x.id == g))) {
      return 'invalid_grades';
    }
    if (subjectId == null || !subjects.any((s) => s.id == subjectId)) {
      return 'invalid_subject';
    }
    if (yearId == null || !years.any((y) => y.id == yearId)) {
      return 'invalid_year';
    }
    final needsTracks = gradeIds.any((g) => gradeHasTracks(systemId, g));
    switch (scope) {
      case null:
        return 'invalid_track_scope';
      case TrackScope.none:
        if (trackIds.isNotEmpty) return 'invalid_tracks';
        if (needsTracks) return 'tracks_required';
      case TrackScope.all:
        if (trackIds.isNotEmpty) return 'invalid_tracks';
        if (!needsTracks) return 'tracks_not_applicable';
        if (!tracksFor(systemId, gradeIds).any((t) => t.allows(subjectId))) {
          return 'subject_not_in_tracks';
        }
      case TrackScope.listed:
        final offered = {for (final t in tracksFor(systemId, gradeIds)) t.id};
        if (trackIds.isEmpty ||
            trackIds.toSet().length != trackIds.length ||
            !trackIds.every(offered.contains)) {
          return 'invalid_tracks';
        }
        for (final g in gradeIds) {
          if (gradeHasTracks(systemId, g) &&
              !trackIds.any((t) => _options.contains((systemId, g, t)))) {
            return 'tracks_missing_for_grade';
          }
        }
        if (!trackIds.every((t) => track(t)!.allows(subjectId))) {
          return 'subject_not_in_tracks';
        }
    }
    return null;
  }

  /// "Thanaweya Amma · Science, Mathematics · 2026–2027".
  String describe(ClassClassification c) {
    final tracks = switch (c.trackScope) {
      TrackScope.none => null,
      TrackScope.all => 'All tracks',
      TrackScope.listed => [
        for (final id in c.trackIds) track(id)?.name ?? id,
      ].join(', '),
    };
    return [
      nameOf(c.systemId) ?? c.systemId,
      ?tracks,
      nameOf(c.academicYearId) ?? c.academicYearId,
    ].join(' · ');
  }
}

/// The English sentence for each classification refusal.
String classificationMessage(String reason) => switch (reason) {
  'invalid_system' => 'Choose the education system.',
  'invalid_grades' => 'Choose at least one grade.',
  'invalid_subject' => 'Choose a subject.',
  'invalid_year' => 'Choose an academic year that has not ended.',
  'invalid_track_scope' => 'Choose which tracks the class is for.',
  'tracks_required' =>
    'These grades have tracks in this system: choose the tracks, or all '
        'tracks.',
  'tracks_not_applicable' => 'These grades have no tracks in this system.',
  'invalid_tracks' => 'Choose tracks offered for these grades in this system.',
  'tracks_missing_for_grade' =>
    'Choose at least one track for each grade that has tracks.',
  'subject_not_in_tracks' => 'This subject is not taught in the chosen tracks.',
  'not_classified' =>
    'Classify the class (system, tracks and academic year) before listing '
        'it: use Edit.',
  final other => 'The classification was refused ($other).',
};
