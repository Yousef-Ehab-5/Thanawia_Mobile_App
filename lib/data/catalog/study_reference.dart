import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/grade.dart';
import 'package:thanawia/data/models/ids.dart';

/// The education systems, grades, academic tracks and the grade-to-track table
/// as an administrator manages them (Admin Dashboard, Catalog).
final class StudyReference {
  StudyReference({
    required Iterable<EducationSystem> systems,
    required Iterable<Grade> grades,
    required Iterable<AcademicTrack> tracks,
    required Map<(EducationSystemId, GradeId), List<AcademicTrackId>>
    tracksByPair,
    Set<(EducationSystemId, GradeId, AcademicTrackId)> inactiveOptions =
        const {},
  }) : systems = List.unmodifiable(systems),
       grades = List.unmodifiable(grades),
       tracks = List.unmodifiable(tracks),
       tracksByPair = Map.unmodifiable(tracksByPair),
       inactiveOptions = Set.unmodifiable(inactiveOptions);

  /// The lists [catalog] holds.
  StudyReference.of(StudyCatalog catalog)
    : this(
        systems: catalog.systems,
        grades: catalog.grades,
        tracks: catalog.tracks,
        tracksByPair: catalog.tracksByPair,
        inactiveOptions: catalog.inactiveOptions,
      );

  final List<EducationSystem> systems;
  final List<Grade> grades;
  final List<AcademicTrack> tracks;
  final Map<(EducationSystemId, GradeId), List<AcademicTrackId>> tracksByPair;
  final Set<(EducationSystemId, GradeId, AcademicTrackId)> inactiveOptions;
}

typedef _Row = Map<String, dynamic>;

String? _optionalText(Object? value) =>
    value is String && value.trim().isNotEmpty ? value : null;

/// Builds the reference from database rows. A row that cannot be used (a track
/// of an unknown system, a grade-to-track row that does not fit together) is
/// left out rather than breaking the app. Returns `null` when there is no
/// system or no grade: that is not a usable list.
StudyReference? studyReferenceFromRows({
  required List<Map<String, dynamic>> systems,
  required List<Map<String, dynamic>> grades,
  required List<Map<String, dynamic>> tracks,
  required List<Map<String, dynamic>> options,
}) {
  try {
    final systemModels = <EducationSystemId, EducationSystem>{
      for (final _Row r in systems)
        EducationSystemId(r['id'] as String): EducationSystem(
          id: EducationSystemId(r['id'] as String),
          name: r['name'] as String,
          nameAr: _optionalText(r['name_ar']),
          active: r['active'] != false,
        ),
    };
    final gradeModels = <GradeId, Grade>{
      for (final _Row r in grades)
        GradeId(r['id'] as String): Grade(
          id: GradeId(r['id'] as String),
          name: r['name'] as String,
          level: r['level'] as int,
          nameAr: _optionalText(r['name_ar']),
          active: r['active'] != false,
        ),
    };
    if (systemModels.isEmpty || gradeModels.isEmpty) return null;

    final trackModels = <AcademicTrackId, AcademicTrack>{};
    for (final _Row r in tracks) {
      final system = EducationSystemId(r['system_id'] as String);
      if (!systemModels.containsKey(system)) continue;
      final id = AcademicTrackId(r['id'] as String);
      trackModels[id] = AcademicTrack(
        id: id,
        systemId: system,
        name: r['name'] as String,
        nameAr: _optionalText(r['name_ar']),
        active: r['active'] != false,
      );
    }

    // Tracks in a stable order inside each choice list: the order the tracks
    // were read in.
    final order = [...trackModels.keys];
    final byPair = <(EducationSystemId, GradeId), List<AcademicTrackId>>{};
    final inactive = <(EducationSystemId, GradeId, AcademicTrackId)>{};
    for (final _Row r in options) {
      final system = EducationSystemId(r['system_id'] as String);
      final grade = GradeId(r['grade_id'] as String);
      final track = AcademicTrackId(r['track_id'] as String);
      if (!gradeModels.containsKey(grade)) continue;
      if (trackModels[track]?.systemId != system) continue;
      (byPair[(system, grade)] ??= []).add(track);
      if (r['active'] == false) inactive.add((system, grade, track));
    }
    for (final list in byPair.values) {
      list.sort((a, b) => order.indexOf(a).compareTo(order.indexOf(b)));
    }

    return StudyReference(
      systems: systemModels.values,
      grades: gradeModels.values,
      tracks: trackModels.values,
      tracksByPair: byPair,
      inactiveOptions: inactive,
    );
  } on Object {
    return null;
  }
}

/// Where the lists come from.
abstract interface class StudyReferenceRepository {
  Future<Result<StudyReference>> load();
}

/// Reads the lists from the database (public reference data).
final class SupabaseStudyReferenceRepository
    implements StudyReferenceRepository {
  SupabaseStudyReferenceRepository(
    this._rest, {
    this.timeout = const Duration(seconds: 20),
  });

  final PostgrestClient _rest;
  final Duration timeout;

  @override
  Future<Result<StudyReference>> load() async {
    try {
      // Every readable column: the Arabic names exist from migration 40 on.
      final results = await Future.wait([
        _rest.from('education_systems').select().order('name', ascending: true),
        _rest.from('grades').select().order('level', ascending: true),
        _rest.from('academic_tracks').select().order('id', ascending: true),
        _rest.from('track_options').select().order('track_id', ascending: true),
      ]).timeout(timeout);
      final reference = studyReferenceFromRows(
        systems: results[0],
        grades: results[1],
        tracks: results[2],
        options: results[3],
      );
      return reference == null
          ? const Err(UnexpectedFailure('the study lists are incomplete'))
          : Ok(reference);
    } on Object catch (error) {
      return Err(UnexpectedFailure('study lists: ${error.runtimeType}'));
    }
  }
}

/// Keeps the last lists on the device, for starting offline.
abstract interface class StudyReferenceCache {
  /// The saved lists, or `null` when there are none (or they cannot be read).
  Future<StudyReference?> load();

  Future<void> save(StudyReference reference);
}

final class NoStudyReferenceCache implements StudyReferenceCache {
  const NoStudyReferenceCache();

  @override
  Future<StudyReference?> load() async => null;

  @override
  Future<void> save(StudyReference reference) async {}
}

final class PreferencesStudyReferenceCache implements StudyReferenceCache {
  const PreferencesStudyReferenceCache(this._preferences);

  final SharedPreferencesAsync _preferences;

  static const String key = 'thanawia.study_reference.v1';

  @override
  Future<StudyReference?> load() async {
    try {
      final text = await _preferences.getString(key);
      return text == null ? null : decodeStudyReference(text);
    } on Object {
      return null;
    }
  }

  @override
  Future<void> save(StudyReference reference) async {
    try {
      await _preferences.setString(key, encodeStudyReference(reference));
    } on Object {
      // A cache that cannot be written is only a missing convenience.
    }
  }
}

String encodeStudyReference(StudyReference reference) => jsonEncode({
  'systems': [
    for (final s in reference.systems)
      {
        'id': s.id.value,
        'name': s.name,
        'name_ar': s.nameAr,
        'active': s.active,
      },
  ],
  'grades': [
    for (final g in reference.grades)
      {
        'id': g.id.value,
        'name': g.name,
        'level': g.level,
        'name_ar': g.nameAr,
        'active': g.active,
      },
  ],
  'tracks': [
    for (final t in reference.tracks)
      {
        'id': t.id.value,
        'system_id': t.systemId.value,
        'name': t.name,
        'name_ar': t.nameAr,
        'active': t.active,
      },
  ],
  'options': [
    for (final entry in reference.tracksByPair.entries)
      for (final track in entry.value)
        {
          'system_id': entry.key.$1.value,
          'grade_id': entry.key.$2.value,
          'track_id': track.value,
          'active': !reference.inactiveOptions.contains((
            entry.key.$1,
            entry.key.$2,
            track,
          )),
        },
  ],
});

/// Reads what [encodeStudyReference] wrote; `null` for anything unreadable.
StudyReference? decodeStudyReference(String text) {
  try {
    final decoded = jsonDecode(text) as Map<String, dynamic>;
    List<Map<String, dynamic>> list(String key) => [
      for (final item in decoded[key] as List) item as Map<String, dynamic>,
    ];
    return studyReferenceFromRows(
      systems: list('systems'),
      grades: list('grades'),
      tracks: list('tracks'),
      options: list('options'),
    );
  } on Object {
    return null;
  }
}

/// The source of the lists, or `null` when the build uses the bundled ones
/// (tests and the fictional fixtures). `bootstrap.dart` overrides it.
final studyReferenceRepositoryProvider = Provider<StudyReferenceRepository?>(
  (ref) => null,
);

final studyReferenceCacheProvider = Provider<StudyReferenceCache>(
  (ref) => const NoStudyReferenceCache(),
);

/// The copy read from the device at start-up.
final cachedStudyReferenceProvider = Provider<StudyReference?>((ref) => null);

/// The lists as the database has them now, read again like the areas.
final liveStudyReferenceProvider = FutureProvider<StudyReference>((ref) async {
  final every = ref.watch(areasRefreshProvider);
  if (every != null) {
    final timer = Timer(every, ref.invalidateSelf);
    ref.onDispose(timer.cancel);
  }
  final repository = ref.watch(studyReferenceRepositoryProvider)!;
  switch (await repository.load()) {
    case Ok(:final value):
      await ref.read(studyReferenceCacheProvider).save(value);
      return value;
    case Err(:final failure):
      throw Exception('The study lists could not be read: $failure');
  }
});
