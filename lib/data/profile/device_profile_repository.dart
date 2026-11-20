import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/data/profile/study_record_codec.dart';
import 'package:thanawia/data/profile/study_rules.dart';
import 'package:thanawia/data/profile/study_storage.dart';

/// [ProfileRepository] on the device (S03 §9, S3-18), used in **every** build:
/// it holds the student's own choices, not demo data.
///
/// **Reading** (`load`) never throws and **never writes**: a recovery step, a
/// notice or a migration never touches the stored value. Four situations are
/// kept apart:
///
/// 1. **No record**: a genuine first run, empty details, no warning.
/// 2. **A recognizable version 1 record with invalid or missing fields**: the
///    individually valid selections are kept (dependency order), a recovery
///    notice is raised.
/// 3. **Corrupted, unreadable, wrong-type or unsupported-version record**, and
///    **a read that throws**: nothing is interpreted, details are empty, a
///    recovery notice is raised, and the stored value is **left as it is** until
///    a complete, valid save replaces it.
/// 4. **A valid record** (a Secondary 1 record with `undecided` stays valid).
///
/// **Saving** validates first: details that are not complete and valid are
/// refused and nothing is written (a draft is never stored). A write that
/// fails is an [Err]; the earlier value is untouched. Nothing is ever logged and
/// no system, track, grade or area is guessed.
final class DeviceProfileRepository implements ProfileRepository {
  DeviceProfileRepository({required this.storage, StudyCatalog? catalog})
    : catalog = catalog ?? bundledStudyCatalog;

  final StudyStorage storage;
  final StudyCatalog catalog;

  @override
  Future<StudyLoad> load() async {
    final String? raw;
    try {
      raw = await storage.read();
    } on Object {
      // A failing read is an unreadable record: nothing is guessed.
      return const StudyLoad(
        StudentPreferences(),
        recovery: StudyRecovery.unreadable,
      );
    }
    switch (readStudyRecord(raw)) {
      case NoStudyRecord():
        return const StudyLoad(StudentPreferences(), firstRun: true);
      case UnreadableStudyRecord():
        return const StudyLoad(
          StudentPreferences(),
          recovery: StudyRecovery.unreadable,
        );
      case RecognizedStudyRecord(:final details, :final malformed):
        final check = checkStudy(catalog, details);
        final clean = check.complete && !check.clearedAny && !malformed;
        return StudyLoad(
          check.valid,
          recovery: clean ? StudyRecovery.none : StudyRecovery.partlyInvalid,
        );
    }
  }

  @override
  Future<Result<StudentPreferences>> save(
    StudentPreferences preferences,
  ) async {
    final check = checkStudy(catalog, preferences);
    if (!check.complete || check.clearedAny) {
      // A draft, or details the catalog does not know: never stored.
      return const Err(UnexpectedFailure('study details are not valid'));
    }
    try {
      await storage.write(encodeStudyRecord(check.valid));
    } on Object {
      return const Err(UnexpectedFailure('study details were not saved'));
    }
    return Ok(check.valid);
  }
}
