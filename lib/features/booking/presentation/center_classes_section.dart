import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:thanawia/core/names.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/booking/booking_repository.dart';
import 'package:thanawia/data/booking/group_directory_repository.dart';
import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/group_summary.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/proto_format.dart';
import 'package:thanawia/features/booking/presentation/booking_widgets.dart';

/// One class card of a center: the group and its next bookable period.
final class CenterClass {
  const CenterClass({required this.summary, this.next});

  final GroupSummary summary;

  /// The next period that can be booked, else the soonest one, else `null`.
  final PeriodOffer? next;
}

/// The classes of one center, at one branch when [branchId] is given (R1: the
/// Classes section shows the selected branch's groups).
typedef CenterClassesRequest = ({CenterId centerId, BranchId? branchId});

final centerClassesProvider = NotifierProvider.autoDispose
    .family<
      CenterClassesNotifier,
      AsyncValue<List<CenterClass>>,
      CenterClassesRequest
    >(CenterClassesNotifier.new);

class CenterClassesNotifier extends Notifier<AsyncValue<List<CenterClass>>> {
  CenterClassesNotifier(this.request);

  final CenterClassesRequest request;

  @override
  AsyncValue<List<CenterClass>> build() {
    ref.watch(dataRevisionProvider);
    unawaited(_load());
    return const AsyncLoading();
  }

  Future<void> _load() async {
    final repo = ref.read(bookingRepositoryProvider);
    final groups = await ref
        .read(groupDirectoryRepositoryProvider)
        .forCenter(request.centerId);
    if (groups is! Ok<List<GroupSummary>>) {
      if (ref.mounted) state = const AsyncError('failed', StackTrace.empty);
      return;
    }
    final branch = request.branchId;
    final atBranch = [
      for (final g in groups.value)
        if (branch == null || g.branchId == branch) g,
    ];
    final infos = await Future.wait([
      for (final g in atBranch) repo.group(g.groupId),
    ]);
    final out = <CenterClass>[];
    for (final (i, g) in atBranch.indexed) {
      final info = infos[i];
      PeriodOffer? next;
      if (info is Ok<GroupBookingInfo>) {
        final offers = info.value.offers;
        next =
            offers.where((o) => o.canRequest).firstOrNull ?? offers.firstOrNull;
      }
      out.add(CenterClass(summary: g, next: next));
    }
    if (ref.mounted) state = AsyncData(out);
  }
}

/// "Classes" on the Center profile (R1 §5): one card per group with its next
/// period, the verified seat wording and price, and "Select class", which opens
/// the teacher with that group chosen. Seats are shown only as "available
/// through Thanawia", never as the center's total.
class CenterClassesSection extends ConsumerWidget {
  const CenterClassesSection({
    required this.centerId,
    this.branchId,
    super.key,
  });

  final CenterId centerId;

  /// The selected branch; `null` lists every branch of the center.
  final BranchId? branchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(
      centerClassesProvider((centerId: centerId, branchId: branchId)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.sectionGap),
        const AppSectionHeader(title: 'Classes you can book'),
        const SizedBox(height: AppSpacing.s8),
        switch (state) {
          AsyncLoading() => const Padding(
            padding: EdgeInsets.all(AppSpacing.s16),
            child: Center(child: CircularProgressIndicator()),
          ),
          AsyncError() => const AppMessageBanner(
            message: 'We couldn\'t load the classes. Pull down to try again.',
            tone: AppBannerTone.warning,
          ),
          AsyncData(value: final items) when items.isEmpty => AppMessageBanner(
            message: branchId == null
                ? 'No classes listed at this center yet.'
                : 'No classes listed at this branch yet.',
          ),
          AsyncData(value: final items) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final c in items) ...[
                _ClassCard(item: c),
                const SizedBox(height: AppSpacing.s12),
              ],
              Text(
                'Annual registration does not reserve a class seat. Choose a '
                'class to book a place.',
                style: context.appText.caption.copyWith(
                  color: context.appColors.textSecondary,
                ),
              ),
            ],
          ),
        },
      ],
    );
  }
}

class _ClassCard extends StatelessWidget {
  const _ClassCard({required this.item});

  final CenterClass item;

  @override
  Widget build(BuildContext context) {
    final s = item.summary;
    final next = item.next;
    final seats = next == null
        ? 'Booking is not open yet'
        : fmtSeats(next.availability);
    final good = next != null && next.availability is SeatsAvailable;
    return AppCard(
      onTap: () => unawaited(
        context.push(
          RoutePaths.teacher(s.teacherId.value, group: s.groupId.value),
        ),
      ),
      semanticLabel:
          '${s.title}, ${s.gradeNames}, ${fmtSlots(s.slots)}, ${s.whereLabel}. $seats. '
          '${next == null ? "" : priceLabel(next.period)}. Double-tap to select class.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(s.title, style: context.appText.titleMedium),
              ),
              if (s.isDemo) const AppDemoBadge(label: 'Demo'),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '${s.gradeNames} · ${fmtSlots(s.slots)}',
            style: context.appText.bodyMedium,
          ),
          // Not repeated when the branch is named after the center.
          if (s.isOnline || !sameName(s.branchName, s.centerName))
            Text(
              s.isOnline ? 'Online' : s.branchName ?? '',
              style: context.appText.bodyMedium.copyWith(
                color: context.appColors.textSecondary,
              ),
            ),
          if (next != null) ...[
            const SizedBox(height: AppSpacing.s8),
            Text(
              'Next period: ${next.period.label} · '
              '${fmtSessions(next.period.sessions.length)}',
              style: context.appText.bodyMedium,
            ),
          ],
          const SizedBox(height: AppSpacing.s8),
          Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AppStatusBadge(
                label: seats,
                tone: good ? AppBadgeTone.success : AppBadgeTone.neutral,
              ),
              if (next != null)
                Text(priceLabel(next.period), style: context.appText.price),
            ],
          ),
          const SizedBox(height: AppSpacing.s8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                'Select class',
                style: context.appText.labelLarge.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: Theme.of(context).colorScheme.primary,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
