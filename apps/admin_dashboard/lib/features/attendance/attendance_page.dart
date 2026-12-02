import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/money.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/display/proto_format.dart';

import 'package:thanawia_admin_dashboard/data/admin_attendance.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_admin_dashboard/ui/admin_format.dart';
import 'package:thanawia_admin_dashboard/ui/admin_widgets.dart';
import 'package:thanawia_dashboard_kit/page_body.dart';

/// Attendance monitoring (migration 33): how many students attended, how
/// check-in happened, how the centers' scanners are used and what the scan
/// log says. **Monitoring only**: an administrator cannot record or change
/// attendance, and every figure is a count; no student is named. Cash
/// receipts are the centers' own records of money they took at the desk;
/// Thanawia takes no payment.
class AttendancePage extends ConsumerWidget {
  const AttendancePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = ref.watch(attendanceRangeProvider);
    final center = ref.watch(attendanceCenterProvider);
    final overview = ref.watch(attendanceOverviewProvider);
    // Keep the center list while a read runs again.
    final centers = overview.value?.byCenter ?? const <CenterAttendance>[];
    return PageBody(
      children: [
        const AppMessageBanner(
          message:
              'Monitoring only. Administrators cannot record or change '
              'attendance, and no student is named here. Figures are read '
              'again every 15 seconds. Cairo time.',
          tone: AppBannerTone.info,
        ),
        const SizedBox(height: AppSpacing.s12),
        Wrap(
          spacing: AppSpacing.s8,
          runSpacing: AppSpacing.s8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final d in const [1, 7, 30, 90])
              ChoiceChip(
                label: Text(d == 1 ? 'Today' : 'Last $d days'),
                selected: d == days,
                onSelected: (_) =>
                    ref.read(attendanceRangeProvider.notifier).choose(d),
              ),
            DropdownButton<String?>(
              value: centers.any((c) => c.centerId == center) ? center : null,
              hint: const Text('All centers'),
              underline: const SizedBox.shrink(),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('All centers'),
                ),
                for (final c in centers)
                  DropdownMenuItem<String?>(
                    value: c.centerId,
                    child: Text(c.centerName),
                  ),
              ],
              onChanged: (v) =>
                  ref.read(attendanceCenterProvider.notifier).choose(v),
            ),
          ],
        ),
        ...inlineAsync(
          value: overview,
          what: 'the attendance figures',
          builder: (o) => [
            SectionTitle('Attendance, ${dateRange(o.from, o.to)}'),
            _Totals(o.totals),
            const SectionTitle('Check-ins and scanners'),
            _Scans(o),
            if (o.byCenter.isNotEmpty) ...[
              const SectionTitle('By center'),
              for (final c in o.byCenter) _CenterRow(c),
            ],
            if (o.daily.isNotEmpty) ...[
              const SectionTitle('By day'),
              for (final d in o.daily.reversed) _DayRow(d),
            ],
          ],
        ),
        const SectionTitle('Scan log'),
        const _ScanLogSection(),
      ],
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals(this.t);

  final AttendanceTotals t;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppSpacing.s12,
    runSpacing: AppSpacing.s12,
    children: [
      StatTile(
        icon: Icons.event_outlined,
        value: '${t.lectures}',
        label: 'Lectures held',
        note: 'With at least one confirmed student, up to today.',
      ),
      StatTile(
        icon: Icons.event_seat_outlined,
        value: '${t.expected}',
        label: 'Places expected',
        note: 'Confirmed bookings in those lectures.',
      ),
      StatTile(
        icon: Icons.check_circle_outline,
        value: '${t.present}',
        label: 'Present',
      ),
      StatTile(
        icon: Icons.schedule_outlined,
        value: '${t.late}',
        label: 'Late',
        note: 'Checked in more than 15 minutes after the start.',
      ),
      StatTile(
        icon: Icons.cancel_outlined,
        value: '${t.absent}',
        label: 'Absent',
        note: 'Recorded by hand.',
      ),
      StatTile(
        icon: Icons.event_busy_outlined,
        value: '${t.excused}',
        label: 'Excused',
      ),
      StatTile(
        icon: Icons.percent,
        value: percent(t.attendedRate),
        label: 'Attended',
        note: 'Present or late, over the places recorded (${t.recorded}).',
      ),
    ],
  );
}

class _Scans extends StatelessWidget {
  const _Scans(this.o);

  final AttendanceOverview o;

  @override
  Widget build(BuildContext context) {
    final t = o.totals;
    final s = o.scans;
    return Wrap(
      spacing: AppSpacing.s12,
      runSpacing: AppSpacing.s12,
      children: [
        StatTile(
          icon: Icons.qr_code_scanner,
          value: '${t.byQr}',
          label: 'By QR ticket',
          note: 'Records created by scanning a ticket.',
        ),
        StatTile(
          icon: Icons.pin_outlined,
          value: '${t.byCode}',
          label: 'By typed code',
        ),
        StatTile(
          icon: Icons.edit_note,
          value: '${t.byManual}',
          label: 'Marked by hand',
          note: 'By center staff or a teacher, always with a reason.',
        ),
        StatTile(
          icon: Icons.fact_check_outlined,
          value: '${s.total}',
          label: 'Scans and codes tried',
          note:
              '${s.accepted} accepted, ${s.duplicate} repeated, '
              '${s.refused} refused.',
        ),
        StatTile(
          icon: Icons.history_edu_outlined,
          value: '${o.corrections}',
          label: 'Corrections',
          note: 'Records changed after they were first recorded.',
        ),
        StatTile(
          icon: Icons.payments_outlined,
          value: Money.piasters(o.cash.recordedPiasters).toString(),
          label: 'Cash recorded by centers',
          note:
              '${o.cash.receipts} receipts; ${o.cash.voided} voided '
              '(${Money.piasters(o.cash.voidedPiasters)}). Taken at the '
              'center, never by Thanawia.',
        ),
      ],
    );
  }
}

class _CenterRow extends StatelessWidget {
  const _CenterRow(this.c);

  final CenterAttendance c;

  @override
  Widget build(BuildContext context) => ListRow(
    title: c.centerName,
    pills: [
      if (c.isDemo) const StatusPill('Demo', tone: PillTone.warn),
      if (c.refusedScans > 0)
        StatusPill('${c.refusedScans} refused', tone: PillTone.bad),
    ],
    subtitle:
        '${c.present} present · ${c.late} late · ${c.absent} absent · '
        '${c.excused} excused · ${c.scans} scans · '
        'cash ${Money.piasters(c.cashPiasters)}',
  );
}

class _DayRow extends StatelessWidget {
  const _DayRow(this.d);

  final AttendanceDay d;

  @override
  Widget build(BuildContext context) => ListRow(
    title: fmtDate(d.date),
    subtitle:
        '${d.present} present · ${d.late} late · ${d.absent} absent · '
        '${d.excused} excused',
  );
}

class _ScanLogSection extends ConsumerWidget {
  const _ScanLogSection();

  static const _filters = <(String?, String)>[
    (null, 'Every result'),
    ('checked_in', 'Checked in'),
    ('already_checked_in', 'Repeated scans'),
    ('invalid', 'Not a valid ticket'),
    ('expired', 'Expired code'),
    ('code_wrong', 'Wrong typed code'),
    ('too_early', 'Too early'),
    ('session_ended', 'Lecture ended'),
    ('wrong_center', 'Another center'),
    ('not_confirmed', 'Not confirmed'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final log = ref.watch(scanLogProvider);
    final filter = ref.watch(scanResultFilterProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Every scan and typed code the centers tried, kept whatever the '
          'result. The log names the center member who scanned and the class, '
          'never the student.',
          style: context.appText.bodyMedium.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.s8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: DropdownButton<String?>(
            value: filter,
            isExpanded: true,
            underline: const SizedBox.shrink(),
            items: [
              for (final (value, label) in _filters)
                DropdownMenuItem<String?>(value: value, child: Text(label)),
            ],
            onChanged: (v) =>
                ref.read(scanResultFilterProvider.notifier).choose(v),
          ),
        ),
        ...inlineAsync(
          value: log,
          what: 'the scan log',
          builder: (l) => [
            if (l.rows.isEmpty)
              const EmptyNote(
                icon: Icons.qr_code_scanner,
                title: 'No scan matches',
              ),
            for (final e in l.rows) _ScanRow(e),
            if (l.rows.length < l.total)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () =>
                      ref.read(scanLogPagesProvider.notifier).more(),
                  child: Text('Show more (${l.rows.length} of ${l.total})'),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _ScanRow extends StatelessWidget {
  const _ScanRow(this.e);

  final ScanLogEntry e;

  @override
  Widget build(BuildContext context) => ListRow(
    title: scanResultLabel(e.result),
    pills: [
      StatusPill(
        scanAccepted(e.result) ? 'Accepted' : 'Refused',
        tone: scanAccepted(e.result) ? PillTone.good : PillTone.bad,
      ),
      StatusPill(e.method == 'qr' ? 'QR' : 'Typed code'),
    ],
    subtitle:
        '${when(e.at)} · ${e.centerName}'
        '${e.classTitle == null ? '' : ' · ${e.classTitle}'}'
        '${e.sessionDate == null ? '' : ' · lecture of ${day(e.sessionDate)}'}'
        ' · by ${e.staff ?? '—'}',
  );
}
