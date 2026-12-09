import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/proto_format.dart';

import 'package:thanawia_center_dashboard/data/account_repository.dart';
import 'package:thanawia_center_dashboard/data/center_management_repository.dart';
import 'package:thanawia_center_dashboard/features/classes/class_dialogs.dart';
import 'package:thanawia_center_dashboard/features/classes/real_bookings_panel.dart';
import 'package:thanawia_center_dashboard/features/classes/teacher_proposals_panel.dart';
import 'package:thanawia_center_dashboard/features/console/center_view.dart';
import 'package:thanawia_center_dashboard/features/setup/setup_notifier.dart';
import 'package:thanawia_dashboard_kit/centered_panel.dart';
import 'package:thanawia_dashboard_kit/package_data.dart';
import 'package:thanawia_dashboard_kit/package_editor.dart';
import 'package:thanawia_dashboard_kit/page_body.dart';
import 'package:thanawia_dashboard_kit/server_calls.dart';

final classFilterProvider = NotifierProvider<ClassFilter, String?>(
  ClassFilter.new,
);

class ClassFilter extends Notifier<String?> {
  @override
  String? build() => null;

  void show(String? status) => state = status;
}

/// Classes and groups (Phase 4A/4B): create and edit classes, their weekly
/// times, booking periods, seat quotas and single lectures. Every button calls
/// a server function, which checks the center, the teacher's assignment, the
/// timetable and the seats already taken.
class ClassesPage extends ConsumerWidget {
  const ClassesPage({required this.centerId, required this.view, super.key});

  final String centerId;
  final CenterView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final setup = ref.watch(centerSetupProvider(centerId));
    return switch (setup) {
      AsyncData(:final value) => _List(
        centerId: centerId,
        setup: value,
        view: view,
      ),
      AsyncError(:final error) => CenteredPanel(
        child: AppStateView(
          icon: Icons.cloud_off_outlined,
          title: error is LoadFailure && error.offline
              ? 'You\'re offline'
              : 'We couldn\'t load your classes',
          message: 'Check your connection and try again.',
          actionLabel: 'Try again',
          onAction: () => ref.invalidate(centerSetupProvider(centerId)),
        ),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

Future<void> _report(
  BuildContext context,
  ManageResult result,
  String done,
) async {
  if (!context.mounted) return;
  showDecisionMessage(
    context,
    ok: result.ok,
    message: result.ok ? done : result.message,
  );
}

class _List extends ConsumerWidget {
  const _List({
    required this.centerId,
    required this.setup,
    required this.view,
  });

  final String centerId;
  final CenterSetup setup;
  final CenterView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(classFilterProvider);
    final notifier = ref.read(centerSetupProvider(centerId).notifier);
    int count(String s) => setup.classes.where((c) => c.status == s).length;
    final shown = [
      for (final c in setup.classes)
        if (filter == null || c.status == filter) c,
    ];
    final eligibility = setup.eligibility;
    return PageBody(
      children: [
        if (eligibility != null) ...[
          RealBookingsPanel(eligibility: eligibility),
          const SizedBox(height: AppSpacing.s16),
        ],
        TeacherProposalsPanel(
          centerId: centerId,
          onChanged: () => ref.invalidate(centerSetupProvider(centerId)),
        ),
        Wrap(
          spacing: AppSpacing.s12,
          runSpacing: AppSpacing.s12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            AppPrimaryButton(
              label: 'New class',
              icon: Icons.add,
              onPressed: () => unawaited(() async {
                final form = await showClassDialog(context, setup: setup);
                if (form == null) return;
                final r = await notifier.run(
                  (repo) => repo.saveClass(
                    centerId: centerId,
                    teacherId: form.teacherId,
                    branchId: form.branchId,
                    subjectId: form.subjectId,
                    groupLabel: form.groupLabel,
                    pricePiasters: form.pricePiasters,
                    priceUnit: form.priceUnit,
                    gradeIds: form.gradeIds,
                    classification: form.classification,
                  ),
                );
                if (context.mounted) {
                  await _report(
                    context,
                    r,
                    'Class saved as a draft. Add its weekly times, then list it.',
                  );
                }
              }()),
            ),
            StatusFilter<String>(
              options: [
                FilterOption(null, 'All', setup.classes.length),
                FilterOption('published', 'Listed', count('published')),
                FilterOption('draft', 'Drafts', count('draft')),
                FilterOption('unlisted', 'Archived', count('unlisted')),
              ],
              selected: filter,
              onSelected: ref.read(classFilterProvider.notifier).show,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s16),
        if (shown.isEmpty)
          const AppStateView(
            icon: Icons.groups_outlined,
            title: 'No classes here',
            message:
                'Create a class, add its weekly times and list it for students.',
          )
        else
          for (final c in shown) ...[
            _ClassCard(centerId: centerId, setup: setup, item: c, view: view),
            const SizedBox(height: AppSpacing.s12),
          ],
      ],
    );
  }
}

class _ClassCard extends ConsumerWidget {
  const _ClassCard({
    required this.centerId,
    required this.setup,
    required this.item,
    required this.view,
  });

  final String centerId;
  final CenterSetup setup;
  final ManagedClass item;
  final CenterView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(centerSetupProvider(centerId).notifier);
    final c = item;
    final gradeNames = [
      for (final g in setup.grades)
        if (c.gradeIds.contains(g.id)) g.name,
    ].join(', ');
    final (statusLabel, tone) = switch (c.status) {
      'published' => ('Listed', AppBadgeTone.success),
      'unlisted' => ('Archived', AppBadgeTone.neutral),
      _ => ('Draft', AppBadgeTone.warning),
    };
    final cairo = ref.read(clockProvider).today();
    final today = DateTime(cairo.year, cairo.month, cairo.day);
    Future<void> change(
      Future<ManageResult> Function(CenterManagementRepository) run,
      String done,
    ) async {
      final r = await notifier.run(run);
      if (context.mounted) await _report(context, r, done);
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.s12,
            runSpacing: AppSpacing.s4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(c.title, style: context.appText.titleMedium),
              AppStatusBadge(label: statusLabel, tone: tone),
              if (c.classification == null)
                const AppStatusBadge(
                  label: 'Needs classification',
                  tone: AppBadgeTone.warning,
                ),
              if (c.status == 'published')
                _BookingBadge(offeringId: c.id, enabled: c.bookingsEnabled),
            ],
          ),
          const SizedBox(height: AppSpacing.s8),
          Wrap(
            spacing: AppSpacing.s24,
            runSpacing: AppSpacing.s8,
            children: [
              LabeledValue('Branch', c.branchName),
              LabeledValue(
                'Annual registration',
                c.requiresRegistration
                    ? 'Needed before booking'
                    : 'Not needed for this class',
              ),
              LabeledValue(
                'Classification',
                c.classification == null
                    ? 'Not classified yet: use Edit'
                    : setup.catalog?.describe(c.classification!) ??
                          c.classification!.systemId,
              ),
              LabeledValue(
                'Grades',
                gradeNames.isEmpty ? 'None yet' : gradeNames,
              ),
              LabeledValue(
                'Weekly times',
                c.times.isEmpty
                    ? 'None yet'
                    : [
                        for (final t in c.times)
                          '${dayLabel(t.day)} ${t.start}–${t.end}',
                      ].join(' · '),
              ),
              LabeledValue(
                'Price',
                c.pricePiasters == null
                    ? 'Not set'
                    : 'EGP ${c.pricePiasters! ~/ 100} / ${c.priceUnit == 'per_month' ? 'month' : 'session'}',
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s12),
          Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s8,
            children: [
              AppSecondaryButton(
                label: 'Edit',
                onPressed: () => unawaited(() async {
                  final form = await showClassDialog(
                    context,
                    setup: setup,
                    existing: c,
                  );
                  if (form == null) return;
                  await change(
                    (repo) => repo.saveClass(
                      centerId: centerId,
                      classId: c.id,
                      teacherId: form.teacherId,
                      branchId: form.branchId,
                      subjectId: form.subjectId,
                      groupLabel: form.groupLabel,
                      pricePiasters: form.pricePiasters,
                      priceUnit: form.priceUnit,
                      gradeIds: form.gradeIds,
                      classification: form.classification,
                    ),
                    'Class saved.',
                  );
                }()),
              ),
              AppSecondaryButton(
                label: 'Delivery',
                onPressed: () =>
                    unawaited(editClassDelivery(context, ref, c.id)),
              ),
              AppSecondaryButton(
                label: 'Weekly times',
                onPressed: () => unawaited(() async {
                  final times = await showTimesDialog(context, c.times);
                  if (times == null) return;
                  await change(
                    (repo) => repo.setTimes(c.id, times),
                    'Weekly times saved.',
                  );
                }()),
              ),
              if (c.status != 'published')
                AppTonalButton(
                  label: 'List for students',
                  onPressed: () => unawaited(
                    change(
                      (repo) => repo.setClassStatus(c.id, 'published'),
                      'Listed: students can now find this class.',
                    ),
                  ),
                ),
              if (c.status == 'published')
                Tooltip(
                  // Opening is not offered while the center does not meet the
                  // conditions for real bookings (the server refuses it too);
                  // closing is always possible.
                  message: _openBlockedReason(setup.eligibility, c) ?? '',
                  child: AppSecondaryButton(
                    label: c.bookingsEnabled
                        ? 'Close bookings'
                        : 'Open bookings',
                    onPressed: _openBlockedReason(setup.eligibility, c) != null
                        ? null
                        : () => unawaited(
                            change(
                              (repo) => repo.setBookingSettings(
                                c.id,
                                enabled: !c.bookingsEnabled,
                                requiresRegistration: c.requiresRegistration,
                              ),
                              c.bookingsEnabled
                                  ? 'Bookings closed.'
                                  : 'Bookings open.',
                            ),
                          ),
                  ),
                ),
              if (c.status != 'unlisted')
                AppSecondaryButton(
                  label: c.requiresRegistration
                      ? 'Book without registration'
                      : 'Require registration',
                  onPressed: () => unawaited(() async {
                    final yes = await _confirmRegistrationRule(
                      context,
                      requireIt: !c.requiresRegistration,
                    );
                    if (!yes || !context.mounted) return;
                    await change(
                      (repo) => repo.setBookingSettings(
                        c.id,
                        enabled: c.bookingsEnabled,
                        requiresRegistration: !c.requiresRegistration,
                      ),
                      c.requiresRegistration
                          ? 'New requests no longer need a registration.'
                          : 'New requests need a confirmed registration.',
                    );
                  }()),
                ),
              if (c.status != 'unlisted')
                AppSecondaryButton(
                  label: 'Archive',
                  onPressed: () => unawaited(
                    change(
                      (repo) => repo.setClassStatus(c.id, 'unlisted'),
                      'Archived: students no longer see this class. Existing bookings stay.',
                    ),
                  ),
                ),
              AppSecondaryButton(
                label: 'New booking package',
                onPressed: () => unawaited(() async {
                  final saved = await showPackageEditor(
                    context,
                    call: ref.read(serverCallProvider),
                    offeringId: c.id,
                    independent: false,
                    today: today,
                  );
                  if (!saved || !context.mounted) return;
                  ref.invalidate(centerSetupProvider(centerId));
                  showDecisionMessage(
                    context,
                    ok: true,
                    message: 'Package saved with its lectures.',
                  );
                }()),
              ),
            ],
          ),
          if (c.periods.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s12),
            const Divider(height: 1),
            for (final p in c.periods)
              _PeriodTile(
                centerId: centerId,
                item: c,
                period: p,
                view: view,
                today: today,
                change: change,
              ),
          ],
        ],
      ),
    );
  }
}

class _PeriodTile extends ConsumerWidget {
  const _PeriodTile({
    required this.centerId,
    required this.item,
    required this.period,
    required this.view,
    required this.today,
    required this.change,
  });

  final String centerId;
  final ManagedClass item;
  final PeriodRow period;
  final CenterView view;
  final DateTime today;
  final Future<void> Function(
    Future<ManageResult> Function(CenterManagementRepository),
    String,
  )
  change;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = period;
    final seats = [
      for (final row in view.periods)
        if (row.period.id.value == p.id) fmtSeats(row.availability),
    ];
    final day = DateTime(today.year, today.month, today.day);
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: Text(
        p.kind == 'lecture'
            ? 'Single session · ${p.sessions.isEmpty ? formatDate(p.startsOn) : '${formatDate(p.sessions.first.$1)} · ${p.sessions.first.$2}–${p.sessions.first.$3}'}'
            : '${p.label} · ${PackageKind.of(p.kind).label} · '
                  '${formatDate(p.startsOn)} to ${formatDate(p.endsOn)}',
      ),
      subtitle: Text(
        '${describePricing(model: PricingModel.of(p.pricingModel), sessionPricePiasters: p.sessionPricePiasters, totalPiasters: p.pricePiasters, sessionCount: p.sessions.length)}'
        ' · ${p.sessions.length} ${p.sessions.length == 1 ? 'lecture' : 'lectures'}'
        '${seats.isEmpty ? '' : ' · ${seats.first}'}'
        '${p.bookingsOpen ? '' : ' · not taking bookings'}',
      ),
      children: [
        // A fixed total that is not the class rate times the lectures is shown,
        // never silently accepted (the "EGP 600 for three lectures" fault).
        if (rateDifferenceNotice(
              model: PricingModel.of(p.pricingModel),
              totalPiasters: p.pricePiasters,
              classRateTotalPiasters:
                  item.priceUnit == 'per_session' && item.pricePiasters != null
                  ? item.pricePiasters! * p.sessions.length
                  : null,
              sessionCount: p.sessions.length,
            )
            case final notice?)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.s8),
            child: AppMessageBanner(
              message: notice,
              tone: AppBannerTone.warning,
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: AppSecondaryButton(
            label: 'Edit package and seats',
            onPressed: () => unawaited(() async {
              final saved = await showPackageEditor(
                context,
                call: ref.read(serverCallProvider),
                offeringId: item.id,
                independent: false,
                today: day,
                existingId: p.id,
              );
              if (!saved || !context.mounted) return;
              ref.invalidate(centerSetupProvider(centerId));
              showDecisionMessage(context, ok: true, message: 'Package saved.');
            }()),
          ),
        ),
        for (final (date, start, end) in p.sessions)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event_outlined),
            title: Text('${formatDate(date)} · $start–$end'),
            trailing: date.isBefore(day)
                ? null
                : TextButton(
                    onPressed: () => unawaited(() async {
                      final change0 = await showSessionChangeDialog(
                        context,
                        date: date,
                        start: start,
                        end: end,
                        today: day,
                      );
                      if (change0 == null) return;
                      await change(
                        (repo) => repo.rescheduleSession(
                          periodId: p.id,
                          oldDate: date,
                          oldStart: '$start:00',
                          newDate: change0.date,
                          newStart: change0.start,
                          newEnd: change0.end,
                          reason: change0.reason,
                        ),
                        change0.date == null
                            ? 'Lecture canceled. Booked students see it in their Schedule.'
                            : 'Lecture moved. Booked students see the new time in their Schedule.',
                      );
                    }()),
                    child: const Text('Change'),
                  ),
          ),
      ],
    );
  }
}

/// Changing whether a class needs the annual registration says what it does
/// to existing bookings (nothing) before it is saved (Phase 7C).
Future<bool> _confirmRegistrationRule(
  BuildContext context, {
  required bool requireIt,
}) async {
  final yes = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(
        requireIt
            ? 'Require a registration for this class?'
            : 'Let students book this class without a registration?',
      ),
      content: SizedBox(
        width: 480,
        child: Text(
          requireIt
              ? 'From now on, a student needs a registration at your center '
                    'for the academic year before booking. Bookings already '
                    'requested or confirmed are not changed.'
              : 'From now on, students can request this class without a '
                    'registration at your center. Bookings already requested '
                    'or confirmed are not changed, and you still confirm every '
                    'request yourself.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Keep as it is'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Change'),
        ),
      ],
    ),
  );
  return yes ?? false;
}

/// Why "Open bookings" is not offered for [c], or null when it is. Only a
/// center that cannot take real bookings yet is blocked (a demo center never
/// is); a class already open can always be closed.
String? _openBlockedReason(BookingEligibility? eligibility, ManagedClass c) {
  if (c.bookingsEnabled || eligibility == null || eligibility.eligible) {
    return null;
  }
  return 'Bookings cannot open yet: '
      '${eligibilityReasonText(eligibility.reasons.first)}'
      '${eligibility.reasons.length > 1 ? ' (and ${eligibility.reasons.length - 1} more: see "Real bookings" above)' : ''}';
}

/// What a student would find now. The center's own switch is not enough for a
/// real class: Thanawia also opens or pauses each one.
class _BookingBadge extends ConsumerWidget {
  const _BookingBadge({required this.offeringId, required this.enabled});

  final String offeringId;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Before migration 49 there is no per-class answer: the switch is shown.
    final blocked =
        ref
                .watch(
                  serverDataProvider(
                    ServerQuery('class_booking_status', {
                      'p_offering_id': offeringId,
                    }),
                  ),
                )
                .value?['block_reasons']
            as List<Object?>?;
    final (label, tone) = !enabled
        ? ('Bookings closed', AppBadgeTone.neutral)
        : blocked == null || blocked.isEmpty
        ? ('Taking bookings', AppBadgeTone.info)
        : blocked.length == 1 && blocked.first == 'class_paused'
        ? ('Bookings paused', AppBadgeTone.warning)
        : ('Not open to students', AppBadgeTone.warning);
    return AppStatusBadge(label: label, tone: tone);
  }
}
