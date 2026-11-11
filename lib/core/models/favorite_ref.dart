/// What kind of listing a favorite points at.
enum FavoriteKind { teacher, center }

/// A reference to a favorited listing. Stored locally as `kind:id`.
class FavoriteRef {
  const FavoriteRef(this.kind, this.id);

  const FavoriteRef.teacher(String id) : this(FavoriteKind.teacher, id);

  const FavoriteRef.center(String id) : this(FavoriteKind.center, id);

  final FavoriteKind kind;
  final String id;

  String encode() => '${kind.name}:$id';

  /// Parses a value produced by [encode]. Returns null for unknown input.
  static FavoriteRef? decode(String raw) {
    final separator = raw.indexOf(':');
    if (separator <= 0 || separator == raw.length - 1) {
      return null;
    }
    final kindName = raw.substring(0, separator);
    final id = raw.substring(separator + 1);
    for (final kind in FavoriteKind.values) {
      if (kind.name == kindName) {
        return FavoriteRef(kind, id);
      }
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is FavoriteRef && other.kind == kind && other.id == id;

  @override
  int get hashCode => Object.hash(kind, id);

  @override
  String toString() => 'FavoriteRef(${encode()})';
}
