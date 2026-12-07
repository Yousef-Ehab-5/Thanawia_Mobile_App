import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/model_validation.dart';

/// A school grade, e.g. Secondary 3. The final grade and track list is
/// decision D8; the demo uses Secondary 1–3.
final class Grade {
  Grade({
    required this.id,
    required String name,
    required this.level,
    this.nameAr,
    this.active = true,
  }) : name = requireText(name, 'name') {
    if (level < 1) {
      throw ArgumentError.value(level, 'level', 'must be 1 or more');
    }
  }

  final GradeId id;

  /// English display name, e.g. "Secondary 3".
  final String name;

  /// 1 for Secondary 1, 2 for Secondary 2, … Grade lists are ordered by level,
  /// and labels such as "Secondary 2 & 3" are built from it.
  final int level;

  final String? nameAr;

  /// False once an administrator stops offering it.
  final bool active;

  @override
  bool operator ==(Object other) =>
      other is Grade &&
      other.id == id &&
      other.name == name &&
      other.level == level &&
      other.nameAr == nameAr &&
      other.active == active;

  @override
  int get hashCode => Object.hash(id, name, level, nameAr, active);

  @override
  String toString() => 'Grade($id, $name)';
}
