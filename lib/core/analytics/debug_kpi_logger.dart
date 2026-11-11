import 'package:flutter/foundation.dart';

import 'kpi_logger.dart';

/// Writes KPI events to the debug console. No-op in release builds.
class DebugKpiLogger implements KpiLogger {
  const DebugKpiLogger();

  @override
  void log(KpiEvent event) {
    if (kDebugMode) {
      debugPrint('[kpi] ${event.name} ${event.properties}');
    }
  }
}

/// Collects events in memory; useful in tests.
class RecordingKpiLogger implements KpiLogger {
  final List<KpiEvent> events = [];

  @override
  void log(KpiEvent event) => events.add(event);
}
