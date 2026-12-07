import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/model_validation.dart';

/// One of the two Egyptian secondary education systems the app supports:
/// Thanaweya Amma and the Egyptian Baccalaureate (S03 §3.1).
final class EducationSystem {
  EducationSystem({
    required this.id,
    required String name,
    this.nameAr,
    this.active = true,
  }) : name = requireText(name, 'name');

  final EducationSystemId id;

  /// English display name, e.g. "Thanaweya Amma".
  final String name;

  /// Arabic name, when an administrator has entered one.
  final String? nameAr;

  /// False once an administrator stops offering it: it stays readable for the
  /// students and classes that already use it, and is not offered to others.
  final bool active;

  @override
  bool operator ==(Object other) =>
      other is EducationSystem &&
      other.id == id &&
      other.name == name &&
      other.nameAr == nameAr &&
      other.active == active;

  @override
  int get hashCode => Object.hash(id, name, nameAr, active);

  @override
  String toString() => 'EducationSystem($id)';
}

/// An academic track of one education system, e.g. "Science" of Thanaweya Amma
/// or "Business" of the Egyptian Baccalaureate. Which tracks a student can
/// choose depends on the system **and the grade** (the catalog's table).
final class AcademicTrack {
  AcademicTrack({
    required this.id,
    required this.systemId,
    required String name,
    this.nameAr,
    this.active = true,
  }) : name = requireText(name, 'name');

  final AcademicTrackId id;

  /// The system this track belongs to. A track belongs to exactly one.
  final EducationSystemId systemId;

  /// English display name, e.g. "Arts and Literature".
  final String name;

  final String? nameAr;

  final bool active;

  @override
  bool operator ==(Object other) =>
      other is AcademicTrack &&
      other.id == id &&
      other.systemId == systemId &&
      other.name == name &&
      other.nameAr == nameAr &&
      other.active == active;

  @override
  int get hashCode => Object.hash(id, systemId, name, nameAr, active);

  @override
  String toString() => 'AcademicTrack($id)';
}

/// A student's answer for "Education system" (S03 §3.1, owner decision S3-13).
///
/// [UndecidedSystem] is an **explicit status, not a third curriculum**: it has
/// no catalog entry, no tracks and no ID, and it is valid only in Secondary 1.
sealed class SystemChoice {
  const SystemChoice();
}

/// The student follows (or expects to follow) [id].
final class DecidedSystem extends SystemChoice {
  const DecidedSystem(this.id);

  final EducationSystemId id;

  @override
  bool operator ==(Object other) => other is DecidedSystem && other.id == id;

  @override
  int get hashCode => Object.hash(DecidedSystem, id);

  @override
  String toString() => 'DecidedSystem($id)';
}

/// "Not decided yet": a Secondary 1 student who has not chosen a system.
final class UndecidedSystem extends SystemChoice {
  const UndecidedSystem();

  @override
  bool operator ==(Object other) => other is UndecidedSystem;

  @override
  int get hashCode => (UndecidedSystem).hashCode;

  @override
  String toString() => 'UndecidedSystem()';
}
