/// Element-wise equality for the immutable lists and sets held by models.
///
/// Dart's `List` and `Set` compare by identity, so value types that contain them
/// use these helpers in `==`, and `Object.hashAll` / `Object.hashAllUnordered`
/// in `hashCode`.
bool listsEqual<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// True when [a] and [b] contain the same elements.
bool setsEqual<T>(Set<T> a, Set<T> b) =>
    identical(a, b) || (a.length == b.length && a.containsAll(b));
