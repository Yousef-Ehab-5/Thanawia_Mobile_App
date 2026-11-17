/// Route paths. Features navigate by these IDs, never by importing another feature
/// (ADR-001).
abstract final class AppRoutes {
  /// Tab destinations (one branch each in the tab shell).
  static const String home = '/home';
  static const String explore = '/explore';
  static const String saved = '/saved';
  static const String profile = '/profile';

  /// Tab paths in bottom-navigation order.
  static const List<String> tabs = [home, explore, saved, profile];

  // Detail pages are added here in Phase 4, for example:
  //   static String teacher(String teacherId) => '/teachers/$teacherId';
  //   static String center(String centerId) => '/centers/$centerId';
}
