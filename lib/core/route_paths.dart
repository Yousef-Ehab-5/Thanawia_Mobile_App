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

  /// The Explore tab path.
  static const String explorePath = '/explore';

  /// The Home tab path (the fallback of a profile's back button when it was
  /// opened by a link and there is no page to go back to).
  static const String homePath = '/home';

  /// Query parameters of an Explore link (S04 §5). Explore reads them when it
  /// opens; the student's own area and grade are its defaults.
  static const String exploreTabQuery = 'tab';
  static const String exploreSubjectQuery = 'subject';
  static const String exploreFocusQuery = 'focus';
  static const String exploreAreaQuery = 'area';

  /// Values of the Explore link parameters.
  static const String centersTab = 'centers';
  static const String focusSearch = 'search';
  static const String allAreas = 'all';

  /// A link into Explore: the Teachers tab by default, or [centers]; filtered
  /// by [subject] (a subject ID); with the search field focused
  /// ([focusSearchField]); or without the area filter ([allAreas]).
  static String explore({
    bool centers = false,
    String? subject,
    bool focusSearchField = false,
    bool allAreas = false,
  }) {
    final query = <String, String>{
      if (centers) exploreTabQuery: centersTab,
      exploreSubjectQuery: ?subject,
      if (focusSearchField) exploreFocusQuery: focusSearch,
      if (allAreas) exploreAreaQuery: RoutePaths.allAreas,
    };
    if (query.isEmpty) return explorePath;
    return '$explorePath?${Uri(queryParameters: query).query}';
  }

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
