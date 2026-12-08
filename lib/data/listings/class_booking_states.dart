import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/data/models/ids.dart';

/// Whether a listed class takes booking requests, as the server decides it
/// (migration 49). The app never works this out itself.
enum ClassBookingState { open, full, paused, closed }

/// The state of each of a teacher's listed classes. A class that is missing
/// from the answer, or a failed read, means "unknown": nothing is shown.
typedef ReadClassBookingStates =
    Future<Map<OfferingId, ClassBookingState>> Function(TeacherId teacherId);

/// The rows of `class_booking_states`; an unknown word is left out.
Map<OfferingId, ClassBookingState> classBookingStatesFrom(Object? rows) => {
  if (rows is List)
    for (final row in rows)
      if (row case {'offering_id': final String id, 'state': final String word})
        OfferingId(id): ?ClassBookingState.values.asNameMap()[word],
};

/// Nothing by default: demo data has no server to ask. A build that reads the
/// catalog from a database overrides it in `bootstrap.dart`.
final classBookingStatesProvider = Provider<ReadClassBookingStates>(
  (ref) =>
      (_) async => const {},
);
