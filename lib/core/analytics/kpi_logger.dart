/// Product funnel events from the vision's main KPI:
/// search -> profile view -> contact.
sealed class KpiEvent {
  const KpiEvent();

  String get name;

  Map<String, Object?> get properties;
}

class SearchPerformed extends KpiEvent {
  const SearchPerformed({required this.query, required this.resultCount});

  final String query;
  final int resultCount;

  @override
  String get name => 'search';

  @override
  Map<String, Object?> get properties => {
    'query': query,
    'result_count': resultCount,
  };
}

class TeacherProfileViewed extends KpiEvent {
  const TeacherProfileViewed(this.teacherId);

  final String teacherId;

  @override
  String get name => 'teacher_profile_view';

  @override
  Map<String, Object?> get properties => {'teacher_id': teacherId};
}

class BranchViewed extends KpiEvent {
  const BranchViewed(this.branchId);

  final String branchId;

  @override
  String get name => 'branch_view';

  @override
  Map<String, Object?> get properties => {'branch_id': branchId};
}

/// Sink for [KpiEvent]s. A real analytics implementation arrives in a later
/// phase; version 1 ships a debug-console logger.
abstract interface class KpiLogger {
  void log(KpiEvent event);
}
