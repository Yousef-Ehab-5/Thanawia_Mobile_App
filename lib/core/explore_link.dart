import 'package:thanawia/core/route_paths.dart';

/// What an Explore link asks for (S04 §5, S05 §5), read from the query
/// parameters of `/explore`: `tab`, `subject`, `focus` and `area`.
///
/// A link starts a **fresh search**: Explore resets its filters, search text
/// and sort to the student's defaults, then applies what the link names. A link
/// without any parameter (the Explore tab itself, or the page after a link was
/// handled) changes nothing, so the tab keeps its last state (S05 §5).
final class ExploreLink {
  const ExploreLink({
    this.centers = false,
    this.subjectId,
    this.focusSearch = false,
    this.allAreas = false,
  });

  /// Reads the query parameters of an Explore location. Unknown parameters and
  /// unknown values are ignored.
  factory ExploreLink.fromQuery(Map<String, String> query) {
    final subject = query[RoutePaths.exploreSubjectQuery]?.trim();
    return ExploreLink(
      centers: query[RoutePaths.exploreTabQuery] == RoutePaths.centersTab,
      subjectId: subject == null || subject.isEmpty ? null : subject,
      focusSearch:
          query[RoutePaths.exploreFocusQuery] == RoutePaths.focusSearch,
      allAreas: query[RoutePaths.exploreAreaQuery] == RoutePaths.allAreas,
    );
  }

  /// No parameters: keep Explore as it is.
  static const ExploreLink none = ExploreLink();

  /// The Centers tab, instead of Teachers.
  final bool centers;

  /// A subject ID to preselect, e.g. `physics`.
  final String? subjectId;

  /// Focus the search field and open the keyboard.
  final bool focusSearch;

  /// Show all areas instead of the student's area.
  final bool allAreas;

  /// True when the link asks for anything at all.
  bool get isNone => this == none;

  @override
  bool operator ==(Object other) =>
      other is ExploreLink &&
      other.centers == centers &&
      other.subjectId == subjectId &&
      other.focusSearch == focusSearch &&
      other.allAreas == allAreas;

  @override
  int get hashCode => Object.hash(centers, subjectId, focusSearch, allAreas);

  @override
  String toString() =>
      'ExploreLink(centers: $centers, subject: $subjectId, '
      'focusSearch: $focusSearch, allAreas: $allAreas)';
}
