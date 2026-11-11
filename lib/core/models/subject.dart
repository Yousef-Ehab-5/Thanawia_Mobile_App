/// A school subject a teacher can teach (Physics, Chemistry, ...).
///
/// [name] is a stable English key; the UI localises it.
class Subject {
  const Subject({required this.id, required this.name});

  final String id;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is Subject && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);

  @override
  String toString() => 'Subject($id, $name)';
}
