import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show
        PostgresChangeEvent,
        PostgresChangeFilter,
        PostgresChangeFilterType,
        RealtimeChannel,
        RealtimeSubscribeStatus,
        SupabaseClient;

/// What the live connection reports (Phase 7D).
enum LiveSignal {
  /// Listening: changes arrive as they happen.
  connected,

  /// One of the student's records, or a period they booked, changed.
  changed,

  /// Not listening (closed, timed out, failed or offline): rely on polling.
  lost,
}

/// Tells the app when the signed-in student's records changed on the server.
/// A signal carries no data (`student_events`: a kind and an id, migration
/// 23); the app always reads again through the usual functions. Nothing is
/// stored on the device.
abstract interface class StudentChangeFeed {
  /// Signals for [studentId] until the subscription is canceled.
  Stream<LiveSignal> watch(String studentId);
}

/// Supabase Realtime over `student_events`. Realtime applies the account's
/// row level security, so only the student's own signals arrive; the filter
/// on `student_id` only saves work.
final class SupabaseStudentChangeFeed implements StudentChangeFeed {
  SupabaseStudentChangeFeed(this._client);

  final SupabaseClient _client;
  var _serial = 0;

  @override
  Stream<LiveSignal> watch(String studentId) {
    late final StreamController<LiveSignal> out;
    RealtimeChannel? channel;
    out = StreamController<LiveSignal>(
      onListen: () {
        channel = _client.channel('student-live-${_serial++}')
          ..onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'student_events',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'student_id',
              value: studentId,
            ),
            callback: (_) {
              if (!out.isClosed) out.add(LiveSignal.changed);
            },
          )
          ..subscribe((status, _) {
            if (out.isClosed) return;
            out.add(
              status == RealtimeSubscribeStatus.subscribed
                  ? LiveSignal.connected
                  : LiveSignal.lost,
            );
          });
      },
      onCancel: () async {
        final c = channel;
        channel = null;
        if (c != null) await _client.removeChannel(c);
        await out.close();
      },
    );
    return out.stream;
  }
}

/// `null` (the local simulation, tests): no live connection; the screens read
/// when opened, on pull to refresh and after the student's own changes.
final studentChangeFeedProvider = Provider<StudentChangeFeed?>((ref) => null);
