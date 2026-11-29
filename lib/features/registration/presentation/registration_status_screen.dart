import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_dialog.dart';
import 'package:thanawia/design_system/widgets/app_loading.dart';
import 'package:thanawia/design_system/widgets/app_page.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/design_system/widgets/app_timeline.dart';
import 'package:thanawia/display/proto_format.dart';
import 'package:thanawia/features/registration/presentation/registration_status_notifier.dart';

/// Tone of a registration's status badge.
AppBadgeTone registrationTone(Registration r) => switch (r.status) {
  RegistrationStatus.confirmed => AppBadgeTone.success,
  RegistrationStatus.pending =>
    r.correctionRequested ? AppBadgeTone.warning : AppBadgeTone.info,
  RegistrationStatus.rejected => AppBadgeTone.error,
  RegistrationStatus.canceled => AppBadgeTone.neutral,
};

/// One registration (R3, prototype): its status, the center's message, the
/// submitted details, and what the student can do next.
class RegistrationStatusScreen extends ConsumerWidget {
  const RegistrationStatusScreen({required this.registrationId, super.key});

  final RegistrationId registrationId;

  void _back(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(RoutePaths.registrationsPath);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(registrationStatusProvider(registrationId));
    final notifier = ref.read(
      registrationStatusProvider(registrationId).notifier,
    );
    return switch (state) {
      RegistrationStatusLoading() => AppPage(
        title: 'Registration',
        onBack: () => _back(context),
        children: const [
          AppLoadingRegion(
            semanticLabel: 'Loading registration',
            child: SizedBox(height: 240),
          ),
        ],
      ),
      RegistrationStatusFailed(:final notFound) => AppPage(
        title: 'Registration',
        onBack: () => _back(context),
        children: [
          AppStateView(
            icon: Icons.error_outline,
            title: notFound ? 'Registration not found' : 'Something went wrong',
            message: 'We couldn\'t load this registration.',
            actionLabel: notFound ? 'Back' : 'Try again',
            actionStyle: AppStateActionStyle.primary,
            onAction: notFound
                ? () => _back(context)
                : () => unawaited(notifier.retry()),
          ),
        ],
      ),
      RegistrationStatusLoaded() => _loaded(context, state, notifier),
    };
  }

  Widget _loaded(
    BuildContext context,
    RegistrationStatusLoaded state,
    RegistrationStatusNotifier notifier,
  ) {
    final r = state.registration;
    final f = r.form;
    final next = switch (r.status) {
      RegistrationStatus.pending when r.correctionRequested =>
        'The center asked for a correction: ${r.correctionMessage}',
      RegistrationStatus.pending =>
        '${state.centerName} will review your registration. You can edit it '
            'until then.',
      RegistrationStatus.confirmed =>
        'You\'re registered. You can now book classes at ${state.centerName}.',
      RegistrationStatus.rejected =>
        r.decisionReason ?? '${state.centerName} did not approve it.',
      RegistrationStatus.canceled => 'This registration was canceled.',
    };
    return AppPage(
      title: 'Registration',
      onBack: () => _back(context),
      children: [
        AppHeading(state.centerName, subtitle: 'Annual registration'),
        const SizedBox(height: AppSpacing.s12),
        Align(
          alignment: Alignment.centerLeft,
          child: AppStatusBadge(
            label: registrationStatusLabel(r),
            tone: registrationTone(r),
          ),
        ),
        const SizedBox(height: AppSpacing.s12),
        AppMessageBanner(
          message: next,
          tone: switch (r.status) {
            RegistrationStatus.confirmed => AppBannerTone.success,
            RegistrationStatus.rejected => AppBannerTone.error,
            RegistrationStatus.pending when r.correctionRequested =>
              AppBannerTone.warning,
            _ => AppBannerTone.info,
          },
        ),
        if (r.feeStatus != FeeStatus.notApplicable) ...[
          const SizedBox(height: AppSpacing.s8),
          AppMessageBanner(
            message: r.feeStatus == FeeStatus.received
                ? 'The center recorded your registration fee as received.'
                : 'Registration fee ${r.feeAmount}: paid at the center, '
                      'outside the app.',
          ),
        ],
        const SizedBox(height: AppSpacing.s16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Your details', style: context.appText.titleMedium),
              const SizedBox(height: AppSpacing.s8),
              AppKeyValue('Student', f.studentName),
              AppKeyValue('Guardian', f.guardianName),
              AppKeyValue('Guardian mobile', f.guardianPhone),
              if (f.studentPhone != null)
                AppKeyValue('Student mobile', f.studentPhone!),
              if (f.school != null) AppKeyValue('School', f.school!),
              if (f.note != null) AppKeyValue('Note', f.note!),
              AppKeyValue('Version', '${r.versionNumber}'),
              AppKeyValue('Sent', fmtInstant(r.submittedAt)),
            ],
          ),
        ),
        if (state.history case final history?) ...[
          const SizedBox(height: AppSpacing.s12),
          AppTimeline(
            title: 'History',
            note: history.note,
            entries: [
              for (final line in history.lines)
                AppTimelineEntry(
                  title: line.title,
                  when: line.when,
                  detail: line.reason,
                ),
            ],
          ),
        ],
        if (state.message != null) ...[
          const SizedBox(height: AppSpacing.s12),
          AppMessageBanner(message: state.message!, tone: AppBannerTone.error),
        ],
        const SizedBox(height: AppSpacing.s16),
        if (r.status == RegistrationStatus.pending)
          AppPrimaryButton(
            label: r.correctionRequested ? 'Correct and resubmit' : 'Edit',
            expand: true,
            onPressed: () => unawaited(
              context.push(
                RoutePaths.register(
                  r.centerId.value,
                  registrationId: r.id.value,
                ),
              ),
            ),
          ),
        if (r.status == RegistrationStatus.confirmed)
          AppPrimaryButton(
            label: 'Browse classes',
            expand: true,
            onPressed: () =>
                unawaited(context.push(RoutePaths.center(r.centerId.value))),
          ),
        if (r.status == RegistrationStatus.rejected ||
            r.status == RegistrationStatus.canceled)
          AppPrimaryButton(
            label: 'Register again',
            expand: true,
            onPressed: () =>
                unawaited(context.push(RoutePaths.register(r.centerId.value))),
          ),
        if (r.status == RegistrationStatus.pending ||
            r.status == RegistrationStatus.confirmed) ...[
          const SizedBox(height: AppSpacing.s12),
          AppSecondaryButton(
            label: 'Cancel registration',
            expand: true,
            loading: state.busy,
            onPressed: () => unawaited(() async {
              // It also cancels the student's bookings at this center and
              // uses up a submission: ask first (as for bookings, R4 §6).
              final yes = await showAppConfirmDialog(
                context: context,
                title: 'Cancel this registration?',
                message:
                    'Your bookings at ${state.centerName} will be canceled '
                    'too, and their places released. Registering again later '
                    'counts as a new submission.',
                confirmLabel: 'Cancel registration',
                keepLabel: 'Keep registration',
              );
              if (yes) await notifier.cancel();
            }()),
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            'Canceling also cancels your bookings at this center.',
            style: context.appText.caption.copyWith(
              color: context.appColors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}

/// All of the student's registrations.
class RegistrationsScreen extends ConsumerWidget {
  const RegistrationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(myRegistrationsProvider);
    void back() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/profile');
      }
    }

    return AppPage(
      title: 'My registrations',
      onBack: back,
      children: [
        switch (state) {
          AsyncLoading() => const AppLoadingRegion(
            semanticLabel: 'Loading registrations',
            child: SizedBox(height: 160),
          ),
          AsyncError() => const AppStateView(
            icon: Icons.error_outline,
            title: 'Something went wrong',
            message: 'We couldn\'t load your registrations.',
          ),
          AsyncData(value: final items) when items.isEmpty => const AppStateView(
            icon: Icons.assignment_outlined,
            title: 'No registrations yet',
            message:
                'Open a center and choose "Register at this center" to start.',
          ),
          AsyncData(value: final items) => Column(
            children: [
              for (final (r, center) in items) ...[
                AppCard(
                  onTap: () => unawaited(
                    context.push(RoutePaths.registration(r.id.value)),
                  ),
                  semanticLabel:
                      '$center, ${registrationStatusLabel(r)}. Double-tap to open.',
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(center, style: context.appText.titleMedium),
                            const SizedBox(height: 4),
                            Text(
                              'Sent ${fmtInstant(r.submittedAt)}',
                              style: context.appText.caption.copyWith(
                                color: context.appColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      AppStatusBadge(
                        label: registrationStatusLabel(r),
                        tone: registrationTone(r),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.s12),
              ],
            ],
          ),
        },
      ],
    );
  }
}
