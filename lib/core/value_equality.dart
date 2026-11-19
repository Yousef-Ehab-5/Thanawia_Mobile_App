import 'package:thanawia/core/collection_equality.dart';

/// Value equality for immutable display values (ADR-001: "state is immutable
/// with value equality"). A class lists the fields that make up its value in
/// [props]; two instances of the same class are equal when all of them are,
/// comparing lists and sets element by element.
///
/// ```dart
/// final class Row with ValueEquality {
///   const Row(this.a, this.b);
///   final String a;
///   final List<String> b;
///   @override
///   List<Object?> get props => [a, b];
/// }
/// ```
mixin ValueEquality {
  /// The fields that make up this value.
  List<Object?> get props;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ValueEquality &&
          other.runtimeType == runtimeType &&
          _same(props, other.props));

  @override
  int get hashCode => Object.hash(runtimeType, _hash(props));

  static bool _same(Object? a, Object? b) {
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (!_same(a[i], b[i])) return false;
      }
      return true;
    }
    if (a is Set && b is Set) return setsEqual<Object?>(a, b);
    return a == b;
  }

  static int _hash(Object? value) {
    if (value is List) return Object.hashAll(value.map(_hash));
    if (value is Set) return Object.hashAllUnordered(value.map(_hash));
    return value.hashCode;
  }
}
