import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/model_validation.dart';

/// A school subject, e.g. Physics.
final class Subject {
  Subject({
    required this.id,
    required String name,
    required this.curriculumOrder,
  }) : name = requireText(name, 'name');

  final SubjectId id;

  /// English display name, e.g. "Physics".
  final String name;

  /// Position in the fixed curriculum order (Physics, Chemistry, Math, English
  /// in the demo; final list: decision D8). Lists of subjects follow it.
  final int curriculumOrder;

  @override
  bool operator ==(Object other) =>
      other is Subject &&
      other.id == id &&
      other.name == name &&
      other.curriculumOrder == curriculumOrder;

  @override
  int get hashCode => Object.hash(id, name, curriculumOrder);

  @override
  String toString() => 'Subject($id, $name)';
}
