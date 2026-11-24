import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_loading.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/features/schedule/presentation/schedule_notifier.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

/// Schedule tab (R5): the student's classes and booking requests. It replaced
/// the Saved tab.
///
/// **Interim screen (step B2).** Booking does not exist in the app yet, so this
/// shows an honest empty state; it implies no live booking, reminder or
/// notification. The grouped list of sessions (R5 §3) is built in step B6 after
/// its spec is approved. The View only renders [ScheduleState] and forwards taps
/// to [ScheduleNotifier] (ADR-001).
class ScheduleScreen extends ConsumerWidget {
  const ScheduleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(scheduleNotifierProvider);
    // The Scaffold above adds the floating bar's height to this padding, so the
    // last item scrolls fully above it (G0-11).
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.pageMargin,
            AppSpacing.pageMargin,
            AppSpacing.pageMargin,
            AppSpacing.pageMargin + bottomPadding,
          ),
          children: [
            Semantics(
              header: true,
              child: Text(l10n.scheduleTitle, style: context.appText.display),
            ),
            if (state.showDemoBanner) ...[
              const SizedBox(height: AppSpacing.s12),
              AppMessageBanner(message: l10n.scheduleDemoBanner),
            ],
            const SizedBox(height: AppSpacing.s16),
            switch (state) {
              ScheduleLoading() => AppLoadingRegion(
                semanticLabel: l10n.scheduleLoadingA11y,
                child: const _LoadingRows(),
              ),
              ScheduleFailed(:final offline) => AppStateView(
                icon: offline ? Icons.wifi_off_outlined : Icons.error_outline,
                tone: offline ? AppStateTone.neutral : AppStateTone.error,
                title: offline ? l10n.offlineTitle : l10n.scheduleErrorTitle,
                message: offline ? l10n.offlineBody : l10n.errorBodyGeneric,
                actionLabel: l10n.tryAgain,
                onAction: () =>
                    ref.read(scheduleNotifierProvider.notifier).retry(),
              ),
              ScheduleLoaded(isEmpty: true) => AppStateView(
                icon: Icons.calendar_today_outlined,
                title: l10n.scheduleEmptyTitle,
                message: l10n.scheduleEmptyBody,
                actionLabel: l10n.scheduleExploreAction,
                onAction: () => context.go(RoutePaths.explore()),
              ),
              final ScheduleLoaded loaded => _Summary(state: loaded),
            },
          ],
        ),
      ),
    );
  }
}

/// What the student has, in words. The session list itself comes in step B6.
class _Summary extends StatelessWidget {
  const _Summary({required this.state});

  final ScheduleLoaded state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rows = [
      if (state.upcomingCount > 0)
        (
          Icons.event_available_outlined,
          l10n.scheduleSummaryUpcoming(state.upcomingCount),
        ),
      if (state.awaitingCount > 0)
        (
          Icons.hourglass_empty_outlined,
          l10n.scheduleSummaryAwaiting(state.awaitingCount),
        ),
      if (state.pastCount > 0)
        (Icons.history, l10n.scheduleSummaryPast(state.pastCount)),
    ];
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (icon, label) in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.s8),
            child: AppCard(
              child: Row(
                children: [
                  ExcludeSemantics(child: Icon(icon, color: colors.navy)),
                  const SizedBox(width: AppSpacing.s12),
                  Expanded(
                    child: Text(label, style: context.appText.bodyLarge),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Skeleton rows while the schedule loads.
class _LoadingRows extends StatelessWidget {
  const _LoadingRows();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        AppSkeleton(height: 72, radius: AppRadii.medium),
        SizedBox(height: AppSpacing.s8),
        AppSkeleton(height: 72, radius: AppRadii.medium),
      ],
    );
  }
}
