import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'analytics/debug_kpi_logger.dart';
import 'analytics/kpi_logger.dart';

/// Source of "now". Override in tests for deterministic schedule expiry.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Product funnel event sink.
final kpiLoggerProvider = Provider<KpiLogger>((ref) => const DebugKpiLogger());
