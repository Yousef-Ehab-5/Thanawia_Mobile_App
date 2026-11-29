import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/history/lifecycle_history.dart';
import 'package:thanawia/display/proto_format.dart';

/// One line of a registration's or booking's history, ready to show.
final class HistoryLine with ValueEquality {
  const HistoryLine({required this.title, required this.when, this.reason});

  final String title;
  final String when;
  final String? reason;

  @override
  List<Object?> get props => [title, when, reason];
}

/// What the history section shows; null when the data source keeps no history
/// (the local simulation).
final class HistoryView with ValueEquality {
  const HistoryView({required this.lines, this.note});

  /// Oldest first.
  final List<HistoryLine> lines;

  /// Said when the record is older than the history (nothing is invented).
  final String? note;

  @override
  List<Object?> get props => [lines, note];
}

HistoryView? historyView(LifecycleHistory history) {
  if (!history.kept) return null;
  return HistoryView(
    lines: [
      for (final e in history.events)
        HistoryLine(
          title: historyTitle(e),
          when: fmtInstant(e.at),
          reason: e.reason,
        ),
    ],
    note: history.complete
        ? null
        : 'Changes made before the history was kept are not shown.',
  );
}

/// "Canceled by the center", "You requested a place", …
String historyTitle(HistoryEvent e) {
  final by = switch (e.actor) {
    HistoryActor.student => 'by you',
    HistoryActor.center => 'by the center',
    HistoryActor.thanawia => 'by Thanawia',
    HistoryActor.system => 'automatically',
    HistoryActor.other => '',
  };
  String ended(String what) => by.isEmpty ? what : '$what $by';
  final you = e.actor == HistoryActor.student;
  return switch (e.kind) {
    HistoryEventKind.registrationRequested => 'Application sent',
    HistoryEventKind.registrationDetailsUpdated =>
      you ? 'You updated your details' : 'Details updated by the center',
    HistoryEventKind.registrationCorrectionRequested =>
      'The center asked for a correction',
    HistoryEventKind.registrationResubmitted => 'Sent back for review',
    HistoryEventKind.registrationConfirmed => 'Approved by the center',
    HistoryEventKind.registrationRejected => 'Not approved by the center',
    HistoryEventKind.registrationCanceled ||
    HistoryEventKind.bookingCanceled => ended('Canceled'),
    HistoryEventKind.registrationFeeStatusChanged => 'Fee status updated',
    HistoryEventKind.registrationChangeRequested => 'You asked for a change',
    HistoryEventKind.registrationChangeApplied =>
      'The center applied your change',
    HistoryEventKind.bookingRequested => 'Place requested',
    HistoryEventKind.bookingConfirmed => 'Confirmed by the center',
    HistoryEventKind.bookingRejected => 'Not approved by the center',
    HistoryEventKind.bookingHoldExpired =>
      'Request expired (no answer in time)',
    HistoryEventKind.bookingPaymentStatusChanged => 'Payment status updated',
    HistoryEventKind.unknown => 'Updated',
  };
}
