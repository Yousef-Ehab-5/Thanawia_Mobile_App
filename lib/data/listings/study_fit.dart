import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';

/// What a student studies, for matching classes (Phase 7A): their education
/// system, grade and, from Secondary 2, their track.
final class StudyProfile {
  const StudyProfile({
    required this.systemId,
    required this.gradeId,
    this.trackId,
  });

  final EducationSystemId systemId;
  final GradeId gradeId;

  /// Null in grades without tracks, or while the student has not chosen one.
  final AcademicTrackId? trackId;

  @override
  bool operator ==(Object other) =>
      other is StudyProfile &&
      other.systemId == systemId &&
      other.gradeId == gradeId &&
      other.trackId == trackId;

  @override
  int get hashCode => Object.hash(systemId, gradeId, trackId);
}

/// How a class fits a student's studies. The order is the ranking order.
enum StudyFit {
  /// The class's system, grades and tracks include the student's.
  matches,

  /// The class is not classified yet (or the student's track is not known
  /// while the class lists tracks): it may fit; it is still shown.
  unknown,

  /// The class is for another system, grade or track. It is still shown in
  /// Explore (students may explore other options), after the others.
  other,
}

/// The fit of [offering] for [profile].
StudyFit studyFit(Offering offering, StudyProfile profile) {
  final c = offering.classification;
  if (c == null) return StudyFit.unknown;
  if (c.systemId != profile.systemId ||
      !offering.gradeIds.contains(profile.gradeId)) {
    return StudyFit.other;
  }
  return switch (c.trackScope) {
    TrackScope.none || TrackScope.all => StudyFit.matches,
    TrackScope.listed => switch (profile.trackId) {
      null => StudyFit.unknown,
      final track =>
        c.trackIds.contains(track) ? StudyFit.matches : StudyFit.other,
    },
  };
}

/// The best fit among several classes ([StudyFit.unknown] for none).
StudyFit bestFit(Iterable<StudyFit> fits) =>
    fits.fold(StudyFit.other, (best, f) => f.index < best.index ? f : best);
