import 'package:flutter_test/flutter_test.dart';

import 'package:thanawia_center_dashboard/data/center_management_repository.dart';
import 'package:thanawia_center_dashboard/features/schedule/schedule_week.dart';

ManagedClass _class(String id, String branch, List<PeriodRow> periods) =>
    ManagedClass(
      id: id,
      teacherId: 't',
      teacherName: 'Teacher',
      subjectId: 's',
      subjectName: 'Subject',
      branchId: branch,
      branchName: branch,
      groupLabel: null,
      status: 'published',
      pricePiasters: null,
      priceUnit: null,
      gradeIds: const [],
      times: const [],
      bookingsEnabled: false,
      periods: periods,
    );

PeriodRow _period(String id, List<(DateTime, String, String)> sessions) =>
    PeriodRow(
      id: id,
      label: id,
      kind: 'month',
      startsOn: sessions.first.$1,
      endsOn: sessions.last.$1,
      opensOn: sessions.first.$1,
      pricePiasters: 0,
      quota: 1,
      bookingsOpen: true,
      sessions: sessions,
    );

void main() {
  test('the week starts on Saturday', () {
    expect(weekStartOf(DateTime(2026, 11, 27)), DateTime(2026, 11, 21)); // Fri
    expect(weekStartOf(DateTime(2026, 11, 28)), DateTime(2026, 11, 28)); // Sat
    expect(weekStartOf(DateTime(2026, 11, 29)), DateTime(2026, 11, 28)); // Sun
    // Across a year.
    expect(weekStartOf(DateTime(2027, 1, 1)), DateTime(2026, 12, 26));
  });

  test('entries of one week, ordered, filtered by branch', () {
    final setup = CenterSetup(
      branches: const [],
      teachers: const [],
      subjects: const [],
      grades: const [],
      areas: const [],
      branchDetails: const [],
      classes: [
        _class('a', 'b1', [
          _period('p1', [
            (DateTime(2026, 11, 29), '18:00', '20:00'),
            (DateTime(2026, 12, 6), '18:00', '20:00'),
          ]),
        ]),
        _class('b', 'b2', [
          _period('p2', [
            (DateTime(2026, 11, 21), '09:00', '10:00'),
            (DateTime(2026, 11, 28), '16:00', '17:00'),
            (DateTime(2026, 11, 29), '09:00', '10:00'),
          ]),
        ]),
      ],
    );
    final week = weekEntries(setup, DateTime(2026, 11, 28));
    expect(
      [for (final e in week) '${e.date.day} ${e.start} ${e.item.id}'],
      ['28 16:00 b', '29 09:00 b', '29 18:00 a'],
    );
    final b1 = weekEntries(setup, DateTime(2026, 11, 28), branchId: 'b1');
    expect([for (final e in b1) e.item.id], ['a']);
    expect(classOfPeriod(setup, 'p2')?.id, 'b');
    expect(classOfPeriod(setup, 'nope'), isNull);
  });
}
