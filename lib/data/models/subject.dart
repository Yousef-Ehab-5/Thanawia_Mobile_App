import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/model_validation.dart';

/// A school subject, e.g. Physics.
final class Subject {
  Subject({
    required this.id,
    required String name,
    required this.curriculumOrder,
    this.iconKey,
    this.nameAr,
    this.active = true,
  }) : name = requireText(name, 'name');

  final String? nameAr;

  /// False once an administrator stops offering it: existing classes keep it.
  final bool active;

  final SubjectId id;

  /// English display name, e.g. "Physics".
  final String name;

  /// Position in the fixed curriculum order (Physics, Chemistry, Math, English,
  /// Arabic, Biology in the demo; final list: decision D8). Lists of subjects follow it.
  final int curriculumOrder;

  /// Which icon the app draws for this subject (e.g. `atom`, `flask`). Data,
  /// not code, so a new subject needs no change to Home. `null` or an unknown
  /// key shows a neutral school icon.
  final String? iconKey;

  @override
  bool operator ==(Object other) =>
      other is Subject &&
      other.id == id &&
      other.name == name &&
      other.curriculumOrder == curriculumOrder &&
      other.iconKey == iconKey &&
      other.nameAr == nameAr &&
      other.active == active;

  @override
  int get hashCode =>
      Object.hash(id, name, curriculumOrder, iconKey, nameAr, active);

  @override
  String toString() => 'Subject($id, $name)';
}
