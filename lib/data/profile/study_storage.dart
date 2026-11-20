import 'package:shared_preferences/shared_preferences.dart';

/// Where the one study record is kept (S03 §9, S3-18). An interface, so tests
/// can simulate stored data, corrupt data, a missing record and failing reads
/// and writes without touching a device.
///
/// **Operations can fail**, and a write that returns is **not** guaranteed to
/// have reached the disk (the plugin says so itself): callers never assume it,
/// and every value is validated again after every restart.
abstract interface class StudyStorage {
  /// The stored text, or `null` when nothing is stored. May throw.
  Future<String?> read();

  /// Stores [value] as the whole record, replacing any earlier one. May throw.
  Future<void> write(String value);
}

/// The key of the one study record. Stable for the life of the app (Phase 8
/// migrates it).
const studyRecordKey = 'study_preferences';

/// [StudyStorage] on the device, through `SharedPreferencesAsync`: one string
/// under one key, read from the platform store on every call (no cache that
/// could go stale).
final class SharedPreferencesStudyStorage implements StudyStorage {
  SharedPreferencesStudyStorage({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _preferences;

  @override
  Future<String?> read() => _preferences.getString(studyRecordKey);

  @override
  Future<void> write(String value) =>
      _preferences.setString(studyRecordKey, value);
}
