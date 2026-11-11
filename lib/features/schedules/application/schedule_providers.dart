import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/demo_schedule_repository.dart';
import '../data/schedule_repository.dart';

/// Composition root for schedule data. Swap the implementation here when the
/// live backend arrives.
final scheduleRepositoryProvider = Provider<ScheduleRepository>(
  (ref) => DemoScheduleRepository(),
);
