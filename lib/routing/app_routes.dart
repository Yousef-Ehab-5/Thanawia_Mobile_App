/// Tab route paths. Features navigate by route paths, never by importing another
/// feature (ADR-001); paths of pages above the tabs (teacher and center
/// profiles) are in `core/route_paths.dart` so features can use them.
abstract final class AppRoutes {
  /// Tab destinations (one branch each in the tab shell).
  static const String home = '/home';
  static const String explore = '/explore';
  static const String schedule = '/schedule';
  static const String profile = '/profile';

  /// Tab paths in bottom-navigation order.
  static const List<String> tabs = [home, explore, schedule, profile];
}
