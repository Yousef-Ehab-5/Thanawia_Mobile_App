import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/proto_format.dart';

import 'package:thanawia_center_dashboard/features/console/center_view.dart';
import 'package:thanawia_center_dashboard/features/console/console_notifier.dart';
import 'package:thanawia_center_dashboard/features/registrations/registration_policy.dart';
import 'package:thanawia_center_dashboard/ui/history_button.dart';
import 'package:thanawia_center_dashboard/ui/reason_dialog.dart';
import 'package:thanawia_center_dashboard/ui/status_badges.dart';
import 'package:thanawia_dashboard_kit/dashboard_router.dart';
import 'package:thanawia_dashboard_kit/page_body.dart';

final registrationFilterProvider =
    NotifierProvider<RegistrationFilter, RegistrationStatus?>(
      RegistrationFilter.new,
    );

class RegistrationFilter extends Notifier<RegistrationStatus?> {
  @override
  RegistrationStatus? build() {
    ref.listen(dashboardLocationProvider, (_, next) {
      if (next.section == 'registrations') {
        state = _statusOf(next.params['filter']);
      }
    });
    final location = ref.read(dashboardLocationProvider);
    return location.section == 'registrations'
        ? _statusOf(location.params['filter'])
        : RegistrationStatus.pending;
  }

  static RegistrationStatus? _statusOf(String? name) => name == 'all'
      ? null
      : RegistrationStatus.values.asNameMap()[name] ??
            RegistrationStatus.pending;

  /// The address value of the status shown now.
  String get param => state?.name ?? 'all';

  void show(RegistrationStatus? status) {
    state = status;
    ref.read(dashboardLocationProvider.notifier).change({'filter': param});
  }
}

/// Annual registrations at the center (R3, R6): confirm, ask for a correction
/// or reject, always on the version the staff member is looking at (the
/// server refuses a decision on an older version).
class RegistrationsPage extends ConsumerWidget {
  const RegistrationsPage({
    required this.view,
    required this.centerId,
    this.canEdit = false,
    super.key,
  });

  final CenterView view;
  final String centerId;

  /// Owners change the annual registration policy; staff read it.
  final bool canEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(registrationFilterProvider);
    final shown = view.registrationsIn(status);
    return PageBody(
      children: [
        RegistrationPolicySection(centerId: centerId, canEdit: canEdit),
        const SizedBox(height: AppSpacing.s8),
        StatusFilter<RegistrationStatus>(
          options: [
            for (final (s, label) in const [
              (RegistrationStatus.pending, 'Pending'),
              (RegistrationStatus.confirmed, 'Confirmed'),
              (RegistrationStatus.rejected, 'Rejected'),
              (RegistrationStatus.canceled, 'Canceled'),
            ])
              FilterOption(s, label, view.countRegistrations(s)),
            FilterOption(null, 'All', view.registrations.length),
          ],
          selected: status,
          onSelected: ref.read(registrationFilterProvider.notifier).show,
        ),
        const SizedBox(height: AppSpacing.s16),
        if (shown.isEmpty)
          AppStateView(
            icon: Icons.inbox_outlined,
            title: status == RegistrationStatus.pending
                ? 'No registrations waiting'
                : 'No registrations here',
            message: status == RegistrationStatus.pending
                ? 'Registrations students send from the Thanawia app appear '
                      'here.'
                : 'Try another status.',
          )
        else
          for (final r in shown) ...[
            RegistrationCard(registration: r),
            const SizedBox(height: AppSpacing.s12),
          ],
      ],
    );
  }
}

class RegistrationCard extends ConsumerWidget {
  const RegistrationCard({required this.registration, super.key});

  final Registration registration;

  Future<void> _run(
    BuildContext context,
    Future<({bool ok, String message})> Function() action,
    String done,
  ) async {
    final result = await action();
    if (context.mounted) {
      showDecisionMessage(
        context,
        ok: result.ok,
        message: result.ok ? done : result.message,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(consoleProvider);
    final notifier = ref.read(consoleProvider.notifier);
    final r = registration;
    final f = r.form;
    final busy = notifier.busy.contains(r.id.value);
    final pending = r.status == RegistrationStatus.pending;
    final canDecide = pending && !r.correctionRequested;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.s12,
            runSpacing: AppSpacing.s4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(f.studentName, style: context.appText.titleMedium),
              RegistrationStatusBadge(r),
            ],
          ),
          const SizedBox(height: AppSpacing.s12),
          Wrap(
            spacing: AppSpacing.s24,
            runSpacing: AppSpacing.s8,
            children: [
              LabeledValue('Guardian', f.guardianName),
              LabeledValue('Guardian mobile', f.guardianPhone),
              if ((f.studentPhone ?? '').isNotEmpty)
                LabeledValue('Student mobile', f.studentPhone!),
              if ((f.school ?? '').isNotEmpty)
                LabeledValue('School', f.school!),
              LabeledValue('Sent', fmtInstant(r.submittedAt)),
              LabeledValue('Version', '${r.versionNumber}'),
              if (r.feeAmount != null)
                LabeledValue('Fee', '${r.feeAmount} at the center'),
            ],
          ),
          if ((f.note ?? '').isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s8),
            LabeledValue('Note from the student', f.note!),
          ],
          if (r.correctionRequested && r.correctionMessage != null) ...[
            const SizedBox(height: AppSpacing.s8),
            LabeledValue('Correction asked', r.correctionMessage!),
          ],
          if (canDecide) ...[
            const SizedBox(height: AppSpacing.s16),
            Wrap(
              spacing: AppSpacing.s12,
              runSpacing: AppSpacing.s8,
              children: [
                AppPrimaryButton(
                  label: 'Confirm',
                  icon: Icons.check,
                  loading: busy,
                  onPressed: busy
                      ? null
                      : () => unawaited(
                          _run(context, () async {
                            final s = await notifier.confirmRegistration(r.id);
                            return (ok: s.ok, message: s.message);
                          }, 'Registration confirmed.'),
                        ),
                ),
                AppSecondaryButton(
                  label: 'Ask for correction',
                  onPressed: busy
                      ? null
                      : () => unawaited(() async {
                          final message = await showReasonDialog(
                            context: context,
                            title: 'Ask for a correction',
                            explanation:
                                'The student sees your message and can fix the '
                                'form, then send it again.',
                            fieldLabel: 'What should be corrected?',
                            confirmLabel: 'Send',
                            destructive: false,
                          );
                          if (message == null || !context.mounted) return;
                          await _run(context, () async {
                            final s = await notifier.returnForCorrection(
                              r.id,
                              message,
                            );
                            return (ok: s.ok, message: s.message);
                          }, 'Sent back for correction.');
                        }()),
                ),
                AppSecondaryButton(
                  label: 'Reject',
                  onPressed: busy
                      ? null
                      : () => unawaited(() async {
                          final reason = await showReasonDialog(
                            context: context,
                            title: 'Reject this registration?',
                            explanation:
                                'The student sees your reason. Their pending '
                                'booking requests at this center are rejected '
                                'with it.',
                            fieldLabel: 'Reason for the student',
                            confirmLabel: 'Reject registration',
                          );
                          if (reason == null || !context.mounted) return;
                          await _run(context, () async {
                            final s = await notifier.rejectRegistration(
                              r.id,
                              reason,
                            );
                            return (ok: s.ok, message: s.message);
                          }, 'Registration rejected.');
                        }()),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.s8),
          HistoryButton(
            entity: 'registration',
            id: r.id.value,
            subject: f.studentName,
          ),
        ],
      ),
    );
  }
}
