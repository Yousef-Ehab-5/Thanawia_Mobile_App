import 'package:flutter_riverpod/flutter_riverpod.dart';

/// "The student tapped the tab they were already on" (S04 §4.8: Home and
/// Explore then scroll to the top). The tab shell reports it; the page of that
/// tab listens. It lives in `display/` because the shell (`routing/`) and the
/// features both import it, and features may not import `routing/`.
final class TabReselect {
  const TabReselect({this.tabIndex = -1, this.count = 0});

  /// The tab that was tapped again (0 = Home, 1 = Explore, …); -1 before any.
  final int tabIndex;

  /// How many times a tab was tapped again; changes on every tap, so listeners
  /// react even when the same tab is tapped twice in a row.
  final int count;

  @override
  bool operator ==(Object other) =>
      other is TabReselect &&
      other.tabIndex == tabIndex &&
      other.count == count;

  @override
  int get hashCode => Object.hash(tabIndex, count);
}

final tabReselectProvider = NotifierProvider<TabReselectNotifier, TabReselect>(
  TabReselectNotifier.new,
);

class TabReselectNotifier extends Notifier<TabReselect> {
  @override
  TabReselect build() => const TabReselect();

  /// Reports that tab [tabIndex] was tapped while selected.
  void reselected(int tabIndex) =>
      state = TabReselect(tabIndex: tabIndex, count: state.count + 1);
}
