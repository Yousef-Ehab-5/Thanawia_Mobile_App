// Checks shared by the model constructors. Invalid data throws ArgumentError.
// Repositories build models at their boundary; the Supabase repositories
// (Phase 7) will turn such errors into a Failure instead of crashing a screen.

/// Returns [value] unless it is empty or only whitespace.
String requireText(String value, String name) {
  if (value.trim().isEmpty) {
    throw ArgumentError.value(value, name, 'must not be blank');
  }
  return value;
}

/// Returns [value] unless it is present but blank. Missing information is
/// `null`, never an empty string, so screens can hide it (nothing invented).
String? requireTextOrNull(String? value, String name) =>
    value == null ? null : requireText(value, name);

/// Returns an unmodifiable copy of [values], rejecting duplicates.
List<T> requireUnique<T>(Iterable<T> values, String name) {
  final list = List<T>.unmodifiable(values);
  if (list.toSet().length != list.length) {
    throw ArgumentError.value(values, name, 'must not contain duplicates');
  }
  return list;
}
