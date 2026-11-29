import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_timeline.dart';
import 'package:thanawia/display/proto_format.dart';

/// The history of a registration or booking as a dashboard sees it (Phase 7B,
/// `center_lifecycle_history` and `admin_lifecycle_history`).
final class DashboardHistory {
  const DashboardHistory({
    required this.events,
    required this.complete,
    this.confirmedAt,
  });

  final List<DashboardHistoryEvent> events;

  /// False for a record older than the history (only later changes shown).
  final bool complete;

  /// The first confirmation, kept after a cancellation.
  final DateTime? confirmedAt;
}

final class DashboardHistoryEvent {
  const DashboardHistoryEvent({
    required this.event,
    required this.actor,
    required this.at,
    this.actorId,
    this.reason,
  });

  /// The server's event name, e.g. "booking_confirmed".
  final String event;

  /// student, center_owner, center_staff, admin (administrators' view) or
  /// thanawia (centers' view), system, other.
  final String actor;
  final DateTime at;

  /// Only in the administrators' view, and only for administrator actions.
  final String? actorId;
  final String? reason;
}

DashboardHistory dashboardHistoryFromJson(Map<String, dynamic> json) {
  final confirmed = json['confirmed_at'];
  return DashboardHistory(
    complete: json['complete'] == true,
    confirmedAt: confirmed is String ? DateTime.parse(confirmed).toUtc() : null,
    events: [
      for (final e in json['events'] as List<dynamic>? ?? const [])
        if (e case final Map<String, dynamic> row)
          DashboardHistoryEvent(
            event: '${row['event']}',
            actor: '${row['actor'] ?? 'other'}',
            at: DateTime.parse(row['at'] as String).toUtc(),
            actorId: row['actor_id'] as String?,
            reason: row['reason'] as String?,
          ),
    ],
  );
}

String _who(String actor) => switch (actor) {
  'student' => 'the student',
  'center_owner' => 'a center owner',
  'center_staff' => 'center staff',
  'center' => 'the center',
  'admin' || 'thanawia' => 'Thanawia',
  'system' => 'the system',
  _ => 'someone',
};

/// "Confirmed by center staff", "Hold expired", …
String dashboardHistoryTitle(DashboardHistoryEvent e) {
  final by = _who(e.actor);
  return switch (e.event) {
    'registration_requested' => 'Registration requested by $by',
    'registration_details_updated' => 'Details updated by $by',
    'registration_correction_requested' => 'Correction requested by $by',
    'registration_resubmitted' => 'Resubmitted by $by',
    'registration_confirmed' => 'Registration confirmed by $by',
    'registration_rejected' => 'Registration rejected by $by',
    'registration_canceled' => 'Registration canceled by $by',
    'registration_fee_status_changed' => 'Fee status changed by $by',
    'registration_change_requested' => 'Change requested by $by',
    'registration_change_applied' => 'Change applied by $by',
    'booking_requested' => 'Booking requested by $by',
    'booking_confirmed' => 'Booking confirmed by $by',
    'booking_rejected' => 'Booking rejected by $by',
    'booking_canceled' => 'Booking canceled by $by',
    'booking_hold_expired' => 'Hold expired (no decision in time)',
    'booking_payment_status_changed' => 'Payment status changed by $by',
    final other => '$other ($by)',
  };
}

/// The body of a history dialog over any loading state.
class DashboardHistoryView extends StatelessWidget {
  const DashboardHistoryView({
    required this.history,
    required this.onRetry,
    this.showActorIds = false,
    super.key,
  });

  final AsyncValue<DashboardHistory> history;
  final VoidCallback onRetry;
  final bool showActorIds;

  @override
  Widget build(BuildContext context) => switch (history) {
    AsyncData(:final value) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (value.confirmedAt != null) ...[
          Text(
            'First confirmed ${fmtInstant(value.confirmedAt!)}',
            style: context.appText.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.s8),
        ],
        AppTimeline(
          title: 'History',
          note: value.complete
              ? null
              : 'This record is older than the history: only the changes '
                    'recorded since are shown. Nothing earlier is invented.',
          entries: [
            for (final e in value.events)
              AppTimelineEntry(
                title: dashboardHistoryTitle(e),
                when: fmtInstant(e.at),
                detail: [
                  ?e.reason,
                  if (showActorIds && e.actorId != null)
                    'Administrator account ${e.actorId}',
                ].join('\n').ifNotEmpty,
              ),
          ],
        ),
      ],
    ),
    AsyncError() => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('The history could not be loaded.'),
        const SizedBox(height: AppSpacing.s8),
        AppSecondaryButton(label: 'Try again', onPressed: onRetry),
      ],
    ),
    _ => const Padding(
      padding: EdgeInsets.all(AppSpacing.s24),
      child: Center(child: CircularProgressIndicator()),
    ),
  };
}

extension on String {
  String? get ifNotEmpty => isEmpty ? null : this;
}

/// Opens a dialog showing [body] (a [DashboardHistoryView] inside a
/// Consumer that watches the history provider).
Future<void> showDashboardHistoryDialog(
  BuildContext context, {
  required String title,
  required Widget body,
}) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: Text(title),
    content: SizedBox(width: 480, child: SingleChildScrollView(child: body)),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Close'),
      ),
    ],
  ),
);
