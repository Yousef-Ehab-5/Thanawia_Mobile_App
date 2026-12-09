import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia_admin_dashboard/features/classes/class_booking_checklist.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_sections.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_admin_dashboard/ui/admin_widgets.dart';
import 'package:thanawia_admin_dashboard/ui/server_actions.dart';
import 'package:thanawia_dashboard_kit/independence_words.dart';
import 'package:thanawia_dashboard_kit/server_calls.dart';

/// Independent classes waiting for Thanawia's review. Nothing here is public
/// until it is approved.
class ClassReviewsPanel extends ConsumerWidget {
  const ClassReviewsPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref
        .watch(serverDataProvider(const ServerQuery('admin_class_reviews')))
        .value;
    final classes = rowsOf(data?['classes']);
    // Quiet unless there is something to review.
    if (classes.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Independent classes waiting for review'),
        for (final c in classes) _review(context, ref, c),
        const SizedBox(height: AppSpacing.s16),
      ],
    );
  }

  Widget _review(BuildContext context, WidgetRef ref, Map<String, Object?> c) {
    String clock(Object? time) => '$time'.substring(0, 5);
    final times = [
      for (final t in c['times'] as List<Object?>? ?? const [])
        if (t case [final day, final start, final end])
          '$day ${clock(start)} to ${clock(end)}',
    ];
    final price = (((c['price'] as num?) ?? 0) / 100).toStringAsFixed(2);
    final unit = '${c['unit']}'.replaceAll('_', ' ');
    final grades = (c['grade_names'] as List<Object?>? ?? const []).join(', ');
    final facts = <String>[
      '${c['subject_name']} · $grades',
      'EGP $price $unit · capacity ${c['capacity']}',
      '${c['starts']} to ${c['ends']}',
      times.join(', '),
      if (c['group'] != null) 'Group: ${c['group']}',
      if (c['venue'] != null) 'Venue: ${c['venue']} (${c['area_name']})',
      if (c['platform'] != null) 'Platform: ${c['platform']}',
      if (c['join'] != null) 'Join link: ${c['join']}',
      'Payment: ${c['payment']}',
      if (c['description'] != null) '${c['description']}',
    ];
    return ListRow(
      title: '${c['title']} · ${c['teacher']}',
      pills: [
        StatusPill(hostingLabel(c['hosting'] as String?), tone: PillTone.info),
        StatusPill(deliveryModeLabel(c['delivery'] as String?)),
        if (c['is_demo'] == true) const StatusPill('Demo'),
      ],
      subtitle: facts.join('\n'),
      trailing: Wrap(
        children: [
          TextButton(
            onPressed: () => unawaited(
              runAndSay(
                context,
                ref,
                'admin_review_class',
                {
                  'p_offering_id': c['offering_id'],
                  'p_approve': true,
                  'p_note': null,
                },
                'Class approved and published. Booking stays closed.',
              ),
            ),
            child: const Text('Approve'),
          ),
          TextButton(
            onPressed: () => unawaited(
              askAndRun(
                context,
                ref,
                title: 'Send back for changes?',
                message: 'The teacher sees your note.',
                confirmLabel: 'Send back',
                function: 'admin_review_class',
                params: (note) => {
                  'p_offering_id': c['offering_id'],
                  'p_approve': false,
                  'p_note': note,
                },
                done: 'Sent back to the teacher.',
              ),
            ),
            child: const Text('Send back'),
          ),
        ],
      ),
    );
  }
}

Future<void> showClassBookingDialog(
  BuildContext context, {
  required String offeringId,
  required String title,
}) => showDialog<void>(
  context: context,
  builder: (_) => ClassBookingDialog(offeringId: offeringId, title: title),
);

/// Booking management of one class: every condition with where to fix it, the
/// activation decision of a platform owner and its history.
class ClassBookingDialog extends ConsumerWidget {
  const ClassBookingDialog({
    required this.offeringId,
    required this.title,
    super.key,
  });

  final String offeringId;
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AlertDialog(
    title: Text('Booking management · $title'),
    content: SizedBox(
      width: 640,
      child: SingleChildScrollView(
        child: ServerPanel(
          query: ServerQuery('admin_class_booking', {
            'p_offering_id': offeringId,
          }),
          message: independenceMessage,
          builder: (context, data) => _body(context, ref, data),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Close'),
      ),
    ],
  );

  Widget _body(BuildContext context, WidgetRef ref, Map<String, Object?> d) {
    final isOwner = ref.watch(identityProvider).isOwner;
    final state = d['state']! as String;
    final isDemo = d['is_demo'] == true;
    List<String> codes(String key) => [
      for (final r in d[key] as List<Object?>? ?? const []) r! as String,
    ];
    final eligibility = codes('eligibility_reasons');
    final blocks = codes('block_reasons');
    final checks = bookingChecklist(d);
    final missing = checks.where((c) => !c.done).length;
    // Every condition, not only the class's gates: a class with no period or
    // whose organizer takes no requests accepts nothing either.
    final ready = blocks.isEmpty && missing == 0;
    final agreement = (d['agreement'] as Map?)?.cast<String, Object?>();
    final periods = rowsOf(d['periods']);
    final history = rowsOf(d['history']);
    final text = context.appText.bodyMedium;
    final heading = context.appText.titleMedium;

    final suspendedTeacher = d['teacher_suspended'] == true
        ? ', suspended'
        : '';
    final suspendedCenter = d['center_suspended'] == true ? ', suspended' : '';
    final review = reviewStatusLabel(d['review_status'] as String?);
    final until = agreement?['effective_until'];
    final facts = <String>[
      'Publication: ${d['publication_status']}',
      'Teacher: ${d['teacher']} (${d['teacher_status']}, '
              '${d['teacher_verification']}$suspendedTeacher)'
          .trim(),
      if (d['center'] != null)
        'Center: ${d['center']} (${d['center_verification']}$suspendedCenter)'
      else
        'Independent class (review: $review)',
      if (agreement == null)
        'Written agreement: none in force'
      else ...[
        'Written agreement: ${agreement['reference']}',
        'From ${agreement['effective_from']}'
                '${until == null ? '' : ' until $until'}'
            .trim(),
      ],
      'Confirmed bookings: ${d['confirmed_bookings']}',
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.s8,
          runSpacing: AppSpacing.s4,
          children: [
            StatusPill(
              switch (state) {
                'open' => 'Booking opened',
                'paused' => 'Paused',
                _ => 'Closed',
              },
              tone: switch (state) {
                'open' => PillTone.info,
                'paused' => PillTone.warn,
                _ => PillTone.neutral,
              },
            ),
            StatusPill(
              ready ? 'Students can request' : 'Students cannot request yet',
              tone: ready ? PillTone.info : PillTone.warn,
            ),
            if (isDemo) const StatusPill('Demo'),
          ],
        ),
        const SizedBox(height: AppSpacing.s12),
        Text(facts.join('\n'), style: text),
        const SizedBox(height: AppSpacing.s12),
        Text(
          missing == 0
              ? 'What this class needs: everything is done'
              : 'What this class needs: $missing to do',
          style: heading,
        ),
        for (final check in checks) _CheckRow(check),
        if (eligibility.contains('real_bookings_not_open') && isOwner)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () {
                final sections = ref.read(adminSectionProvider.notifier);
                Navigator.of(context).pop();
                sections.open(AdminSection.bookingSettings);
              },
              child: const Text('Go to Booking settings'),
            ),
          ),
        const SizedBox(height: AppSpacing.s12),
        Text('Periods and seats', style: heading),
        if (periods.isEmpty)
          Text('No booking period yet.', style: text)
        else
          for (final p in periods)
            Text(
              '${p['label']} (${p['starts_on']} to ${p['ends_on']}): '
              '${p['used']} of ${p['quota']} seats taken · '
              '${'${p['availability']}'.replaceAll('_', ' ')}',
              style: text,
            ),
        const SizedBox(height: AppSpacing.s12),
        if (!isOwner)
          Text('Only a platform owner can change booking.', style: text)
        else
          Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s8,
            children: [
              if (state != 'open')
                FilledButton(
                  // Opening needs every other condition first.
                  onPressed: eligibility.isEmpty
                      ? () => _change(
                          context,
                          ref,
                          action: state == 'paused' ? 'reopen' : 'open',
                          label: state == 'paused' ? 'Reopen' : 'Open booking',
                          message: isDemo
                              ? 'Only this demo class is affected.'
                              : 'Only this class is affected. Students can then '
                                    'send real booking requests.',
                        )
                      : null,
                  child: Text(state == 'paused' ? 'Reopen' : 'Open booking'),
                ),
              if (state == 'open')
                OutlinedButton(
                  onPressed: () => _change(
                    context,
                    ref,
                    action: 'pause',
                    label: 'Pause',
                    message:
                        'No new requests. Requests already waiting can still '
                        'be decided. No booking is cancelled.',
                  ),
                  child: const Text('Pause'),
                ),
              if (state != 'closed')
                OutlinedButton(
                  onPressed: () => _change(
                    context,
                    ref,
                    action: 'close',
                    label: 'Close booking',
                    message:
                        'No new requests and no further confirmations. '
                        'Confirmed bookings are not cancelled.',
                  ),
                  child: const Text('Close booking'),
                ),
            ],
          ),
        const SizedBox(height: AppSpacing.s12),
        Text('Activation history', style: heading),
        if (history.isEmpty)
          Text('Never opened.', style: text)
        else
          for (final h in history)
            Text(
              '${'${h['at']}'.replaceFirst('T', ' ').split('.').first} · '
              '${h['from']} to ${h['to']} · ${h['by'] ?? 'removed account'}: '
              '${h['reason']}',
              style: context.appText.caption,
            ),
      ],
    );
  }

  void _change(
    BuildContext context,
    WidgetRef ref, {
    required String action,
    required String label,
    required String message,
  }) => unawaited(
    askAndRun(
      context,
      ref,
      title: '$label?',
      message: '$message Give a reason of at least 10 characters.',
      confirmLabel: label,
      minLength: 10,
      function: 'admin_set_class_booking',
      params: (reason) => {
        'p_offering_id': offeringId,
        'p_action': action,
        'p_reason': reason,
      },
      done: 'Booking updated for this class.',
    ),
  );
}

/// One condition: done or not is said in words too, never by colour alone.
class _CheckRow extends StatelessWidget {
  const _CheckRow(this.check);

  final BookingCheck check;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.s8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          check.done ? Icons.check_circle_outline : Icons.error_outline,
          size: 20,
          color: check.done
              ? context.appColors.success
              : context.appColors.warning,
          semanticLabel: check.done ? 'Done' : 'To do',
        ),
        const SizedBox(width: AppSpacing.s8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(check.title, style: context.appText.labelLarge),
              if (check.fix case final fix?)
                Text(fix, style: context.appText.bodyMedium),
            ],
          ),
        ),
      ],
    ),
  );
}
