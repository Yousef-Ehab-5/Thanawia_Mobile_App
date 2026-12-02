import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/booking/staff_repository.dart'
    show dataRevisionProvider;
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/ticket/ticket.dart';
import 'package:thanawia/data/ticket/ticket_repository.dart';
import 'package:thanawia/display/ticket_display.dart';

/// Which lecture's ticket: the booking and the lecture's date and start (Cairo).
typedef TicketKey = ({BookingId bookingId, CalendarDate date, ClockTime start});

/// The ticket named by a link's path parameters (`/tickets/:bookingId/:date/
/// :start`, date `YYYY-MM-DD`, start `HHMM`), or `null` when they are not a
/// real booking id, date and time. Nothing from a link is trusted beyond its
/// shape: the server decides whether the ticket exists and is the student's.
TicketKey? parseTicketKey(Map<String, String> params) {
  final id = params[RoutePaths.bookingIdParam];
  final date = params[RoutePaths.ticketDateParam];
  final start = params[RoutePaths.ticketStartParam];
  if (id == null || date == null || start == null) return null;
  if (!RegExp(r'^[A-Za-z0-9_-]{1,64}$').hasMatch(id)) return null;
  final d = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(date);
  final t = RegExp(r'^(\d{2})(\d{2})$').firstMatch(start);
  if (d == null || t == null) return null;
  try {
    return (
      bookingId: BookingId(id),
      date: CalendarDate(
        int.parse(d.group(1)!),
        int.parse(d.group(2)!),
        int.parse(d.group(3)!),
      ),
      start: ClockTime(int.parse(t.group(1)!), int.parse(t.group(2)!)),
    );
  } on ArgumentError {
    return null;
  }
}

/// The My Ticket screen's states.
sealed class TicketViewState {
  const TicketViewState();
}

final class TicketLoading extends TicketViewState {
  const TicketLoading();
}

/// No ticket the student may see (not theirs, not confirmed, no such lecture).
final class TicketUnavailable extends TicketViewState {
  const TicketUnavailable();
}

final class TicketFailed extends TicketViewState {
  const TicketFailed({required this.offline});

  final bool offline;
}

final class TicketLoaded extends TicketViewState {
  const TicketLoaded(this.display, {this.refreshing = false});

  final TicketDisplay display;

  /// A newer answer is being read; the shown ticket stays on screen.
  final bool refreshing;
}

final ticketNotifierProvider = NotifierProvider.autoDispose
    .family<TicketNotifier, TicketViewState, TicketKey>(TicketNotifier.new);

/// The My Ticket ViewModel. While the ticket is waiting to open it asks again
/// every [idleEvery] so the QR code appears by itself; while it is open it asks
/// every `refreshSeconds` the server gave (the QR code and the typed code
/// change). A live signal from the server (attendance recorded, cash received,
/// the booking changed) asks at once. A failed refresh keeps the last ticket
/// on screen, but a stale QR code is never kept past its own lifetime: the
/// ticket is dropped to a Retry state after [staleAfter].
class TicketNotifier extends Notifier<TicketViewState> {
  TicketNotifier(this.key);

  final TicketKey key;

  static const idleEvery = Duration(seconds: 30);
  static const staleAfter = Duration(seconds: 150);

  Timer? _timer;
  DateTime? _lastGood;
  bool _reading = false;

  @override
  TicketViewState build() {
    ref.onDispose(() => _timer?.cancel());
    ref.listen(dataRevisionProvider, (_, _) => unawaited(_load()));
    unawaited(_load());
    return const TicketLoading();
  }

  Future<void> retry() async {
    state = const TicketLoading();
    await _load();
  }

  Future<void> _load() async {
    if (_reading) return;
    _reading = true;
    final result = await ref
        .read(ticketRepositoryProvider)
        .ticket(bookingId: key.bookingId, date: key.date, start: key.start);
    _reading = false;
    if (!ref.mounted) return;
    final clock = ref.read(clockProvider);
    switch (result) {
      case Ok(:final value):
        _lastGood = clock.now();
        state = TicketLoaded(ticketDisplay(value));
        _schedule(value);
      case Err(:final failure):
        _timer?.cancel();
        if (failure is NotFoundFailure) {
          state = const TicketUnavailable();
          return;
        }
        final last = _lastGood;
        final stale =
            last == null || clock.now().difference(last) >= staleAfter;
        if (stale || state is! TicketLoaded) {
          state = TicketFailed(offline: failure is OfflineFailure);
        } else {
          // Still within the QR code's life: keep it and try again soon.
          _timer = Timer(const Duration(seconds: 10), _load);
        }
    }
  }

  void _schedule(Ticket ticket) {
    _timer?.cancel();
    final every = switch (ticket.state) {
      TicketState.open => Duration(seconds: ticket.refreshSeconds),
      TicketState.notOpen => idleEvery,
      // Nothing more will change by itself; live signals still arrive.
      TicketState.checkedIn || TicketState.ended => null,
    };
    if (every != null) _timer = Timer(every, _load);
  }
}
