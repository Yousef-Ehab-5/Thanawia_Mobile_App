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

  Future<void> _openForm(
    BuildContext context,
    WidgetRef ref,
    String teacherId,
    Map<String, Object?> extras, {
    Map<String, Object?>? existing,
    bool proposal = false,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final sync = ref.read(teacherSyncProvider.notifier);
    final Map<String, Object?> catalog;
    try {
      catalog = await serverAnswer(
        ref.read(serverCallProvider),
        'class_catalog',
        const {},
      );
    } on ServerRefusal catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(independenceMessage(e.reason))),
      );
      return;
    }
    if (!context.mounted) return;
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ClassFormDialog(
        options: ClassFormOptions.fromJson(catalog, extras),
        proposal: proposal,
        initial: existing ?? const {},
        save: (data, branchId) => proposal
            ? runServer(ref, 'teacher_propose_class', {
                'p_teacher_id': teacherId,
                'p_branch_id': branchId,
                'p_offering_id': null,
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
                OutlinedButton.icon(
                  icon: const Icon(Icons.date_range_outlined),
                  label: const Text('Add a booking period'),
                  onPressed: () => unawaited(_addPeriod()),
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

  Future<void> _addPeriod() async {
    final v = await askForm(
      context,
      title: 'Add a booking period',
      message:
          'Dates as YYYY-MM-DD. Lectures follow the weekly times. Seats cannot '
          'exceed the class capacity.',
      fields: const [
        FormFieldSpec('label', 'Name, for example First term'),
        FormFieldSpec('starts', 'Starts on'),
        FormFieldSpec('ends', 'Ends on'),
        FormFieldSpec('opens', 'Requests accepted from'),
        FormFieldSpec('price', 'Price (EGP)'),
        FormFieldSpec('quota', 'Seats'),
      ],
    );
    if (v == null || !mounted) return;
    String? date(String key) =>
        DateTime.tryParse(v[key]!.trim()) == null ? null : v[key]!.trim();
    final price = double.tryParse(v['price']!.trim());
    await _run(context, ref, 'teacher_save_period', {
      'p_offering_id': widget.offeringId,
      'p_period_id': null,
      'p_label': v['label'],
      'p_starts_on': date('starts'),
      'p_ends_on': date('ends'),
      'p_opens_on': date('opens'),
      'p_price_piasters': price == null ? null : (price * 100).round(),
      'p_quota': int.tryParse(v['quota']!.trim()),
      'p_bookings_open': true,
    }, 'Period added.');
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
