import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia_dashboard_kit/field_dialog.dart';
import 'package:thanawia_dashboard_kit/independence_words.dart';
import 'package:thanawia_dashboard_kit/server_calls.dart';
import 'package:thanawia_teacher_dashboard/features/classes/class_form.dart';
import 'package:thanawia_teacher_dashboard/features/sync/teacher_state.dart';

/// Runs a change, says what happened and reloads the classes.
Future<bool> _run(
  BuildContext context,
  WidgetRef ref,
  String function,
  Map<String, Object?> params,
  String done,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final sync = ref.read(teacherSyncProvider.notifier);
  final refusal = await runServer(ref, function, params);
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        refusal == null ? done : independenceMessage(refusal.reason),
      ),
    ),
  );
  if (refusal == null) unawaited(Future(sync.refresh));
  return refusal == null;
}

Future<Map<String, Object?>?> _ask(
  BuildContext context,
  WidgetRef ref,
  String function,
  Map<String, Object?> params,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    return await serverAnswer(ref.read(serverCallProvider), function, params);
  } on ServerRefusal catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text(independenceMessage(e.reason))),
    );
    return null;
  }
}

/// A new independent class, an edit of one, or a proposal to a center. With
/// [changing], the proposal is a change to that center class.
Future<void> _openForm(
  BuildContext context,
  WidgetRef ref,
  String teacherId,
  Map<String, Object?> extras, {
  Map<String, Object?>? existing,
  bool proposal = false,
  String? changing,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final sync = ref.read(teacherSyncProvider.notifier);
  final catalog = await _ask(context, ref, 'class_catalog', const {});
  if (catalog == null || !context.mounted) return;
  final saved = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => ClassFormDialog(
      options: ClassFormOptions.fromJson(catalog, extras),
      proposal: proposal,
      changing: changing != null,
      initial: existing ?? const {},
      save: (data, branchId) => proposal
          ? runServer(ref, 'teacher_propose_class', {
              'p_teacher_id': teacherId,
              'p_branch_id': branchId,
              'p_offering_id': changing,
              'p_data': data,
            })
          : runServer(ref, 'teacher_save_class', {
              'p_teacher_id': teacherId,
              'p_offering_id': existing?['offering_id'],
              'p_data': data,
            }),
    ),
  );
  if (saved != true) return;
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        proposal ? 'Sent to the center.' : 'Saved. Submit it for review.',
      ),
    ),
  );
  sync.refresh();
}

/// Asks the center to change one of the teacher's classes there. The form
/// starts from the class as it is now; nothing changes until the center agrees.
Future<void> proposeClassChange(
  BuildContext context,
  WidgetRef ref,
  String offeringId,
) async {
  final teacherId = ref.read(selectedTeacherProvider)?.teacherId;
  if (teacherId == null) return;
  final now = await _ask(context, ref, 'teacher_class_for_change', {
    'p_offering_id': offeringId,
  });
  if (now == null || !context.mounted) return;
  final extras = await _ask(context, ref, 'teacher_class_extras', {
    'p_teacher_id': teacherId,
  });
  if (extras == null || !context.mounted) return;
  final booked = ((now['commitments'] as Map?)?['bookings'] as num?) ?? 0;
  const bookedNote =
      'Students hold seats in this class. The center cannot change the '
      'branch, classification, delivery or weekly times they booked, and '
      'cannot cut booked lectures or seats.';
  const pendingNote =
      'A change is already waiting. Once one is applied, the others are out '
      'of date.';
  if (booked > 0 || now['pending'] == true) {
    final goOn = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Before you propose a change'),
        content: Text(
          [
            if (booked > 0) bookedNote,
            if (now['pending'] == true) pendingNote,
          ].join('\n\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (goOn != true || !context.mounted) return;
  }
  await _openForm(
    context,
    ref,
    teacherId,
    extras,
    existing: (now['data']! as Map).cast<String, Object?>(),
    proposal: true,
    changing: offeringId,
  );
}

/// The teacher's own classes: create, edit, submit and run independent ones,
/// and propose classes to the centers they teach at.
class IndependentClassesPanel extends ConsumerWidget {
  const IndependentClassesPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final teacherId = ref.watch(selectedTeacherProvider)?.teacherId;
    if (teacherId == null) return const SizedBox.shrink();
    return ServerPanel(
      query: ServerQuery('teacher_class_extras', {'p_teacher_id': teacherId}),
      message: independenceMessage,
      builder: (context, extras) {
        final problem = extras['independence_problem'] as String?;
        final own = [
          for (final c in rowsOf(extras['classes']))
            if (c['hosting'] != 'center') c,
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: AppSpacing.s8,
              runSpacing: AppSpacing.s8,
              children: [
                FilledButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('New independent class'),
                  onPressed: problem == null
                      ? () => unawaited(
                          _openForm(context, ref, teacherId, extras),
                        )
                      : null,
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.send_outlined),
                  label: const Text('Propose a center class'),
                  onPressed: rowsOf(extras['branches']).isEmpty
                      ? null
                      : () => unawaited(
                          _openForm(
                            context,
                            ref,
                            teacherId,
                            extras,
                            proposal: true,
                          ),
                        ),
                ),
              ],
            ),
            if (problem != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.s8),
                child: Text(
                  'Independent classes are not available: '
                  '${independenceMessage(problem)}',
                  style: context.appText.bodyMedium,
                ),
              ),
            for (final c in own) ...[
              const SizedBox(height: AppSpacing.s12),
              _card(context, ref, teacherId, extras, c),
            ],
            _Requests(teacherId: teacherId),
            _Proposals(teacherId: teacherId),
            const SizedBox(height: AppSpacing.s24),
          ],
        );
      },
    );
  }

  Widget _card(
    BuildContext context,
    WidgetRef ref,
    String teacherId,
    Map<String, Object?> extras,
    Map<String, Object?> c,
  ) {
    final id = c['offering_id']! as String;
    final review = c['review_status'] as String?;
    final listed = c['status'] == 'published';
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${c['title'] ?? 'Class'}',
                style: context.appText.titleMedium,
              ),
              AppStatusBadge(
                label: hostingLabel(c['hosting'] as String?),
                tone: AppBadgeTone.info,
              ),
              AppStatusBadge(
                label: deliveryModeLabel(c['delivery_mode'] as String?),
                tone: AppBadgeTone.neutral,
              ),
              AppStatusBadge(
                label: listed
                    ? 'Listed'
                    : review == 'approved'
                    ? 'Approved, not listed'
                    : reviewStatusLabel(review),
                tone: listed ? AppBadgeTone.success : AppBadgeTone.warning,
              ),
            ],
          ),
          if (c['review_note'] != null)
            Text(
              'Note from Thanawia: ${c['review_note']}',
              style: context.appText.bodyMedium,
            ),
          const SizedBox(height: AppSpacing.s8),
          Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s4,
            children: [
              TextButton(
                onPressed: () => unawaited(
                  _openForm(context, ref, teacherId, extras, existing: c),
                ),
                child: const Text('Edit'),
              ),
              if (review == 'draft' || review == 'changes_requested')
                TextButton(
                  onPressed: () => unawaited(
                    _run(context, ref, 'teacher_submit_class', {
                      'p_offering_id': id,
                    }, 'Sent for review.'),
                  ),
                  child: const Text('Submit for review'),
                ),
              if (review == 'approved')
                TextButton(
                  onPressed: () => unawaited(
                    _run(
                      context,
                      ref,
                      'teacher_set_class_listed',
                      {'p_offering_id': id, 'p_listed': !listed},
                      listed ? 'Taken off the list.' : 'Listed.',
                    ),
                  ),
                  child: Text(listed ? 'Unlist' : 'List again'),
                ),
              TextButton(
                onPressed: () => unawaited(
                  showDialog<void>(
                    context: context,
                    builder: (_) => _BookingDialog(
                      offeringId: id,
                      enabled: c['bookings_enabled'] == true,
                    ),
                  ),
                ),
                child: const Text('Booking'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The teacher's side of booking for one independent class.
class _BookingDialog extends ConsumerStatefulWidget {
  const _BookingDialog({required this.offeringId, required this.enabled});

  final String offeringId;
  final bool enabled;

  @override
  ConsumerState<_BookingDialog> createState() => _BookingDialogState();
}

class _BookingDialogState extends ConsumerState<_BookingDialog> {
  late bool _enabled = widget.enabled;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Booking'),
    content: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: ServerPanel(
          query: ServerQuery('class_booking_status', {
            'p_offering_id': widget.offeringId,
          }),
          message: independenceMessage,
          builder: (context, data) {
            final blocks = [
              for (final r in data['block_reasons'] as List<Object?>? ?? [])
                bookingBlockLabel(r! as String),
            ];
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  blocks.isEmpty
                      ? 'This class can take booking requests.'
                      : 'No booking request is accepted yet:\n'
                            '• ${blocks.join('\n• ')}',
                ),
                const SizedBox(height: AppSpacing.s8),
                const Text(
                  'Only Thanawia opens booking for a class. Students pay you '
                  'directly; Thanawia takes no payment. Online classes have '
                  'no QR check-in.',
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Take requests when Thanawia allows it'),
                  value: _enabled,
                  onChanged: (on) async {
                    final ok = await _run(
                      context,
                      ref,
                      'teacher_set_booking_enabled',
                      {'p_offering_id': widget.offeringId, 'p_enabled': on},
                      'Saved.',
                    );
                    if (ok && mounted) setState(() => _enabled = on);
                  },
                ),
                _Periods(
                  offeringId: widget.offeringId,
                  onEdit: (period) => unawaited(_editPeriod(period)),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.date_range_outlined),
                  label: const Text('Add a booking period'),
                  onPressed: () => unawaited(_editPeriod(null)),
                ),
              ],
            );
          },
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

  /// Adds a period, or changes [period]. A price someone agreed to and dates
  /// someone booked are not offered for editing (the server refuses them too).
  Future<void> _editPeriod(Map<String, Object?>? period) async {
    final priceLocked = period?['price_locked'] == true;
    final datesLocked = period?['dates_locked'] == true;
    String? held(String key) => period == null ? null : '${period[key]}';
    const rules =
        'Dates as YYYY-MM-DD. Lectures follow the weekly times. Seats cannot '
        'exceed the class capacity.';
    final v = await askForm(
      context,
      title: period == null ? 'Add a booking period' : 'Edit the period',
      message: [
        rules,
        if (datesLocked)
          'The dates cannot change: the period has bookings or lecture history.',
        if (priceLocked)
          'The price cannot change: a student holds a seat or has paid.',
      ].join('\n'),
      fields: [
        FormFieldSpec(
          'label',
          'Name, for example First term',
          initial: held('label'),
        ),
        if (!datesLocked) ...[
          FormFieldSpec('starts', 'Starts on', initial: held('starts_on')),
          FormFieldSpec('ends', 'Ends on', initial: held('ends_on')),
        ],
        FormFieldSpec(
          'opens',
          'Requests accepted from',
          initial: held('opens_on'),
        ),
        if (!priceLocked)
          FormFieldSpec(
            'price',
            'Price (EGP)',
            initial: period == null
                ? null
                : '${(period['price_piasters']! as num) / 100}',
          ),
        FormFieldSpec('quota', 'Seats', initial: held('quota')),
        if (period != null)
          FormFieldSpec(
            'open',
            'New requests',
            initial: period['bookings_open'] == true ? 'yes' : 'no',
            choices: const {'yes': 'Accepted', 'no': 'Stopped'},
          ),
      ],
    );
    if (v == null || !mounted) return;
    String? date(String key, String stored) {
      final typed = v[key]?.trim();
      if (typed == null) return held(stored);
      return DateTime.tryParse(typed) == null ? null : typed;
    }

    final typedPrice = double.tryParse(v['price']?.trim() ?? '');
    await _run(
      context,
      ref,
      'teacher_save_period',
      {
        'p_offering_id': widget.offeringId,
        'p_period_id': period?['id'],
        'p_label': v['label'],
        'p_starts_on': date('starts', 'starts_on'),
        'p_ends_on': date('ends', 'ends_on'),
        'p_opens_on': date('opens', 'opens_on'),
        'p_price_piasters': priceLocked
            ? (period!['price_piasters']! as num).toInt()
            : typedPrice == null
            ? null
            : (typedPrice * 100).round(),
        'p_quota': int.tryParse(v['quota']!.trim()),
        'p_bookings_open': v['open'] != 'no',
      },
      period == null ? 'Period added.' : 'Period saved.',
    );
    if (mounted) {
      ref.invalidate(
        serverDataProvider(
          ServerQuery('teacher_class_periods', {
            'p_offering_id': widget.offeringId,
          }),
        ),
      );
    }
  }
}

/// The class's booking periods with the seats already given.
class _Periods extends ConsumerWidget {
  const _Periods({required this.offeringId, required this.onEdit});

  final String offeringId;
  final ValueChanged<Map<String, Object?>> onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref
        .watch(
          serverDataProvider(
            ServerQuery('teacher_class_periods', {'p_offering_id': offeringId}),
          ),
        )
        .value;
    return Column(
      children: [
        for (final p in rowsOf(data?['periods']))
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${p['label']} · ${p['starts_on']} to ${p['ends_on']}'),
            subtitle: Text(
              'EGP ${((p['price_piasters']! as num) / 100).toStringAsFixed(2)}'
              ' · ${p['used']} of ${p['quota']} seats taken'
              '${p['bookings_open'] == true ? '' : ' · new requests stopped'}',
            ),
            trailing: TextButton(
              onPressed: () => onEdit(p),
              child: const Text('Edit period'),
            ),
          ),
      ],
    );
  }
}

class _Requests extends ConsumerWidget {
  const _Requests({required this.teacherId});

  final String teacherId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref
        .watch(
          serverDataProvider(
            ServerQuery('teacher_booking_requests', {
              'p_teacher_id': teacherId,
            }),
          ),
        )
        .value;
    final requests = rowsOf(data?['requests']);
    if (requests.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.s24),
        Text(
          'Booking requests for your independent classes',
          style: context.appText.titleMedium,
        ),
        for (final r in requests)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${r['student'] ?? 'Student'} · ${r['title']}'),
            subtitle: Text(
              '${r['grade'] ?? ''} · ${r['period']} · ${r['status']}',
            ),
            trailing: r['status'] == 'pending'
                ? Wrap(
                    children: [
                      TextButton(
                        onPressed: () => unawaited(
                          _run(
                            context,
                            ref,
                            'teacher_decide_booking',
                            {
                              'p_booking_id': r['booking_id'],
                              'p_confirm': true,
                              'p_reason': null,
                            },
                            'Booking confirmed.',
                          ),
                        ),
                        child: const Text('Confirm'),
                      ),
                      TextButton(
                        onPressed: () async {
                          final reason = await askText(
                            context,
                            title: 'Reject the request?',
                            message: 'The student sees your reason.',
                            label: 'Reason',
                            confirmLabel: 'Reject',
                          );
                          if (reason == null || !context.mounted) return;
                          await _run(
                            context,
                            ref,
                            'teacher_decide_booking',
                            {
                              'p_booking_id': r['booking_id'],
                              'p_confirm': false,
                              'p_reason': reason,
                            },
                            'Request rejected.',
                          );
                        },
                        child: const Text('Reject'),
                      ),
                    ],
                  )
                : null,
          ),
      ],
    );
  }
}

class _Proposals extends ConsumerWidget {
  const _Proposals({required this.teacherId});

  final String teacherId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref
        .watch(
          serverDataProvider(
            ServerQuery('teacher_class_proposals', {'p_teacher_id': teacherId}),
          ),
        )
        .value;
    final proposals = rowsOf(data?['proposals']);
    if (proposals.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.s24),
        Text('Proposals to centers', style: context.appText.titleMedium),
        for (final p in proposals)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              '${p['offering_id'] != null && p['status'] == 'pending' ? 'Change: ' : ''}'
              '${(p['data'] as Map?)?['title']} · ${p['center']}, ${p['branch']}',
            ),
            subtitle: Text(
              '${p['status']}${p['note'] == null ? '' : ': ${p['note']}'}',
            ),
            trailing: p['status'] == 'pending'
                ? TextButton(
                    onPressed: () => unawaited(
                      _run(
                        context,
                        ref,
                        'teacher_withdraw_proposal',
                        {'p_proposal_id': p['id']},
                        'Proposal withdrawn.',
                      ),
                    ),
                    child: const Text('Withdraw'),
                  )
                : null,
          ),
      ],
    );
  }
}
