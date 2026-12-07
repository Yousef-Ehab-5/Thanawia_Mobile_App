/// Whether two catalog names are the same to a reader: ignoring case and extra
/// spaces. Used so a branch entered with its center's name is not printed twice.
bool sameName(String? a, String? b) {
  if (a == null || b == null) return false;
  return _fold(a) == _fold(b);
}

String _fold(String value) =>
    value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
