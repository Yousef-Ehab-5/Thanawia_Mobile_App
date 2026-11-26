import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:thanawia/core/calendar_math.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/data/registration/registration_repository.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/display/booking_notices.dart';
import 'package:thanawia/display/proto_format.dart';

/// What the card knows: the center's settings and the student's standing.
sealed class CenterRegistrationState {
  const CenterRegistrationState();
}

final class CenterRegistrationLoading extends CenterRegistrationState {
  const CenterRegistrationLoading();
}

final class CenterRegistrationUnavailable extends CenterRegistrationState {
  const CenterRegistrationUnavailable({required this.failed});

  /// `true` when loading failed (Retry); `false` when this center takes no
  /// registrations in the app.
  final bool failed;
}

final class CenterRegistrationLoaded extends CenterRegistrationState {
  const CenterRegistrationLoaded(this.overview, {required this.windowOpen});

  final RegistrationOverview overview;
  final bool windowOpen;
}

final centerRegistrationProvider = NotifierProvider.autoDispose
    .family<CenterRegistrationNotifier, CenterRegistrationState, CenterId>(
      CenterRegistrationNotifier.new,
    );

class CenterRegistrationNotifier extends Notifier<CenterRegistrationState> {
  CenterRegistrationNotifier(this.centerId);

  final CenterId centerId;

  @override
  CenterRegistrationState build() {
    ref.watch(dataRevisionProvider);
    unawaited(_load());
    return const CenterRegistrationLoading();
  }

  Future<void> retry() async {
    state = const CenterRegistrationLoading();
    await _load();
  }

  Future<void> _load() async {
    final result = await ref
        .read(registrationRepositoryProvider)
        .overview(centerId);
    if (!ref.mounted) return;
    switch (result) {
      case Err(:final failure):
        state = CenterRegistrationUnavailable(
          failed: failure is! NotFoundFailure,
        );
      case Ok(:final value):
        final today = ref.read(clockProvider).today();
        final p = value.policy;
        state = CenterRegistrationLoaded(
          value,
          windowOpen:
              p.enabled &&
              today.isOnOrAfter(p.opensOn) &&
              today.isOnOrBefore(p.closesOn),
        );
    }
  }
}

/// The "Annual registration" card of the Center profile (R1 §4): what
/// registration is, the student's standing, and the one next step. A labelled
/// demo simulation.
class CenterRegistrationCard extends ConsumerWidget {
  const CenterRegistrationCard({required this.centerId, super.key});

  final CenterId centerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(centerRegistrationProvider(centerId));
    final notifier = ref.read(centerRegistrationProvider(centerId).notifier);
    final colors = context.appColors;
    final text = context.appText;

    Widget frame(List<Widget> children) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.s16),
      decoration: BoxDecoration(
        color: colors.primarySoft,
        borderRadius: AppRadii.mediumAll,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );

    Widget title(String label, {IconData icon = Icons.assignment_outlined}) =>
        Row(
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: AppSpacing.s8),
            Expanded(child: Text(label, style: text.titleMedium)),
          ],
        );

    return switch (state) {
      CenterRegistrationLoading() => frame([
        title('Annual registration'),
        const SizedBox(height: AppSpacing.s8),
        const LinearProgressIndicator(),
      ]),
      CenterRegistrationUnavailable(:final failed) => frame([
        title('Annual registration'),
        const SizedBox(height: AppSpacing.s8),
        Text(
          failed
              ? 'We couldn\'t load your registration status.'
              : 'Online registration isn\'t available for this center yet. '
                    'Contact the center.',
          style: text.bodyMedium,
        ),
        if (failed) ...[
          const SizedBox(height: AppSpacing.s8),
          AppSecondaryButton(
            label: 'Try again',
            onPressed: () => unawaited(notifier.retry()),
          ),
        ],
      ]),
      CenterRegistrationLoaded(:final overview, :final windowOpen) => _loaded(
        context,
        ref,
        overview,
        windowOpen,
        frame,
        title,
      ),
    };
  }

  Widget _loaded(
    BuildContext context,
    WidgetRef ref,
    RegistrationOverview o,
    bool windowOpen,
    Widget Function(List<Widget>) frame,
    Widget Function(String, {IconData icon}) title,
  ) {
    final text = context.appText;
    final year = o.policy.year.label;
    final r = o.active ?? o.latest;
    final demo = ref.watch(demoDataActiveProvider);
    final notices = ref.watch(bookingNoticesProvider);
    final fee = o.policy.fee;

    void open(String path) => unawaited(context.push(path));

    if (r != null && r.status == RegistrationStatus.confirmed) {
      return frame([
        title('Registered for $year', icon: Icons.check_circle_outline),
        const SizedBox(height: AppSpacing.s8),
        Text(
          r.feeStatus == FeeStatus.due
              ? 'Your registration is confirmed. Fee ${r.feeAmount}: paid at '
                    'the center.'
              : 'Your registration is confirmed. You can book classes below.',
          style: text.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.s12),
        AppSecondaryButton(
          label: 'View registration',
          onPressed: () => open(RoutePaths.registration(r.id.value)),
        ),
      ]);
    }
    if (r != null && r.status == RegistrationStatus.pending) {
      return frame([
        title(
          r.correctionRequested
              ? 'Correction requested'
              : 'Registration pending',
          icon: Icons.hourglass_top_outlined,
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          r.correctionRequested
              ? 'The center asked for a correction: ${r.correctionMessage}'
              : 'Sent ${fmtInstant(r.submittedAt)}. The center will review '
                    'your registration. You can edit it until then.',
          style: text.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.s12),
        AppSecondaryButton(
          label: r.correctionRequested
              ? 'Correct and resubmit'
              : 'View registration',
          onPressed: () => open(
            r.correctionRequested
                ? RoutePaths.register(
                    r.centerId.value,
                    registrationId: r.id.value,
                  )
                : RoutePaths.registration(r.id.value),
          ),
        ),
      ]);
    }
    if (r != null && r.status == RegistrationStatus.rejected) {
      return frame([
        title('Registration not approved', icon: Icons.cancel_outlined),
        const SizedBox(height: AppSpacing.s8),
        Text(
          r.decisionReason ?? 'The center did not approve it.',
          style: text.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.s12),
        if (windowOpen && !o.allowance.exhausted)
          AppSecondaryButton(
            label: 'Correct and resubmit',
            onPressed: () => open(RoutePaths.register(r.centerId.value)),
          ),
      ]);
    }
    if (!o.policy.enabled) {
      return frame([
        title('Annual registration'),
        const SizedBox(height: AppSpacing.s8),
        Text(
          'Online registration isn\'t available for this center yet. Contact '
          'the center.',
          style: text.bodyMedium,
        ),
      ]);
    }
    if (!windowOpen) {
      return frame([
        title('Annual registration'),
        const SizedBox(height: AppSpacing.s8),
        Text(
          'Registration for $year is closed. It was open from '
          '${fmtDateYear(o.policy.opensOn)} to ${fmtDateYear(o.policy.closesOn)}.',
          style: text.bodyMedium,
        ),
      ]);
    }
    return frame([
      title('Annual registration'),
      const SizedBox(height: 2),
      Text('Academic year $year', style: text.bodyLarge),
      const SizedBox(height: AppSpacing.s8),
      Text(
        'Register once online to join this center for the year. You don\'t '
        'need to visit to fill in the form.\nRegistration does not reserve a '
        'class seat: you book each class separately.',
        style: text.bodyMedium,
      ),
      if (fee != null) ...[
        const SizedBox(height: AppSpacing.s8),
        AppStatusBadge(
          label: 'Registration fee $fee (paid at the center)',
          tone: AppBadgeTone.info,
        ),
      ],
      if (demo) ...[
        const SizedBox(height: AppSpacing.s8),
        Text(notices.registrationCaption, style: text.caption),
      ],
      const SizedBox(height: AppSpacing.s12),
      AppPrimaryButton(
        label: 'Start registration',
        icon: Icons.edit_note_outlined,
        onPressed: () => open(RoutePaths.register(centerId.value)),
      ),
    ]);
  }
}
