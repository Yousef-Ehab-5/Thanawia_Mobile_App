import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// What the live connection reports.
enum LiveEvent {
  /// Listening: changes arrive as they happen.
  connected,

  /// Something of this teacher changed (an affiliation, an enrollment, a
  /// lecture, a class).
  changed,

  /// Not listening (closed, timed out or failed): rely on polling.
  lost,
}

/// Tells the dashboard when to read again. Events carry no data: everything
/// is read again through the teacher server functions.
abstract interface class TeacherChangeFeed {
  Stream<LiveEvent> watch(String teacherId);
}

/// Supabase Realtime over the teacher's own `teacher_events` rows (migration
/// 15). Realtime applies RLS, so only this teacher's events arrive, and the
/// rows hold no student data. Bookings are never subscribed to.
final class SupabaseTeacherChangeFeed implements TeacherChangeFeed {
  SupabaseTeacherChangeFeed(this._client);

  final SupabaseClient _client;
  var _serial = 0;

  @override
  Stream<LiveEvent> watch(String teacherId) {
    late final StreamController<LiveEvent> out;
    RealtimeChannel? channel;
    out = StreamController<LiveEvent>(
      onListen: () {
        channel = _client.channel('teacher-events-${_serial++}')
          ..onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'teacher_events',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'teacher_id',
              value: teacherId,
            ),
            callback: (_) {
              if (!out.isClosed) out.add(LiveEvent.changed);
            },
          );
        channel!.subscribe((status, _) {
          if (out.isClosed) return;
          out.add(
            status == RealtimeSubscribeStatus.subscribed
                ? LiveEvent.connected
                : LiveEvent.lost,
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

/// `null` (tests): no live connection, polling only.
final teacherChangeFeedProvider = Provider<TeacherChangeFeed?>((ref) => null);
