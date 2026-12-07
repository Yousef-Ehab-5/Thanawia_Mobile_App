import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';

import 'package:thanawia_center_dashboard/data/center_management_repository.dart';
import 'package:thanawia_center_dashboard/features/setup/setup_notifier.dart';
import 'package:thanawia_dashboard_kit/page_body.dart';

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _day(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// Where a year's registration stands on [today], in words (Phase 7C).
String policyStatus(RegistrationPolicyRow? p, DateTime today) {
  if (p == null) return 'Not set up: students cannot apply for this year yet.';
  if (!p.enabled) return 'Not accepting applications.';
  if (today.isBefore(p.opensOn)) {
    return 'Applications open on ${_day(p.opensOn)}.';
  }
  if (today.isAfter(p.closesOn)) {
    return 'Applications closed on ${_day(p.closesOn)}.';
  }
  return 'Accepting applications until ${_day(p.closesOn)}.';
}

/// The academic years a center plans: the one containing [today] and the next
/// one, the current year first whatever order they were read in. Never a year
/// that has ended, and a year Thanawia turned off only while the center already
/// has a policy for it.
List<AcademicYearRow> plannedYears(CenterSetup setup, DateTime today) => ([
  for (final y in setup.years)
    if (!y.endsOn.isBefore(today) &&
        (y.active || setup.policies.any((p) => p.yearId == y.id)))
      y,
]..sort((a, b) => a.startsOn.compareTo(b.startsOn))).take(2).toList();

/// The annual registration policy of the center, at the top of the
/// Registrations page: what students need, when they can apply, and what a
/// change does to existing registrations and bookings. Owners change it;
/// staff read it. The server validates every value again.
class RegistrationPolicySection extends ConsumerWidget {
  const RegistrationPolicySection({
    required this.centerId,
    required this.canEdit,
    super.key,
  });

  final String centerId;
  final bool canEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final setup = ref.watch(centerSetupProvider(centerId));
    final cairo = ref.read(clockProvider).today();
    final today = DateTime(cairo.year, cairo.month, cairo.day);
    return switch (setup) {
      AsyncData(:final value) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final year in plannedYears(value, today)) ...[
            _PolicyCard(
              centerId: centerId,
              setup: value,
              year: year,
              today: today,
              canEdit: canEdit,
            ),
            const SizedBox(height: AppSpacing.s12),
          ],
        ],
      ),
      AsyncError() => Text(
        'The registration policy could not be loaded.',
        style: context.appText.bodyMedium,
      ),
      _ => const SizedBox.shrink(),
    };
  }
}

class _PolicyCard extends ConsumerWidget {
  const _PolicyCard({
    required this.centerId,
    required this.setup,
    required this.year,
    required this.today,
    required this.canEdit,
  });

  final String centerId;
  final CenterSetup setup;
  final AcademicYearRow year;
  final DateTime today;
  final bool canEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = setup.policyFor(year.id);
    final listed = [
      for (final c in setup.classes)
        if (c.status == 'published') c,
    ];
    final needing = listed.where((c) => c.requiresRegistration).length;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Annual registration · ${year.label}',
            style: context.appText.titleMedium,
          ),
          const SizedBox(height: AppSpacing.s4),
          Text(policyStatus(p, today), style: context.appText.bodyMedium),
          const SizedBox(height: AppSpacing.s12),
          Wrap(
            spacing: AppSpacing.s24,
            runSpacing: AppSpacing.s8,
            children: [
              if (p != null) ...[
                LabeledValue(
                  'Application window',
                  '${_day(p.opensOn)} – ${_day(p.closesOn)}',
                ),
                LabeledValue(
                  'Registration fee',
                  p.feePiasters == null
                      ? 'None'
                      : 'EGP ${p.feePiasters! ~/ 100}, paid at the center',
                ),
                LabeledValue(
                  'Applications per student',
                  '${p.submissionLimit} (you can grant more)',
                ),
                LabeledValue('Booking requests held', '${p.holdHours} hours'),
                LabeledValue(
                  'Cancel in the app until',
                  '${p.cancelNoticeHours} hours before the period starts',
                ),
              ],
              LabeledValue(
                'Classes that need it',
                '$needing of ${listed.length} listed classes',
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            'Students provide their name, grade and area, and a guardian\'s '
            'name and mobile. Their own mobile, school and a note are '
            'optional.',
            style: context.appText.caption,
          ),
          const SizedBox(height: AppSpacing.s12),
          if (canEdit)
            AppSecondaryButton(
              label: p == null ? 'Set up registration' : 'Change',
              onPressed: () => unawaited(_edit(context, ref, p)),
            )
          else
            Text(
              'Only a center owner changes the registration policy.',
              style: context.appText.caption,
            ),
        ],
      ),
    );
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    RegistrationPolicyRow? existing,
  ) async {
    final form = await showDialog<RegistrationPolicyRow>(
      context: context,
      builder: (_) =>
          PolicyDialog(year: year, today: today, existing: existing),
    );
    if (form == null || !context.mounted) return;
    final result = await ref
        .read(centerSetupProvider(centerId).notifier)
        .run(
          (repo) => repo.savePolicy(
            centerId: centerId,
            yearId: year.id,
            enabled: form.enabled,
            opensOn: form.opensOn,
            closesOn: form.closesOn,
            feePiasters: form.feePiasters,
            submissionLimit: form.submissionLimit,
            holdHours: form.holdHours,
            cancelNoticeHours: form.cancelNoticeHours,
          ),
        );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok ? 'Registration policy saved.' : result.message,
        ),
      ),
    );
  }
}

/// Checks a policy form like the server does; null when it is valid.
String? policyProblem({
  required DateTime opensOn,
  required DateTime closesOn,
  required String fee,
  required String limit,
  required String hold,
  required String notice,
}) {
  if (closesOn.isBefore(opensOn)) {
    return 'The window must close on or after the day it opens.';
  }
  final f = fee.trim();
  if (f.isNotEmpty) {
    final v = int.tryParse(f);
    if (v == null || v < 0 || v > 1000000) {
      return 'Write the fee in whole pounds, or leave it empty for no fee.';
    }
  }
  final l = int.tryParse(limit.trim());
  if (l == null || l < 1 || l > 10) {
    return 'Applications per student: from 1 to 10.';
  }
  final h = int.tryParse(hold.trim());
  if (h == null || h < 12 || h > 72) {
    return 'Hold booking requests from 12 to 72 hours.';
  }
  final n = int.tryParse(notice.trim());
  if (n == null || n < 24 || n > 336) {
    return 'Cancellation notice: from 24 to 336 hours.';
  }
  return null;
}

class PolicyDialog extends StatefulWidget {
  const PolicyDialog({
    required this.year,
    required this.today,
    this.existing,
    super.key,
  });

  final AcademicYearRow year;
  final DateTime today;
  final RegistrationPolicyRow? existing;

  @override
  State<PolicyDialog> createState() => _PolicyDialogState();
}

class _PolicyDialogState extends State<PolicyDialog> {
  late bool enabled = widget.existing?.enabled ?? true;
  late DateTime opens =
      widget.existing?.opensOn ??
      (widget.today.isAfter(widget.year.startsOn)
          ? widget.today
          : widget.year.startsOn);
  late DateTime closes =
      widget.existing?.closesOn ?? opens.add(const Duration(days: 30));
  late final fee = TextEditingController(
    text: widget.existing?.feePiasters == null
        ? ''
        : '${widget.existing!.feePiasters! ~/ 100}',
  );
  late final limit = TextEditingController(
    text: '${widget.existing?.submissionLimit ?? 3}',
  );
  late final hold = TextEditingController(
    text: '${widget.existing?.holdHours ?? 48}',
  );
  late final notice = TextEditingController(
    text: '${widget.existing?.cancelNoticeHours ?? 24}',
  );
  String? error;

  @override
  void dispose() {
    fee.dispose();
    limit.dispose();
    hold.dispose();
    notice.dispose();
    super.dispose();
  }

  Future<void> _pick(bool opening) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: opening ? opens : closes,
      firstDate: widget.today.subtract(const Duration(days: 365)),
      lastDate: widget.year.endsOn,
    );
    if (picked == null || !mounted) return;
    setState(() => opening ? opens = picked : closes = picked);
  }

  void _save() {
    final problem = policyProblem(
      opensOn: opens,
      closesOn: closes,
      fee: fee.text,
      limit: limit.text,
      hold: hold.text,
      notice: notice.text,
    );
    if (problem != null) {
      setState(() => error = problem);
      return;
    }
    final f = fee.text.trim();
    Navigator.of(context).pop(
      RegistrationPolicyRow(
        yearId: widget.year.id,
        enabled: enabled,
        opensOn: opens,
        closesOn: closes,
        feePiasters: f.isEmpty ? null : int.parse(f) * 100,
        submissionLimit: int.parse(limit.text.trim()),
        holdHours: int.parse(hold.text.trim()),
        cancelNoticeHours: int.parse(notice.text.trim()),
      ),
    );
  }

  Widget _number(TextEditingController c, String label, String helper) =>
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.s12),
        child: TextField(
          controller: c,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: label,
            helperText: helper,
            border: const OutlineInputBorder(),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Annual registration · ${widget.year.label}'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Accept applications'),
                subtitle: const Text(
                  'Off: students cannot send new applications for this year.',
                ),
                value: enabled,
                onChanged: (v) => setState(() => enabled = v),
              ),
              Wrap(
                spacing: AppSpacing.s12,
                runSpacing: AppSpacing.s8,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.event_outlined),
                    label: Text('Opens ${_day(opens)}'),
                    onPressed: () => unawaited(_pick(true)),
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.event_busy_outlined),
                    label: Text('Closes ${_day(closes)}'),
                    onPressed: () => unawaited(_pick(false)),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s16),
              _number(
                fee,
                'Registration fee (EGP)',
                'Empty for no fee. Paid at the center; the app takes no money.',
              ),
              _number(
                limit,
                'Applications per student',
                'From 1 to 10. You can grant one more on request.',
              ),
              _number(
                hold,
                'Hold booking requests (hours)',
                'From 12 to 72. A request you have not decided by then expires.',
              ),
              _number(
                notice,
                'Cancellation notice (hours)',
                'From 24 to 336. Students cancel in the app until this long '
                    'before a period starts.',
              ),
              Text('What a change does', style: context.appText.labelLarge),
              const SizedBox(height: AppSpacing.s4),
              Text(
                '• Turning applications off, or a shorter window, stops new '
                'applications only. Confirmed registrations and bookings stay '
                'valid, and waiting applications can still be decided.\n'
                '• A new fee applies to new applications; sent ones keep their '
                'fee.\n'
                '• The hold applies to new booking requests.\n'
                '• The cancellation notice applies to every booking from now '
                'on, including confirmed ones.',
                style: context.appText.bodyMedium,
              ),
              if (error != null) ...[
                const SizedBox(height: AppSpacing.s12),
                Text(
                  error!,
                  style: context.appText.bodyMedium.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save policy')),
      ],
    );
  }
}
