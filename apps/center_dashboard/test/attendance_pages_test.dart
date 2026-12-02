import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/demo/demo_booking_world.dart';
import 'package:thanawia/data/demo/demo_staff_repositories.dart';
import 'package:thanawia/data/infrastructure_providers.dart';

import 'package:thanawia_center_dashboard/app.dart';
import 'package:thanawia_center_dashboard/data/account_repository.dart';
import 'package:thanawia_center_dashboard/data/attendance_repository.dart';
import 'package:thanawia_center_dashboard/data/center_management_repository.dart'
    show ManageResult;
import 'package:thanawia_center_dashboard/features/attendance/attendance_page.dart';
import 'package:thanawia_center_dashboard/features/attendance/ticket_scanner.dart';
import 'package:thanawia_center_dashboard/features/console/console_notifier.dart';
import 'package:thanawia_center_dashboard/features/shell/dashboard_shell.dart';
import 'package:thanawia_dashboard_kit/account_activation.dart';

// NO SERVER, NO CAMERA: the Check-in section over an in-memory fake of the
// server functions and a fake camera. Whether a ticket is valid is the server's
// decision (supabase/tests/tickets_attendance_test.sql); here: what the person
// at the door sees and which calls the screens make.

final class _Accounts implements DashboardAccountRepository {
  _Accounts(this.role);

  final String role;

  @override
  Future<ActivationResult> activate(ActivationForm form) async =>
      const ActivationResult.refused('Not used in this test.');

  @override
  String? get accountId => 'account-1';

  @override
  String? get email => 'staff@example.test';

  @override
  Stream<String?> accountChanges() => Stream.value('account-1');

  @override
  Future<SignInOutcome> signIn(String email, String password) async =>
      SignInOutcome.signedIn;

  @override
  Future<void> signOut() async {}

  @override
  Future<Result<List<CenterAccess>>> centerAccess() async => Ok([
    CenterAccess(centerId: 'center-a', centerName: 'Test Center A', role: role),
  ]);

  @override
  Future<JoinOutcome> acceptInvitation(String code) async =>
      const JoinOutcome.refused(invalidInvitationMessage);
}

/// A camera that "reads" the codes a test pushes.
final class _FakeScanner implements QrScanner {
  void Function(String code)? push;
  String? problem;

  @override
  Widget view({
    required void Function(String code) onCode,
    required void Function(String message) onProblem,
  }) {
    push = onCode;
    final message = problem;
    if (message != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => onProblem(message));
    }
    return const ColoredBox(
      color: Colors.black,
      child: Center(child: Text('camera preview')),
    );
  }
}

final class _FakeAttendance implements AttendanceRepository {
  final List<String> calls = [];
  final students = <RosterStudent>[
    const RosterStudent(
      bookingId: 'b-sara',
      name: 'Sara Hassan',
      grade: 'Secondary 3',
      attendance: null,
      payment: PaymentSummary(
        status: 'not_applicable',
        pricePiasters: 80000,
        paidPiasters: 0,
        duePiasters: 80000,
      ),
    ),
    const RosterStudent(
      bookingId: 'b-omar',
      name: 'Omar Adel',
      grade: 'Secondary 3',
      attendance: null,
      payment: PaymentSummary(
        status: 'received',
        pricePiasters: 80000,
        paidPiasters: 80000,
        duePiasters: 0,
      ),
    ),
  ];
  final receiptsOf = <String, List<ReceiptRow>>{};

  LectureRow lecture({int present = 0}) => LectureRow(
    periodId: 'period-1',
    classTitle: 'Physics · Mr. Test',
    teacher: 'Mr. Test',
    branch: 'Main',
    date: CalendarDate(2026, 11, 27),
    start: '12:00',
    end: '13:00',
    expected: students.length,
    present: students.where((s) => s.attendance?.status == 'present').length,
    late: students.where((s) => s.attendance?.status == 'late').length,
    absent: students.where((s) => s.attendance?.status == 'absent').length,
    excused: students.where((s) => s.attendance?.status == 'excused').length,
  );

  void _mark(String bookingId, String status, String method) {
    final i = students.indexWhere((s) => s.bookingId == bookingId);
    final s = students[i];
    students[i] = RosterStudent(
      bookingId: s.bookingId,
      name: s.name,
      grade: s.grade,
      attendance: AttendanceMark(
        status: status,
        method: method,
        at: DateTime.utc(2026, 11, 27, 10, 3),
        role: 'center_staff',
      ),
      payment: s.payment,
    );
  }

  @override
  Future<Result<List<LectureRow>>> lectures(
    String centerId,
    CalendarDate from,
    CalendarDate to,
  ) async => Ok([lecture()]);

  @override
  Future<Result<List<RosterStudent>>> roster(
    String centerId,
    LectureRow lecture,
  ) async => Ok(List.of(students));

  /// When set, every recording call fails like a lost connection (a preview
  /// still works): the screens must say nothing was recorded.
  Failure? recordFails;

  /// When true the server answers every confirmation as expired.
  bool confirmationExpired = false;

  ScanOutcome _scanOf(
    String name,
    String bookingId, {
    bool again = false,
    bool preview = false,
    String? confirm,
  }) {
    final s = students.firstWhere((x) => x.bookingId == bookingId);
    if (!again && !preview) _mark(bookingId, 'present', 'qr');
    return ScanOutcome(
      kind: again
          ? ScanKind.alreadyCheckedIn
          : preview
          ? ScanKind.ready
          : ScanKind.checkedIn,
      message: '',
      studentName: name,
      classTitle: 'Physics · Mr. Test',
      status: 'present',
      checkedInAt: DateTime.utc(2026, 11, 27, 10, 3),
      method: 'qr',
      payment: s.payment,
      bookingId: bookingId,
      confirm: preview ? confirm : null,
    );
  }

  @override
  Future<Result<ScanOutcome>> scan(
    String centerId,
    String token, {
    required LectureRow lecture,
    String? confirm,
  }) async {
    final record = confirm != null;
    calls.add(
      'scan:$token:${record ? 'record' : 'preview'}:${lecture.periodId}',
    );
    if (record && recordFails != null) return Err(recordFails!);
    if (record && confirmationExpired) {
      return Ok(
        ScanOutcome(
          kind: ScanKind.refused,
          reason: 'confirmation_expired',
          message: attendanceMessage('confirmation_expired'),
        ),
      );
    }
    if (record && confirm != 'CONF-$token') {
      return Ok(
        ScanOutcome(
          kind: ScanKind.refused,
          reason: 'confirmation_invalid',
          message: attendanceMessage('confirmation_invalid'),
        ),
      );
    }
    switch (token) {
      case 'TQ1.sara':
        final done = students
            .firstWhere((s) => s.bookingId == 'b-sara')
            .attendance;
        return Ok(
          _scanOf(
            'Sara Hassan',
            'b-sara',
            again: done != null,
            preview: !record,
            confirm: 'CONF-$token',
          ),
        );
      case 'TQ1.other':
        return const Ok(
          ScanOutcome(
            kind: ScanKind.refused,
            reason: 'wrong_lecture',
            message:
                'This ticket is for Maths · Branch Two, 2026-11-27 at 12:00, '
                'not this lecture. Nothing was recorded.',
          ),
        );
      case 'TQ1.old':
        return Ok(
          ScanOutcome(
            kind: ScanKind.refused,
            reason: 'expired',
            message: attendanceMessage('expired'),
          ),
        );
      default:
        return Ok(
          ScanOutcome(
            kind: ScanKind.refused,
            reason: 'invalid',
            message: attendanceMessage('invalid'),
          ),
        );
    }
  }

  @override
  Future<Result<ScanOutcome>> verifyCode(
    String centerId,
    LectureRow lecture,
    String code, {
    String? confirm,
  }) async {
    final record = confirm != null;
    calls.add('code:$code:${record ? 'record' : 'preview'}');
    if (record && recordFails != null) return Err(recordFails!);
    if (code.replaceAll('-', '').toUpperCase() == 'K7QM2XPR') {
      return Ok(
        _scanOf(
          'Sara Hassan',
          'b-sara',
          preview: !record,
          confirm: 'CONF-code-${code.toLowerCase()}',
        ),
      );
    }
    return Ok(
      ScanOutcome(
        kind: ScanKind.refused,
        reason: 'code_wrong',
        message: attendanceMessage('code_wrong'),
      ),
    );
  }

  @override
  Future<ManageResult> setAttendance(
    String centerId, {
    required String bookingId,
    required LectureRow lecture,
    required String status,
    required String reason,
  }) async {
    calls.add('mark:$bookingId:$status:$reason');
    _mark(bookingId, status, 'manual');
    return const ManageResult(true, 'Attendance saved.');
  }

  @override
  Future<ManageResult> recordCash(
    String centerId, {
    required String bookingId,
    required int amountPiasters,
    required String? note,
    required String key,
  }) async {
    calls.add('cash:$bookingId:$amountPiasters:${note ?? ''}');
    expect(key.length, greaterThanOrEqualTo(8));
    final i = students.indexWhere((s) => s.bookingId == bookingId);
    final s = students[i];
    final paid = s.payment.paidPiasters + amountPiasters;
    students[i] = RosterStudent(
      bookingId: s.bookingId,
      name: s.name,
      grade: s.grade,
      attendance: s.attendance,
      payment: PaymentSummary(
        status: paid >= s.payment.pricePiasters ? 'received' : 'partial',
        pricePiasters: s.payment.pricePiasters,
        paidPiasters: paid,
        duePiasters: (s.payment.pricePiasters - paid).clamp(0, 1 << 30),
      ),
    );
    receiptsOf
        .putIfAbsent(bookingId, () => [])
        .add(
          ReceiptRow(
            id: 'r-${receiptsOf[bookingId]?.length ?? 0}',
            amountPiasters: amountPiasters,
            note: note,
            at: DateTime.utc(2026, 11, 27, 10, 5),
            recordedBy: 'staff@example.test',
            voided: false,
            voidReason: null,
          ),
        );
    return const ManageResult(true, 'Cash payment recorded.');
  }

  @override
  Future<ManageResult> voidCash(
    String centerId, {
    required String paymentId,
    required String reason,
  }) async {
    calls.add('void:$paymentId:$reason');
    return const ManageResult(true, 'The receipt is canceled.');
  }

  @override
  Future<Result<List<ReceiptRow>>> receipts(
    String centerId,
    String bookingId,
  ) async => Ok(receiptsOf[bookingId] ?? const []);
}

Future<void> _start(
  WidgetTester tester,
  _FakeAttendance fake,
  _FakeScanner scanner, {
  String role = 'center_staff',
}) async {
  tester.view.physicalSize = const Size(1500, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final world = DemoBookingWorld(
    clock: FixedClock(DateTime.utc(2026, 11, 27, 10)),
  );
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      clockProvider.overrideWithValue(world.clock),
      dashboardAccountRepositoryProvider.overrideWithValue(_Accounts(role)),
      staffRepositoryProvider.overrideWithValue(DemoStaffRepository(world)),
      consoleRefreshIntervalProvider.overrideWithValue(null),
      attendanceRefreshIntervalProvider.overrideWithValue(null),
      attendanceRepositoryProvider.overrideWithValue(fake),
      qrScannerProvider.overrideWithValue(scanner),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const CenterDashboardApp(),
    ),
  );
  await tester.pumpAndSettle();
  container
      .read(dashboardSectionProvider.notifier)
      .open(DashboardSection.attendance);
  await tester.pumpAndSettle();
}

Future<void> _openLecture(WidgetTester tester) async {
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'today\'s lectures show their counts; opening one lists students',
    (tester) async {
      final fake = _FakeAttendance();
      await _start(tester, fake, _FakeScanner());
      expect(find.text('Check-in'), findsWidgets);
      expect(find.text('Physics · Mr. Test'), findsOneWidget);
      expect(find.text('Expected 2'), findsOneWidget);
      expect(find.text('Not recorded 2'), findsOneWidget);
      await _openLecture(tester);
      expect(find.text('Sara Hassan'), findsOneWidget);
      expect(find.text('Omar Adel'), findsOneWidget);
      expect(find.text('0 of 2 checked in'), findsOneWidget);
      expect(find.text('Paid in cash (EGP 800)'), findsOneWidget);
      expect(find.text('No cash recorded (EGP 800)'), findsOneWidget);
    },
  );

  testWidgets(
    'a scan shows who it is and records nothing until the staff confirm',
    (tester) async {
      final fake = _FakeAttendance();
      final scanner = _FakeScanner();
      await _start(tester, fake, scanner);
      await _openLecture(tester);
      await tester.tap(find.text('Scan tickets'));
      await tester.pumpAndSettle();
      expect(find.text('camera preview'), findsOneWidget);
      expect(find.text('Waiting for a ticket…'), findsOneWidget);

      scanner.push!('TQ1.sara');
      await tester.pumpAndSettle();
      // Looked up for this lecture, not recorded.
      expect(fake.calls, ['scan:TQ1.sara:preview:period-1']);
      expect(find.text('Confirm check-in'), findsWidgets);
      expect(find.text('Sara Hassan'), findsWidgets);
      expect(
        find.textContaining('Nothing is recorded until you confirm'),
        findsOneWidget,
      );
      expect(
        fake.students.firstWhere((s) => s.bookingId == 'b-sara').attendance,
        isNull,
      );
      // While the ticket waits, the camera is ignored.
      scanner.push!('TQ1.old');
      await tester.pumpAndSettle();
      expect(fake.calls, hasLength(1));

      await tester.tap(find.widgetWithText(FilledButton, 'Confirm check-in'));
      await tester.pumpAndSettle();
      expect(fake.calls.last, 'scan:TQ1.sara:record:period-1');
      expect(find.text('Checked in'), findsOneWidget);
      expect(find.text('Cash: EGP 800 due (none recorded).'), findsOneWidget);
      expect(find.text('Record cash'), findsWidgets);
      expect(
        fake.students.firstWhere((s) => s.bookingId == 'b-sara').attendance,
        isNotNull,
      );
      // The same QR read again a moment later is not sent twice.
      scanner.push!('TQ1.sara');
      await tester.pumpAndSettle();
      expect(
        fake.calls.where((c) => c.startsWith('scan:TQ1.sara')),
        hasLength(2),
      );

      // Not a valid ticket, and an expired one: said in words.
      scanner.push!('hello');
      await tester.pumpAndSettle();
      expect(find.text('Not accepted'), findsOneWidget);
      expect(
        find.textContaining('not a valid Thanawia ticket'),
        findsOneWidget,
      );
      scanner.push!('TQ1.old');
      await tester.pumpAndSettle();
      expect(find.textContaining('has expired'), findsOneWidget);
    },
  );

  testWidgets('"Not this student" records nothing and the camera resumes', (
    tester,
  ) async {
    final fake = _FakeAttendance();
    final scanner = _FakeScanner();
    await _start(tester, fake, scanner);
    await _openLecture(tester);
    await tester.tap(find.text('Scan tickets'));
    await tester.pumpAndSettle();
    scanner.push!('TQ1.sara');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Not this student'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm check-in'), findsNothing);
    expect(find.text('Waiting for a ticket…'), findsOneWidget);
    expect(fake.calls, ['scan:TQ1.sara:preview:period-1']);
    expect(
      fake.students.firstWhere((s) => s.bookingId == 'b-sara').attendance,
      isNull,
    );
    // The same ticket can be read again at once.
    scanner.push!('TQ1.sara');
    await tester.pumpAndSettle();
    expect(find.text('Confirm check-in'), findsWidgets);
  });

  testWidgets('an expired confirmation records nothing and says so', (
    tester,
  ) async {
    final fake = _FakeAttendance()..confirmationExpired = true;
    final scanner = _FakeScanner();
    await _start(tester, fake, scanner);
    await _openLecture(tester);
    await tester.tap(find.text('Scan tickets'));
    await tester.pumpAndSettle();
    scanner.push!('TQ1.sara');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Confirm check-in'));
    await tester.pumpAndSettle();
    expect(find.textContaining('confirmation ran out'), findsOneWidget);
    expect(find.text('Checked in'), findsNothing);
    expect(
      fake.students.firstWhere((s) => s.bookingId == 'b-sara').attendance,
      isNull,
    );
    // Back to waiting: the same ticket can be looked up again.
    fake.confirmationExpired = false;
    scanner.push!('TQ1.sara');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Confirm check-in'));
    await tester.pumpAndSettle();
    expect(find.text('Checked in'), findsOneWidget);
  });

  testWidgets('a ticket of another lecture is refused with where it belongs', (
    tester,
  ) async {
    final fake = _FakeAttendance();
    final scanner = _FakeScanner();
    await _start(tester, fake, scanner);
    await _openLecture(tester);
    await tester.tap(find.text('Scan tickets'));
    await tester.pumpAndSettle();
    scanner.push!('TQ1.other');
    await tester.pumpAndSettle();
    expect(find.text('Not accepted'), findsOneWidget);
    expect(find.textContaining('Maths · Branch Two'), findsOneWidget);
    expect(find.textContaining('not this lecture'), findsOneWidget);
    expect(find.text('Confirm check-in'), findsNothing);
    expect(
      fake.students.every((s) => s.attendance == null || s.bookingId == 'b-x'),
      isTrue,
    );
  });

  testWidgets('offline: nothing is recorded and nothing looks recorded', (
    tester,
  ) async {
    final fake = _FakeAttendance()..recordFails = const OfflineFailure();
    final scanner = _FakeScanner();
    await _start(tester, fake, scanner);
    await _openLecture(tester);
    await tester.tap(find.text('Scan tickets'));
    await tester.pumpAndSettle();
    scanner.push!('TQ1.sara');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Confirm check-in'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining("You're offline. Nothing was recorded"),
      findsOneWidget,
    );
    // The ticket stays up for another try; no success is shown anywhere.
    expect(find.text('Checked in'), findsNothing);
    expect(find.text('Confirm check-in'), findsWidgets);
    expect(
      fake.students.firstWhere((s) => s.bookingId == 'b-sara').attendance,
      isNull,
    );
    // Back online: confirming works.
    fake.recordFails = null;
    await tester.tap(find.widgetWithText(FilledButton, 'Confirm check-in'));
    await tester.pumpAndSettle();
    expect(find.text('Checked in'), findsOneWidget);
  });

  testWidgets('a camera that cannot open points to the typed code', (
    tester,
  ) async {
    final scanner = _FakeScanner()..problem = 'The camera could not be opened.';
    await _start(tester, _FakeAttendance(), scanner);
    await _openLecture(tester);
    await tester.tap(find.text('Scan tickets'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('The camera could not be opened.'),
      findsOneWidget,
    );
    expect(find.textContaining('Type a ticket code'), findsWidgets);
  });

  testWidgets('typing the code finds the ticket; confirming records it', (
    tester,
  ) async {
    final fake = _FakeAttendance();
    await _start(tester, fake, _FakeScanner());
    await _openLecture(tester);
    await tester.tap(find.text('Type a ticket code'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'AAAA-BBBB');
    await tester.tap(find.widgetWithText(FilledButton, 'Find ticket'));
    await tester.pumpAndSettle();
    expect(find.text('Not accepted'), findsOneWidget);
    expect(find.textContaining('does not match a ticket'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'k7qm-2xpr');
    await tester.tap(find.widgetWithText(FilledButton, 'Find ticket'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm check-in'), findsWidgets);
    expect(
      fake.students.firstWhere((s) => s.bookingId == 'b-sara').attendance,
      isNull,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Confirm check-in'));
    await tester.pumpAndSettle();
    expect(find.text('Checked in'), findsOneWidget);
    expect(fake.calls, [
      'code:AAAA-BBBB:preview',
      'code:k7qm-2xpr:preview',
      'code:k7qm-2xpr:record',
    ]);
  });

  testWidgets('marking by hand asks for a reason and refreshes the row', (
    tester,
  ) async {
    final fake = _FakeAttendance();
    await _start(tester, fake, _FakeScanner());
    await _openLecture(tester);
    await tester.tap(find.text('Mark…').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark absent'));
    await tester.pumpAndSettle();
    // Nothing is sent without a reason.
    expect(fake.calls, isEmpty);
    await tester.enterText(find.byType(TextField), 'Did not come');
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, 'Save'));
    await tester.pumpAndSettle();
    expect(fake.calls, ['mark:b-sara:absent:Did not come']);
    expect(find.text('Absent'), findsWidgets);
    expect(find.textContaining('Marked by hand'), findsOneWidget);
  });

  testWidgets('cash is recorded apart from attendance', (tester) async {
    final fake = _FakeAttendance();
    await _start(tester, fake, _FakeScanner());
    await _openLecture(tester);
    await tester.tap(find.text('Cash').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Amount received (EGP)'),
      'abc',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Record cash'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Enter an amount'), findsOneWidget);
    expect(fake.calls, isEmpty);
    await tester.enterText(
      find.widgetWithText(TextField, 'Amount received (EGP)'),
      '300.50',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Note (optional)'),
      'First instalment',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Record cash'));
    await tester.pumpAndSettle();
    expect(fake.calls, ['cash:b-omar:30050:First instalment']);
    // Attendance did not change.
    expect(find.text('0 of 2 checked in'), findsOneWidget);
  });

  testWidgets('only an owner can cancel a receipt', (tester) async {
    for (final role in ['center_staff', 'center_owner']) {
      final fake = _FakeAttendance()
        ..receiptsOf['b-omar'] = [
          ReceiptRow(
            id: 'r-0',
            amountPiasters: 80000,
            note: null,
            at: DateTime.utc(2026, 11, 27, 9),
            recordedBy: 'staff@example.test',
            voided: false,
            voidReason: null,
          ),
        ];
      await _start(tester, fake, _FakeScanner(), role: role);
      await _openLecture(tester);
      await tester.tap(find.text('Cash').last);
      await tester.pumpAndSettle();
      expect(find.text('EGP 800'), findsWidgets);
      expect(
        find.widgetWithText(TextButton, 'Cancel'),
        role == 'center_owner' ? findsOneWidget : findsNothing,
      );
      await tester.pumpWidget(const SizedBox());
    }
  });
}
