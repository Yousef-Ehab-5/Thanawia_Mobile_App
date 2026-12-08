import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia_dashboard_kit/field_dialog.dart';
import 'package:thanawia_dashboard_kit/independence_words.dart';
import 'package:thanawia_dashboard_kit/server_calls.dart';

Future<bool> _run(
  BuildContext context,
  WidgetRef ref,
  String function,
  Map<String, Object?> params,
  String done,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final refusal = await runServer(ref, function, params);
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        refusal == null ? done : independenceMessage(refusal.reason),
      ),
    ),
  );
  return refusal == null;
}

/// Classes and class changes that teachers of this center proposed. Only the
/// center applies them; a new class is saved as a draft it lists itself.
class TeacherProposalsPanel extends ConsumerWidget {
  const TeacherProposalsPanel({
    required this.centerId,
    required this.onChanged,
    super.key,
  });

  final String centerId;

  /// The center's classes are read again after an approval.
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref
        .watch(
          serverDataProvider(
            ServerQuery('center_class_proposals', {'p_center_id': centerId}),
          ),
        )
        .value;
    final waiting = [
      for (final p in rowsOf(data?['proposals']))
        if (p['status'] == 'pending') p,
    ];
    // Quiet unless a teacher is waiting for an answer.
    if (waiting.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s16),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Class proposals from your teachers',
              style: context.appText.titleMedium,
            ),
            for (final p in waiting) _proposal(context, ref, p),
          ],
        ),
      ),
    );
  }

  Widget _proposal(
    BuildContext context,
    WidgetRef ref,
    Map<String, Object?> p,
  ) {
    final data = (p['data']! as Map).cast<String, Object?>();
    final times = [
      for (final s in rowsOf(data['slots']))
        '${s['day']} ${s['start']} to ${s['end']}',
    ].join(', ');
    final price = ((data['price_piasters'] as num?) ?? 0) / 100;
    final delivery = deliveryModeLabel(data['delivery_mode'] as String?);
    final facts = <String>[
      '${p['teacher']} · ${p['branch']}',
      '${p['subject']} · ${(p['grades'] as List<Object?>? ?? []).join(', ')}',
      'EGP ${price.toStringAsFixed(2)} ${'${data['price_unit']}'.replaceAll('_', ' ')}',
      '$delivery · capacity ${data['capacity'] ?? 'not stated'}',
      if (times.isNotEmpty) times,
    ];
    final change = p['offering_id'] != null;
    final before = (p['before'] as Map?)?.cast<String, Object?>() ?? {};
    final changes = change ? proposalChanges(before, data) : const <String>[];
    final booked = ((p['commitments'] as Map?)?['bookings'] as num?) ?? 0;
    final stale = p['stale'] == true;
    final blocked = p['blocked'] as String?;
    final cannot = stale
        ? independenceMessage('class_changed_since')
        : blocked == null
        ? null
        : independenceMessage(blocked);
    Future<void> decide({required bool approve, String? note}) async {
      final ok = await _run(
        context,
        ref,
        'center_decide_class_proposal',
        {'p_proposal_id': p['id'], 'p_approve': approve, 'p_note': note},
        !approve
            ? 'Proposal declined.'
            : change
            ? 'Change applied to the class.'
            : 'Saved as a draft class. Check it, then list it.',
      );
      if (ok) onChanged();
    }

    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text('${proposalName(p)}${change ? ' (change)' : ''}'),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!change)
            Text(facts.join('\n'))
          else ...[
            Text(facts.first),
            if (changes.isEmpty)
              const Text('No difference from the class as it is.')
            else
              Text(changes.join('\n')),
            if (booked > 0)
              Text('Students hold $booked ${booked == 1 ? 'seat' : 'seats'}.'),
            if (cannot != null)
              Text(
                'Cannot be approved: $cannot',
                style: context.appText.bodyMedium.copyWith(
                  color: context.appColors.error,
                ),
              ),
          ],
        ],
      ),
      trailing: Wrap(
        children: [
          TextButton(
            onPressed: cannot == null
                ? () => unawaited(decide(approve: true))
                : null,
            child: const Text('Approve'),
          ),
          TextButton(
            onPressed: () async {
              final note = await askText(
                context,
                title: 'Decline the proposal?',
                message: 'The teacher sees your reason.',
                label: 'Reason',
                confirmLabel: 'Decline',
              );
              if (note != null && context.mounted) {
                await decide(approve: false, note: note);
              }
            },
            child: const Text('Decline'),
          ),
        ],
      ),
    );
  }
}

/// What a proposed change would alter, one "Field: old → new" line each.
List<String> proposalChanges(
  Map<String, Object?> before,
  Map<String, Object?> after,
) {
  String shown(String key, Object? v) {
    if (v == null || v == '' || (v is List && v.isEmpty)) return 'not set';
    return switch (key) {
      'price_piasters' => 'EGP ${((v as num) / 100).toStringAsFixed(2)}',
      'delivery_mode' => deliveryModeLabel('$v'),
      'price_unit' => '$v'.replaceAll('_', ' '),
      'slots' => [
        for (final s in rowsOf(v)) '${s['day']} ${s['start']} to ${s['end']}',
      ].join(', '),
      _ => '$v',
    };
  }

  String ids(Object? v) =>
      ([for (final e in v as List<Object?>? ?? const []) '$e']..sort()).join();
  const named = {
    'title': 'Title',
    'description': 'Description',
    'price_piasters': 'Price',
    'price_unit': 'Charged',
    'capacity': 'Capacity',
    'delivery_mode': 'Delivery',
    'online_platform': 'Online platform',
    'starts_on': 'Starts on',
    'ends_on': 'Ends on',
    'slots': 'Weekly times',
  };
  // Stored as ids: say only that they change.
  const ided = {
    'subject_id': 'Subject',
    'system_id': 'Education system',
    'academic_year_id': 'Academic year',
    'track_scope': 'Tracks',
  };
  String line(String key, String label) =>
      '$label: ${shown(key, before[key])} → ${shown(key, after[key])}';
  return [
    for (final e in named.entries)
      if (after.containsKey(e.key) &&
          shown(e.key, before[e.key]) != shown(e.key, after[e.key]))
        line(e.key, e.value),
    for (final e in ided.entries)
      if (after.containsKey(e.key) && '${before[e.key]}' != '${after[e.key]}')
        '${e.value} changes',
    if (after.containsKey('grade_ids') &&
        ids(before['grade_ids']) != ids(after['grade_ids']))
      'Grades change',
    if (after.containsKey('track_ids') &&
        '${before['track_scope']}' == '${after['track_scope']}' &&
        ids(before['track_ids']) != ids(after['track_ids']))
      'Tracks change',
  ];
}

/// Title, delivery mode, platform, capacity and dates of a center class.
Future<void> editClassDelivery(
  BuildContext context,
  WidgetRef ref,
  String offeringId,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final Map<String, Object?> current;
  try {
    final answer = await serverAnswer(
      ref.read(serverCallProvider),
      'center_class_details',
      {'p_offering_id': offeringId},
    );
    current = (answer['details'] as Map?)?.cast<String, Object?>() ?? {};
  } on ServerRefusal catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text(independenceMessage(e.reason))),
    );
    return;
  }
  if (!context.mounted) return;
  FormFieldSpec field(String key, String label, {int lines = 1}) =>
      FormFieldSpec(
        key,
        label,
        initial: current[key] == null ? null : '${current[key]}',
        lines: lines,
      );
  final v = await askForm(
    context,
    title: 'Delivery and description',
    message: 'All optional except the delivery mode. Dates as YYYY-MM-DD.',
    fields: [
      FormFieldSpec(
        'delivery_mode',
        'Delivery',
        initial: current['delivery_mode'] as String? ?? 'in_person',
        choices: const {
          'in_person': 'In person',
          'online': 'Online',
          'hybrid': 'Hybrid',
        },
      ),
      field('title', 'Class title'),
      field('description', 'Description', lines: 3),
      field('online_platform', 'Online platform name'),
      field('capacity', 'Capacity'),
      field('starts_on', 'Starts on'),
      field('ends_on', 'Ends on'),
    ],
  );
  if (v == null || !context.mounted) return;
  await _run(context, ref, 'center_set_class_details', {
    'p_offering_id': offeringId,
    'p_data': {
      for (final e in v.entries)
        if (e.value.trim().isNotEmpty) e.key: e.value.trim(),
    },
  }, 'Saved.');
}
