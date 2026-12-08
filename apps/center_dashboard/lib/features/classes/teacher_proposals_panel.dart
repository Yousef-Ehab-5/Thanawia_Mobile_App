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

/// Classes that teachers of this center proposed. The center decides; an
/// approved class is saved as a draft that the center lists itself.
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
    Future<void> decide({required bool approve, String? note}) async {
      final ok = await _run(
        context,
        ref,
        'center_decide_class_proposal',
        {'p_proposal_id': p['id'], 'p_approve': approve, 'p_note': note},
        approve
            ? 'Saved as a draft class. Check it, then list it.'
            : 'Proposal declined.',
      );
      if (ok) onChanged();
    }

    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        '${data['title']}${p['offering_id'] == null ? '' : ' (change)'}',
      ),
      subtitle: Text(facts.join('\n')),
      trailing: Wrap(
        children: [
          TextButton(
            onPressed: () => unawaited(decide(approve: true)),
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
