import 'grade.dart';
import 'teaching_mode.dart';
import 'verification_status.dart';

/// A teacher listing. Contains only factual, admin-managed information.
///
/// There are deliberately no ratings, student counts or availability fields:
/// those belong to later versions and must not be faked.
class Teacher {
  const Teacher({
    required this.id,
    required this.fullName,
    required this.subjectIds,
    required this.grades,
    required this.teachingModes,
    required this.yearsOfExperience,
    required this.languages,
    required this.bio,
    required this.contactPhone,
    required this.whatsappNumber,
    required this.lastUpdated,
    this.tracks = const {},
    this.verificationStatus = VerificationStatus.unverified,
  });

  final String id;
  final String fullName;
  final List<String> subjectIds;
  final Set<Grade> grades;
  final Set<Track> tracks;
  final Set<TeachingMode> teachingModes;
  final int yearsOfExperience;
  final List<String> languages;
  final String bio;
  final String contactPhone;
  final String whatsappNumber;
  final DateTime lastUpdated;
  final VerificationStatus verificationStatus;

  bool get isHybrid => teachingModes.length == TeachingMode.values.length;

  bool teaches(String subjectId) => subjectIds.contains(subjectId);

  Teacher copyWith({
    String? fullName,
    List<String>? subjectIds,
    Set<Grade>? grades,
    Set<Track>? tracks,
    Set<TeachingMode>? teachingModes,
    int? yearsOfExperience,
    List<String>? languages,
    String? bio,
    String? contactPhone,
    String? whatsappNumber,
    DateTime? lastUpdated,
    VerificationStatus? verificationStatus,
  }) {
    return Teacher(
      id: id,
      fullName: fullName ?? this.fullName,
      subjectIds: subjectIds ?? this.subjectIds,
      grades: grades ?? this.grades,
      tracks: tracks ?? this.tracks,
      teachingModes: teachingModes ?? this.teachingModes,
      yearsOfExperience: yearsOfExperience ?? this.yearsOfExperience,
      languages: languages ?? this.languages,
      bio: bio ?? this.bio,
      contactPhone: contactPhone ?? this.contactPhone,
      whatsappNumber: whatsappNumber ?? this.whatsappNumber,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      verificationStatus: verificationStatus ?? this.verificationStatus,
    );
  }

  @override
  bool operator ==(Object other) => other is Teacher && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Teacher($id, $fullName)';
}
