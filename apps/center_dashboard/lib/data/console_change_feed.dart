import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// What the live connection reports.
enum LiveEvent {
  /// Listening: changes arrive as they happen.
  connected,

  /// A booking or registration the account may see has changed.
  changed,

  /// Not listening (closed, timed out or failed): rely on polling.
  lost,
}

/// Tells the console when to read again. The events carry no data: the
/// console is always read through the server functions.
abstract interface class ConsoleChangeFeed {
  Stream<LiveEvent> watch();
}

/// Supabase Realtime over the bookings and registrations tables (migration
/// 11). Realtime applies the account's RLS, so only its centers' rows count.
final class SupabaseConsoleChangeFeed implements ConsoleChangeFeed {
  SupabaseConsoleChangeFeed(
    this._client, {
    this.tables = const ['bookings', 'registrations'],
    this.name = 'center-console',
  });

  final SupabaseClient _client;

  /// The tables whose changes count (RLS limits them to the account's rows).
  final List<String> tables;
  final String name;
  var _serial = 0;

  @override
  Stream<LiveEvent> watch() {
    late final StreamController<LiveEvent> out;
    RealtimeChannel? channel;
    out = StreamController<LiveEvent>(
      onListen: () {
        channel = _client.channel('$name-${_serial++}');
        for (final table in tables) {
          channel!.onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: table,
            callback: (_) {
              if (!out.isClosed) out.add(LiveEvent.changed);
            },
          );
        }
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
final consoleChangeFeedProvider = Provider<ConsoleChangeFeed?>((ref) => null);
