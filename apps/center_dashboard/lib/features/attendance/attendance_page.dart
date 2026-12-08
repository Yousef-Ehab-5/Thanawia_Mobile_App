import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/calendar_math.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/proto_format.dart';

import 'package:thanawia_center_dashboard/data/account_repository.dart';
import 'package:thanawia_center_dashboard/data/attendance_repository.dart';
import 'package:thanawia_center_dashboard/data/console_change_feed.dart';
import 'package:thanawia_center_dashboard/features/attendance/ticket_scanner.dart';
import 'package:thanawia_center_dashboard/ui/reason_dialog.dart';
import 'package:thanawia_dashboard_kit/centered_panel.dart';
import 'package:thanawia_dashboard_kit/page_body.dart';

// Check-in (migration 31) and cash receipts (migration 32) at the center:
// today's lectures with live counts, a lecture's roster, a camera scanner for
// the students' QR tickets, a typed-code fallback, manual marking and
// correction with a reason, and cash receipts that are separate from
// attendance. Every decision is the server's.

/// Another live feed, for attendance and receipts only (tests: none).
final attendanceChangeFeedProvider = Provider<ConsoleChangeFeed?>(
  (ref) => null,
);

/// How often the page asks again on its own (tests: off).
final attendanceRefreshIntervalProvider = Provider<Duration?>(
  (ref) => const Duration(seconds: 15),
);

/// Counts up whenever something may have changed: a live change, or the timer.
final attendanceTickProvider = StreamProvider.autoDispose<int>((ref) {
  final controller = StreamController<int>();
  var n = 0;
  void bump() {
    if (!controller.isClosed) controller.add(++n);
  }

  final feed = ref.watch(attendanceChangeFeedProvider);
  Timer? debounce;
  final live = feed?.watch().listen((e) {
    if (e != LiveEvent.changed) return;
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 400), bump);
  });
  final every = ref.watch(attendanceRefreshIntervalProvider);
  final timer = every == null ? null : Timer.periodic(every, (_) => bump());
  ref.onDispose(() {
    debounce?.cancel();
    timer?.cancel();
    unawaited(live?.cancel());
    unawaited(controller.close());
  });
  return controller.stream;
});

typedef _DayKey = ({String centerId, String date});

final lecturesProvider = FutureProvider.autoDispose
    .family<List<LectureRow>, _DayKey>((ref, key) async {
      ref.watch(attendanceTickProvider);
      final d = DateTime.parse(key.date);
      final date = CalendarDate(d.year, d.month, d.day);
      final result = await ref
          .read(attendanceRepositoryProvider)
          .lectures(key.centerId, date, date);
      return switch (result) {
        Ok(:final value) => value,
        Err(:final failure) => throw LoadFailure(failure),
      };
    });

typedef _LectureKey = ({
  String centerId,
  String periodId,
  String date,
  String start,
});

final rosterProvider = FutureProvider.autoDispose
    .family<List<RosterStudent>, _LectureKey>((ref, key) async {
      ref.watch(attendanceTickProvider);
      final d = DateTime.parse(key.date);
      final lecture = LectureRow(
        periodId: key.periodId,
        classTitle: '',
        teacher: '',
        branch: null,
        date: CalendarDate(d.year, d.month, d.day),
        start: key.start,
        end: '',
        expected: 0,
        present: 0,
        late: 0,
        absent: 0,
        excused: 0,
      );
      final result = await ref
          .read(attendanceRepositoryProvider)
          .roster(key.centerId, lecture);
      return switch (result) {
        Ok(:final value) => value,
        Err(:final failure) => throw LoadFailure(failure),
      };
    });

String _dateKey(CalendarDate d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}'
    '-${d.day.toString().padLeft(2, '0')}';

String statusLabel(String status) => switch (status) {
  'present' => 'Present',
  'late' => 'Late',
  'absent' => 'Absent',
  'excused' => 'Excused',
  _ => status,
};

AppBadgeTone statusTone(String status) => switch (status) {
  'present' => AppBadgeTone.success,
  'late' => AppBadgeTone.warning,
  'absent' => AppBadgeTone.error,
  _ => AppBadgeTone.info,
};

String methodLabel(String method) => switch (method) {
  'qr' => 'QR ticket',
  'code' => 'Typed code',
  _ => 'Marked by hand',
};

String paymentLine(PaymentSummary p) => switch (p.status) {
  'received' => 'Paid in cash (${Money.piasters(p.paidPiasters)})',
  'partial' =>
    'Partly paid: ${Money.piasters(p.paidPiasters)} of '
        '${Money.piasters(p.pricePiasters)}',
  _ => 'No cash recorded (${Money.piasters(p.pricePiasters)})',
};

/// Check-in: today's lectures, then one lecture's roster.
class AttendancePage extends ConsumerStatefulWidget {
  const AttendancePage({required this.center, super.key});

  final CenterAccess center;

  @override
  ConsumerState<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends ConsumerState<AttendancePage> {
  CalendarDate? _date;
  LectureRow? _open;

  CalendarDate get _today => ref.read(clockProvider).today();

  @override
  Widget build(BuildContext context) {
    final date = _date ?? _today;
    final open = _open;
    if (open != null) {
      return _LectureView(
        center: widget.center,
        lecture: open,
        onBack: () => setState(() => _open = null),
      );
    }
    final key = (centerId: widget.center.centerId, date: _dateKey(date));
    final lectures = ref.watch(lecturesProvider(key));
    final data = lectures.value;
    return PageBody(
      children: [
        Wrap(
          spacing: AppSpacing.s8,
          runSpacing: AppSpacing.s8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            IconButton(
              tooltip: 'Previous day',
              onPressed: () => setState(() => _date = date.addDays(-1)),
              icon: const Icon(Icons.chevron_left),
            ),
            Text(
              fmtDayHeading(date, _today),
              style: context.appText.titleMedium,
            ),
            IconButton(
              tooltip: 'Next day',
              onPressed: () => setState(() => _date = date.addDays(1)),
              icon: const Icon(Icons.chevron_right),
            ),
            if (date != _today)
              TextButton(
                onPressed: () => setState(() => _date = null),
                child: const Text('Today'),
              ),
            if (lectures.isLoading && data != null)
              const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          'Students show a ticket (a QR code that changes every 30 seconds) '
          'in their Thanawia app. Scan it here to record that they came. '
          'Attendance and cash payments are separate.',
          style: context.appText.bodyMedium.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        if (data == null && lectures.hasError)
          CenteredPanel(
            child: AppStateView(
              icon: Icons.cloud_off_outlined,
              title:
                  (lectures.error is LoadFailure &&
                      (lectures.error! as LoadFailure).offline)
                  ? 'You\'re offline'
                  : 'We couldn\'t load the lectures',
              message: 'Check your connection and try again.',
              actionLabel: 'Try again',
              onAction: () => ref.invalidate(lecturesProvider(key)),
            ),
          )
        else if (data == null)
          const Center(child: CircularProgressIndicator())
        else if (data.isEmpty)
          const AppStateView(
            icon: Icons.event_busy_outlined,
            title: 'No lectures on this day',
            message: 'Lectures come from your classes\' weekly times.',
          )
        else
          for (final l in data) ...[
            _LectureCard(lecture: l, onOpen: () => setState(() => _open = l)),
            const SizedBox(height: AppSpacing.s12),
          ],
      ],
    );
  }
}

class _LectureCard extends StatelessWidget {
  const _LectureCard({required this.lecture, required this.onOpen});

  final LectureRow lecture;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l = lecture;
    return AppCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.classTitle, style: context.appText.titleMedium),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  '${l.start}–${l.end}${l.branch == null ? ' · Online' : ' · ${l.branch}'}',
                  style: context.appText.bodyMedium.copyWith(
                    color: context.appColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.s8),
                Wrap(
                  spacing: AppSpacing.s8,
                  runSpacing: AppSpacing.s4,
                  children: [
                    AppStatusBadge(
                      label: 'Expected ${l.expected}',
                      tone: AppBadgeTone.neutral,
                    ),
                    AppStatusBadge(
                      label: 'Present ${l.present}',
                      tone: AppBadgeTone.success,
                    ),
                    if (l.late > 0)
                      AppStatusBadge(
                        label: 'Late ${l.late}',
                        tone: AppBadgeTone.warning,
                      ),
                    if (l.absent > 0)
                      AppStatusBadge(
                        label: 'Absent ${l.absent}',
                        tone: AppBadgeTone.error,
                      ),
                    if (l.excused > 0)
                      AppStatusBadge(
                        label: 'Excused ${l.excused}',
                        tone: AppBadgeTone.info,
                      ),
                    if (l.notRecorded > 0)
                      AppStatusBadge(
                        label: 'Not recorded ${l.notRecorded}',
                        tone: AppBadgeTone.neutral,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.s12),
          AppPrimaryButton(label: 'Open', onPressed: onOpen),
        ],
      ),
    );
  }
}

/// One lecture: scan, type a code, and the roster.
class _LectureView extends ConsumerWidget {
  const _LectureView({
    required this.center,
    required this.lecture,
    required this.onBack,
  });

  final CenterAccess center;
  final LectureRow lecture;
  final VoidCallback onBack;

  _LectureKey get _key => (
    centerId: center.centerId,
    periodId: lecture.periodId,
    date: _dateKey(lecture.date),
    start: lecture.start,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roster = ref.watch(rosterProvider(_key));
    final data = roster.value;
    final l = lecture;
    void refreshAll() {
      ref.invalidate(rosterProvider);
      ref.invalidate(lecturesProvider);
    }

    return PageBody(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back),
            label: const Text('All lectures'),
          ),
        ),
        Text(l.classTitle, style: context.appText.titleLarge),
        Text(
          '${fmtDate(l.date)} · ${l.start}–${l.end}'
          '${l.branch == null ? ' · Online' : ' · ${l.branch}'}',
          style: context.appText.bodyMedium.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        Wrap(
          spacing: AppSpacing.s12,
          runSpacing: AppSpacing.s8,
          children: [
            AppPrimaryButton(
              label: 'Scan tickets',
              icon: Icons.qr_code_scanner,
              onPressed: () => unawaited(
                showDialog<void>(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) => ScanDialog(
                    center: center,
                    lecture: lecture,
                    onChanged: refreshAll,
                  ),
                ),
              ),
            ),
            AppSecondaryButton(
              label: 'Type a ticket code',
              icon: Icons.keyboard_outlined,
              onPressed: () => unawaited(
                showDialog<void>(
                  context: context,
                  builder: (_) => CodeDialog(
                    center: center,
                    lecture: lecture,
                    onChanged: refreshAll,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s16),
        if (data == null && roster.hasError)
          AppStateView(
            icon: Icons.cloud_off_outlined,
            title: 'We couldn\'t load the students',
            message: 'Check your connection and try again.',
            actionLabel: 'Try again',
            onAction: () => ref.invalidate(rosterProvider(_key)),
          )
        else if (data == null)
          const Center(child: CircularProgressIndicator())
        else if (data.isEmpty)
          const AppStateView(
            icon: Icons.groups_outlined,
            title: 'No confirmed bookings',
            message: 'Students appear here once their booking is confirmed.',
          )
        else ...[
          Text(
            '${data.where((s) => s.attendance != null && (s.attendance!.status == 'present' || s.attendance!.status == 'late')).length} '
            'of ${data.length} checked in',
            style: context.appText.labelLarge,
          ),
          const SizedBox(height: AppSpacing.s8),
          for (final s in data) ...[
            _StudentRow(
              center: center,
              lecture: lecture,
              student: s,
              onChanged: refreshAll,
            ),
            const SizedBox(height: AppSpacing.s8),
          ],
        ],
      ],
    );
  }
}

class _StudentRow extends ConsumerWidget {
  const _StudentRow({
    required this.center,
    required this.lecture,
    required this.student,
    required this.onChanged,
  });

  final CenterAccess center;
  final LectureRow lecture;
  final RosterStudent student;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = student;
    final a = s.attendance;
    return AppCard(
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.s12,
        runSpacing: AppSpacing.s8,
        children: [
          SizedBox(
            width: 240,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.name, style: context.appText.titleMedium),
                if (s.grade != null)
                  Text(
                    s.grade!,
                    style: context.appText.caption.copyWith(
                      color: context.appColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            width: 220,
            child: a == null
                ? const AppStatusBadge(
                    label: 'Not recorded',
                    tone: AppBadgeTone.neutral,
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppStatusBadge(
                        label: statusLabel(a.status),
                        tone: statusTone(a.status),
                      ),
                      Text(
                        '${methodLabel(a.method)} · ${fmtInstant(a.at)}',
                        style: context.appText.caption.copyWith(
                          color: context.appColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
          ),
          SizedBox(
            width: 260,
            child: Text(
              paymentLine(s.payment),
              style: context.appText.bodyMedium,
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Mark attendance',
            onSelected: (status) => unawaited(_mark(context, ref, status)),
            itemBuilder: (_) => [
              for (final st in const ['present', 'late', 'absent', 'excused'])
                PopupMenuItem(
                  value: st,
                  enabled: a?.status != st,
                  child: Text('Mark ${statusLabel(st).toLowerCase()}'),
                ),
            ],
            child: const AppSecondaryButtonLook(label: 'Mark…'),
          ),
          AppSecondaryButton(
            label: 'Cash',
            icon: Icons.payments_outlined,
            onPressed: () => unawaited(
              showDialog<void>(
                context: context,
                builder: (_) => CashDialog(
                  center: center,
                  bookingId: s.bookingId,
                  studentName: s.name,
                  onChanged: onChanged,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _mark(BuildContext context, WidgetRef ref, String status) async {
    final reason = await showReasonDialog(
      context: context,
      title: '${student.name}: mark ${statusLabel(status).toLowerCase()}',
      explanation:
          'Tickets are the proof of attendance. A change made by hand is '
          'kept in the history with who made it and why.',
      fieldLabel: 'Reason',
      confirmLabel: 'Save',
      destructive: false,
    );
    if (reason == null || !context.mounted) return;
    final r = await ref
        .read(attendanceRepositoryProvider)
        .setAttendance(
          center.centerId,
          bookingId: student.bookingId,
          lecture: lecture,
          status: status,
          reason: reason,
        );
    if (!context.mounted) return;
    showDecisionMessage(context, ok: r.ok, message: r.message);
    if (r.ok) onChanged();
  }
}

/// A button-shaped label for a PopupMenuButton child.
class AppSecondaryButtonLook extends StatelessWidget {
  const AppSecondaryButtonLook({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 44, minWidth: 96),
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      border: Border.all(color: Theme.of(context).colorScheme.primary),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      label,
      style: context.appText.labelLarge.copyWith(
        color: Theme.of(context).colorScheme.primary,
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Scan result
// ---------------------------------------------------------------------------

/// The big answer after a scan or a typed code.
class ScanResultCard extends StatelessWidget {
  const ScanResultCard({required this.outcome, this.onCash, super.key});

  final ScanOutcome outcome;

  /// Opens the cash dialog for the student (when something is still due).
  final VoidCallback? onCash;

  @override
  Widget build(BuildContext context) {
    final o = outcome;
    final (title, tone, icon) = switch (o.kind) {
      ScanKind.ready => (
        'Confirm check-in',
        AppBannerTone.info,
        Icons.how_to_reg_outlined,
      ),
      ScanKind.checkedIn => (
        o.status == 'late' ? 'Checked in (late)' : 'Checked in',
        AppBannerTone.success,
        Icons.check_circle_outline,
      ),
      ScanKind.alreadyCheckedIn => (
        'Already checked in',
        AppBannerTone.warning,
        Icons.history_toggle_off,
      ),
      ScanKind.refused => (
        'Not accepted',
        AppBannerTone.error,
        Icons.block_outlined,
      ),
    };
    final colors = context.appColors;
    final p = o.payment;
    return Semantics(
      liveRegion: true,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  icon,
                  color: switch (tone) {
                    AppBannerTone.info => Theme.of(context).colorScheme.primary,
                    AppBannerTone.success => colors.success,
                    AppBannerTone.warning => context.appColors.warning,
                    _ => Theme.of(context).colorScheme.error,
                  },
                ),
                const SizedBox(width: AppSpacing.s8),
                Text(title, style: context.appText.titleMedium),
              ],
            ),
            if (o.studentName != null) ...[
              const SizedBox(height: AppSpacing.s8),
              Text(o.studentName!, style: context.appText.titleLarge),
              if (o.classTitle != null) Text(o.classTitle!),
            ],
            if (o.kind == ScanKind.ready) ...[
              const SizedBox(height: AppSpacing.s8),
              Text(
                'Will be recorded as '
                '${o.status == 'late' ? 'late' : 'present'}. Nothing is '
                'recorded until you confirm.',
              ),
              if (o.wasMarked != null)
                Text(
                  'Currently marked ${statusLabel(o.wasMarked!).toLowerCase()}'
                  '; confirming corrects it (kept in the history).',
                ),
            ],
            if (o.kind == ScanKind.alreadyCheckedIn && o.checkedInAt != null)
              Text(
                'First checked in at ${fmtInstant(o.checkedInAt!)}'
                '${o.method == null ? '' : ' (${methodLabel(o.method!)})'}.',
              ),
            if (o.kind == ScanKind.refused) ...[
              const SizedBox(height: AppSpacing.s8),
              Text(o.message),
            ],
            if (o.ok && p != null) ...[
              const SizedBox(height: AppSpacing.s8),
              Text(
                p.settled
                    ? 'Cash: paid in full.'
                    : p.paidPiasters > 0
                    ? 'Cash: ${Money.piasters(p.duePiasters)} still due.'
                    : 'Cash: ${Money.piasters(p.duePiasters)} due (none recorded).',
                style: context.appText.bodyMedium,
              ),
              if (!p.settled && onCash != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.s8),
                  child: AppSecondaryButton(
                    label: 'Record cash',
                    icon: Icons.payments_outlined,
                    onPressed: onCash,
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Camera scanner
// ---------------------------------------------------------------------------

/// The camera and the last answer. Stays open for the next student.
class ScanDialog extends ConsumerStatefulWidget {
  const ScanDialog({
    required this.center,
    required this.lecture,
    required this.onChanged,
    super.key,
  });

  final CenterAccess center;

  /// The lecture this scanner is open on: the server refuses tickets of any
  /// other lecture or branch.
  final LectureRow lecture;
  final VoidCallback onChanged;

  @override
  ConsumerState<ScanDialog> createState() => _ScanDialogState();
}

class _ScanDialogState extends ConsumerState<ScanDialog> {
  ScanOutcome? _outcome;

  /// A ticket the server accepted for checking in, waiting for the staff
  /// member's confirmation. Nothing is recorded until then.
  ScanOutcome? _pending;
  String? _pendingCode;
  String? _problem;
  String? _failure;
  bool _busy = false;
  String? _lastCode;
  DateTime? _lastAt;

  Future<void> _onCode(String code) async {
    final now = ref.read(clockProvider).now();
    // The same QR is read many times a second: handle it once. While a ticket
    // waits for confirmation the camera is ignored.
    if (_busy ||
        _pending != null ||
        (code == _lastCode &&
            _lastAt != null &&
            now.difference(_lastAt!) < const Duration(seconds: 5))) {
      return;
    }
    _busy = true;
    _lastCode = code;
    _lastAt = now;
    final r = await ref
        .read(attendanceRepositoryProvider)
        .scan(widget.center.centerId, code, lecture: widget.lecture);
    if (!mounted) return;
    setState(() {
      _busy = false;
      switch (r) {
        case Ok(:final value) when value.kind == ScanKind.ready:
          _pending = value;
          _pendingCode = code;
          _outcome = null;
          _failure = null;
        case Ok(:final value):
          _outcome = value;
          _failure = null;
        case Err(:final failure):
          _outcome = null;
          _failure = _offlineMessage(failure);
      }
    });
  }

  String _offlineMessage(Failure failure) => failure is OfflineFailure
      ? "You're offline. Nothing was recorded; scan again when you are back "
            'online.'
      : 'Something went wrong. Nothing was recorded; scan again.';

  /// The staff member confirmed: now, and only now, attendance is recorded.
  Future<void> _confirm() async {
    final code = _pendingCode;
    if (_busy || code == null) return;
    setState(() => _busy = true);
    final r = await ref
        .read(attendanceRepositoryProvider)
        .scan(
          widget.center.centerId,
          code,
          lecture: widget.lecture,
          confirm: _pending?.confirm,
        );
    if (!mounted) return;
    setState(() {
      _busy = false;
      switch (r) {
        case Ok(:final value):
          _outcome = value;
          _pending = null;
          _pendingCode = null;
          _failure = null;
          // A refused confirmation (it ran out): the same ticket can be read
          // again at once.
          if (!value.ok) _lastAt = null;
        case Err(:final failure):
          // Not recorded: keep the ticket on screen so the staff member can
          // confirm again or cancel.
          _failure = _offlineMessage(failure);
      }
    });
    widget.onChanged();
  }

  void _cancel() => setState(() {
    _pending = null;
    _pendingCode = null;
    _outcome = null;
    _failure = null;
    _lastAt = null;
  });

  @override
  Widget build(BuildContext context) {
    final scanner = ref.read(qrScannerProvider);
    final o = _outcome;
    return AlertDialog(
      title: const Text('Scan tickets'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Hold the student\'s ticket QR in front of the camera. The '
                'answer appears below; keep this open for the next student.',
                style: context.appText.bodyMedium.copyWith(
                  color: context.appColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              if (_problem != null)
                AppMessageBanner(
                  message: '$_problem You can still use "Type a ticket code".',
                  tone: AppBannerTone.error,
                )
              else
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    height: 300,
                    child: scanner.view(
                      onCode: (c) => unawaited(_onCode(c)),
                      onProblem: (m) {
                        if (mounted) setState(() => _problem = m);
                      },
                    ),
                  ),
                ),
              const SizedBox(height: AppSpacing.s12),
              if (_failure != null)
                AppMessageBanner(message: _failure!, tone: AppBannerTone.error),
              if (_pending != null) ...[
                ScanResultCard(outcome: _pending!),
                const SizedBox(height: AppSpacing.s8),
                Wrap(
                  spacing: AppSpacing.s8,
                  runSpacing: AppSpacing.s8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton(
                      onPressed: _busy ? null : () => unawaited(_confirm()),
                      child: const Text('Confirm check-in'),
                    ),
                    TextButton(
                      onPressed: _busy ? null : _cancel,
                      child: const Text('Not this student'),
                    ),
                  ],
                ),
              ] else if (o != null)
                ScanResultCard(
                  outcome: o,
                  onCash: o.bookingId == null || !o.ok
                      ? null
                      : () => unawaited(
                          showDialog<void>(
                            context: context,
                            builder: (_) => CashDialog(
                              center: widget.center,
                              bookingId: o.bookingId!,
                              studentName: o.studentName ?? 'Student',
                              onChanged: widget.onChanged,
                            ),
                          ),
                        ),
                )
              else if (_failure == null && _problem == null)
                Text(
                  _busy ? 'Checking the ticket…' : 'Waiting for a ticket…',
                  style: context.appText.bodyMedium,
                ),
            ],
          ),
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Done'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Typed code
// ---------------------------------------------------------------------------

/// The fallback when the camera cannot read a ticket: the student reads out the
/// 8-character code under their QR. It is checked by the server for this
/// lecture only, and too many wrong tries are blocked.
class CodeDialog extends ConsumerStatefulWidget {
  const CodeDialog({
    required this.center,
    required this.lecture,
    required this.onChanged,
    super.key,
  });

  final CenterAccess center;
  final LectureRow lecture;
  final VoidCallback onChanged;

  @override
  ConsumerState<CodeDialog> createState() => _CodeDialogState();
}

class _CodeDialogState extends ConsumerState<CodeDialog> {
  final _code = TextEditingController();
  ScanOutcome? _outcome;

  /// A code the server accepted, waiting for the staff member's confirmation
  /// (nothing is recorded before it).
  ScanOutcome? _pending;
  String? _pendingCode;
  String? _failure;
  bool _busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  String _offlineMessage(Failure failure) => failure is OfflineFailure
      ? "You're offline. Nothing was recorded."
      : 'Something went wrong. Nothing was recorded.';

  /// Looks the code up: nothing is recorded.
  Future<void> _find() async {
    if (_busy || _code.text.trim().isEmpty) return;
    setState(() => _busy = true);
    final code = _code.text;
    final r = await ref
        .read(attendanceRepositoryProvider)
        .verifyCode(widget.center.centerId, widget.lecture, code);
    if (!mounted) return;
    setState(() {
      _busy = false;
      switch (r) {
        case Ok(:final value) when value.kind == ScanKind.ready:
          _pending = value;
          _pendingCode = code;
          _outcome = null;
          _failure = null;
        case Ok(:final value):
          _outcome = value;
          _pending = null;
          _failure = null;
        case Err(:final failure):
          _failure = _offlineMessage(failure);
      }
    });
  }

  /// The staff member confirmed: now attendance is recorded.
  Future<void> _confirm() async {
    final code = _pendingCode;
    if (_busy || code == null) return;
    setState(() => _busy = true);
    final r = await ref
        .read(attendanceRepositoryProvider)
        .verifyCode(
          widget.center.centerId,
          widget.lecture,
          code,
          confirm: _pending?.confirm,
        );
    if (!mounted) return;
    setState(() {
      _busy = false;
      switch (r) {
        case Ok(:final value):
          _outcome = value;
          _pending = null;
          _pendingCode = null;
          _failure = null;
          if (value.ok) _code.clear();
        case Err(:final failure):
          _failure = _offlineMessage(failure);
      }
    });
    widget.onChanged();
  }

  void _cancel() => setState(() {
    _pending = null;
    _pendingCode = null;
    _outcome = null;
    _failure = null;
  });

  @override
  Widget build(BuildContext context) {
    final o = _outcome;
    return AlertDialog(
      title: const Text('Type a ticket code'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Ask the student to open their ticket and read the code under '
                'the QR (like K7QM-2XPR). It changes every minute.',
                style: context.appText.bodyMedium.copyWith(
                  color: context.appColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              TextField(
                controller: _code,
                autofocus: true,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(labelText: 'Ticket code'),
                enabled: _pending == null,
                onSubmitted: (_) => unawaited(_find()),
              ),
              const SizedBox(height: AppSpacing.s12),
              if (_failure != null)
                AppMessageBanner(message: _failure!, tone: AppBannerTone.error),
              if (_pending != null) ...[
                ScanResultCard(outcome: _pending!),
                const SizedBox(height: AppSpacing.s8),
                Wrap(
                  spacing: AppSpacing.s8,
                  runSpacing: AppSpacing.s8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton(
                      onPressed: _busy ? null : () => unawaited(_confirm()),
                      child: const Text('Confirm check-in'),
                    ),
                    TextButton(
                      onPressed: _busy ? null : _cancel,
                      child: const Text('Not this student'),
                    ),
                  ],
                ),
              ] else if (o != null)
                ScanResultCard(
                  outcome: o,
                  onCash: o.bookingId == null || !o.ok
                      ? null
                      : () => unawaited(
                          showDialog<void>(
                            context: context,
                            builder: (_) => CashDialog(
                              center: widget.center,
                              bookingId: o.bookingId!,
                              studentName: o.studentName ?? 'Student',
                              onChanged: widget.onChanged,
                            ),
                          ),
                        ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        if (_pending == null)
          FilledButton(
            onPressed: _busy ? null : () => unawaited(_find()),
            child: const Text('Find ticket'),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Cash
// ---------------------------------------------------------------------------

/// Cash received at the center for one booking. A record kept by the center:
/// nothing is charged or sent, and it never changes attendance.
class CashDialog extends ConsumerStatefulWidget {
  const CashDialog({
    required this.center,
    required this.bookingId,
    required this.studentName,
    required this.onChanged,
    super.key,
  });

  final CenterAccess center;
  final String bookingId;
  final String studentName;
  final VoidCallback onChanged;

  @override
  ConsumerState<CashDialog> createState() => _CashDialogState();
}

class _CashDialogState extends ConsumerState<CashDialog> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  List<ReceiptRow>? _receipts;
  String? _error;
  bool _busy = false;
  late final String _key;

  @override
  void initState() {
    super.initState();
    // One key per dialog: pressing Save twice (or a retry) is one receipt.
    _key =
        'cash-${ref.read(clockProvider).now().microsecondsSinceEpoch}-'
        '${Random.secure().nextInt(1 << 30)}';
    unawaited(_load());
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final r = await ref
        .read(attendanceRepositoryProvider)
        .receipts(widget.center.centerId, widget.bookingId);
    if (!mounted) return;
    setState(() => _receipts = r is Ok<List<ReceiptRow>> ? r.value : const []);
  }

  /// "800" or "800.50" → piasters; null when it is not an amount.
  int? _piasters(String text) {
    final t = text.trim().replaceAll(',', '.');
    if (!RegExp(r'^\d{1,7}(\.\d{1,2})?$').hasMatch(t)) return null;
    return (double.parse(t) * 100).round();
  }

  Future<void> _save() async {
    final amount = _piasters(_amount.text);
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Enter an amount, for example 800 or 800.50.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await ref
        .read(attendanceRepositoryProvider)
        .recordCash(
          widget.center.centerId,
          bookingId: widget.bookingId,
          amountPiasters: amount,
          note: _note.text,
          key: _key,
        );
    if (!mounted) return;
    if (r.ok) {
      widget.onChanged();
      Navigator.of(context).pop();
      showDecisionMessage(context, ok: true, message: r.message);
    } else {
      setState(() {
        _busy = false;
        _error = r.message;
      });
    }
  }

  Future<void> _void(ReceiptRow receipt) async {
    final reason = await showReasonDialog(
      context: context,
      title: 'Cancel this receipt?',
      explanation:
          '${Money.piasters(receipt.amountPiasters)} was recorded for '
          '${widget.studentName}. The receipt stays in the history as '
          'canceled.',
      fieldLabel: 'Reason',
      confirmLabel: 'Cancel receipt',
    );
    if (reason == null || !mounted) return;
    final r = await ref
        .read(attendanceRepositoryProvider)
        .voidCash(
          widget.center.centerId,
          paymentId: receipt.id,
          reason: reason,
        );
    if (!mounted) return;
    showDecisionMessage(context, ok: r.ok, message: r.message);
    if (r.ok) {
      widget.onChanged();
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final receipts = _receipts;
    final isOwner = widget.center.role == 'center_owner';
    return AlertDialog(
      title: Text('Cash: ${widget.studentName}'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Record cash the student paid at the center (Egyptian pounds). '
                'Thanawia collects no money: this is the center\'s own record '
                'and it does not change attendance.',
                style: context.appText.bodyMedium.copyWith(
                  color: context.appColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              TextField(
                controller: _amount,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Amount received (EGP)',
                ),
              ),
              const SizedBox(height: AppSpacing.s8),
              TextField(
                controller: _note,
                maxLength: 200,
                decoration: const InputDecoration(labelText: 'Note (optional)'),
              ),
              if (_error != null)
                AppMessageBanner(message: _error!, tone: AppBannerTone.error),
              const SizedBox(height: AppSpacing.s8),
              Text('Receipts', style: context.appText.labelLarge),
              if (receipts == null)
                const Padding(
                  padding: EdgeInsets.all(AppSpacing.s8),
                  child: LinearProgressIndicator(),
                )
              else if (receipts.isEmpty)
                Text('None yet.', style: context.appText.bodyMedium)
              else
                for (final r in receipts)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(
                      '${Money.piasters(r.amountPiasters)}'
                      '${r.voided ? ' (canceled)' : ''}',
                      style: r.voided
                          ? const TextStyle(
                              decoration: TextDecoration.lineThrough,
                            )
                          : null,
                    ),
                    subtitle: Text(
                      '${fmtInstant(r.at)}${r.recordedBy == null ? '' : ' · ${r.recordedBy}'}'
                      '${r.note == null ? '' : ' · ${r.note}'}'
                      '${r.voidReason == null ? '' : ' · canceled: ${r.voidReason}'}',
                    ),
                    trailing: !r.voided && isOwner
                        ? TextButton(
                            onPressed: () => unawaited(_void(r)),
                            child: const Text('Cancel'),
                          )
                        : null,
                  ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        FilledButton(
          onPressed: _busy ? null : () => unawaited(_save()),
          child: const Text('Record cash'),
        ),
      ],
    );
  }
}
