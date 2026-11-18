/// Route paths of pages opened above the tabs. Features navigate by these
/// paths, never by importing another feature (ADR-001). Plain strings, so this
/// stays in pure Dart; the router in `lib/routing/` registers the patterns.
abstract final class RoutePaths {
  static const String teacherPattern = '/teachers/:teacherId';
  static const String centerPattern = '/centers/:centerId';

  /// Path parameter names used in the patterns above.
  static const String teacherIdParam = 'teacherId';
  static const String centerIdParam = 'centerId';

  /// Query parameter naming the teaching location to select on a teacher
  /// profile: a branch ID, or [onlineLocation].
  static const String locationQuery = 'location';

  /// Query parameter naming the branch to select on a center profile.
  static const String branchQuery = 'branch';

  /// The [locationQuery] value for online classes.
  static const String onlineLocation = 'online';

  /// A teacher profile, optionally with a location pre-selected.
  static String teacher(String teacherId, {String? location}) => _path(
    'teachers',
    teacherId,
    location == null ? null : {locationQuery: location},
  );

  /// A center profile, optionally with a branch pre-selected.
  static String center(String centerId, {String? branch}) =>
      _path('centers', centerId, branch == null ? null : {branchQuery: branch});

  static String _path(String section, String id, Map<String, String>? query) {
    final path = '/$section/${Uri.encodeComponent(id)}';
    if (query == null) return path;
    return '$path?${Uri(queryParameters: query).query}';
  }
}
