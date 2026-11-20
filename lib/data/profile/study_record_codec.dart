import 'dart:convert';

import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/profile/profile_repository.dart';

/// The one stored value (S03 §9, S3-18): version 1 of the study record.
///
/// ```json
/// { "v": 1, "gradeId": "secondary-2", "systemStatus": "decided",
///   "systemId": "egyptian-baccalaureate", "trackId": "eb-business",
///   "areaId": "shoubra" }
/// ```
///
/// `systemStatus` is `"decided"` (with `systemId`) or `"undecided"` (with no
/// `systemId`, and no `trackId`). `trackId` is present only when the pair has
/// tracks. Only complete, valid details are encoded.
const studyRecordVersion = 1;

/// What the stored text turned out to be, before anything is checked against the
/// catalog.
sealed class StudyRecordRead {
  const StudyRecordRead();
}

/// Nothing is stored: a genuine first run.
final class NoStudyRecord extends StudyRecordRead {
  const NoStudyRecord();
}

/// Not a recognizable version 1 record: not valid JSON, not an object, a
/// missing or non-integer or **unsupported version**, or a field of the wrong
/// type. **No field of it is interpreted.**
final class UnreadableStudyRecord extends StudyRecordRead {
  const UnreadableStudyRecord();
}

/// A recognizable version 1 record. [details] holds what its fields say, as
/// plain selections (nothing is checked against the catalog yet). [malformed] is
/// true when the status/ID fields contradict each other (for example `undecided`
/// with a system ID, `decided` without one, or an unknown status): the system
/// choice is then left empty, never guessed.
final class RecognizedStudyRecord extends StudyRecordRead {
  const RecognizedStudyRecord(this.details, {required this.malformed});

  final StudentPreferences details;
  final bool malformed;
}

/// Reads [raw] (the stored text, or `null` when nothing is stored).
StudyRecordRead readStudyRecord(String? raw) {
  if (raw == null) return const NoStudyRecord();
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } on FormatException {
    return const UnreadableStudyRecord();
  }
  if (decoded is! Map<String, dynamic>) return const UnreadableStudyRecord();
  final json = decoded;
  final version = json['v'];
  if (version is! int || version != studyRecordVersion) {
    return const UnreadableStudyRecord();
  }
  String? text(String key) {
    // Absent is fine; present must be a string.
    if (!json.containsKey(key)) return null;
    final value = json[key];
    if (value is! String) throw const FormatException('wrong type');
    return value;
  }

  try {
    final gradeId = text('gradeId');
    final status = text('systemStatus');
    final systemId = text('systemId');
    final trackId = text('trackId');
    final areaId = text('areaId');

    SystemChoice? choice;
    var malformed = false;
    switch (status) {
      case null:
        malformed = systemId != null;
      case 'decided':
        if (systemId == null) {
          malformed = true;
        } else {
          choice = DecidedSystem(EducationSystemId(systemId));
        }
      case 'undecided':
        if (systemId == null) {
          choice = const UndecidedSystem();
        } else {
          malformed = true;
        }
      default:
        malformed = true;
    }
    return RecognizedStudyRecord(
      StudentPreferences(
        gradeId: gradeId == null ? null : GradeId(gradeId),
        systemChoice: choice,
        trackId: trackId == null ? null : AcademicTrackId(trackId),
        areaId: areaId == null ? null : AreaId(areaId),
      ),
      malformed: malformed,
    );
  } on FormatException {
    return const UnreadableStudyRecord();
  }
}

/// The text to store for [details]. The caller has already checked that they are
/// complete and valid; a draft is never encoded.
String encodeStudyRecord(StudentPreferences details) {
  final choice = details.systemChoice;
  return jsonEncode(<String, Object>{
    'v': studyRecordVersion,
    'gradeId': ?details.gradeId?.value,
    'systemStatus': switch (choice) {
      DecidedSystem() => 'decided',
      UndecidedSystem() => 'undecided',
      null => throw ArgumentError('no system choice to store'),
    },
    if (choice is DecidedSystem) 'systemId': choice.id.value,
    'trackId': ?details.trackId?.value,
    'areaId': ?details.areaId?.value,
  });
}
