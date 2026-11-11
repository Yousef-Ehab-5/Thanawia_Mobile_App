import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/models/schedule_entry.dart';
import 'package:thanawia/features/schedules/data/demo_schedule_repository.dart';

ScheduleEntry _entry(
  String id, {
  required DateTime start,
  required DateTime end,
  DayOfWeek day = DayOfWeek.sunday,
  ClockTime startTime = const ClockTime(18, 0),
  ScheduleStatus status = ScheduleStatus.active,
}) => ScheduleEntry(
  id: id,
  assignmentId: 'a1',
  day: day,
  startTime: startTime,
  endTime: const ClockTime(20, 0),
  startDate: start,
  endDate: end,
  lastUpdated: DateTime(2026, 11, 1),
  status: status,
);

void main() {
  group('ScheduleEntry.isCurrentOn', () {
    final entry = _entry(
      'e',
      start: DateTime(2026, 9, 1),
      end: DateTime(2027, 5, 31),
    );

    test('is inclusive of start and end dates', () {
      expect(entry.isCurrentOn(DateTime(2026, 9, 1, 23, 59)), isTrue);
      expect(entry.isCurrentOn(DateTime(2027, 5, 31, 0, 1)), isTrue);
    });

    test('is false outside the date range', () {
      expect(entry.isCurrentOn(DateTime(2026, 8, 31)), isFalse);
      expect(entry.isCurrentOn(DateTime(2027, 6, 1)), isFalse);
    });

    test('is false when suspended even inside the range', () {
      final suspended = _entry(
        's',
        start: DateTime(2026, 9, 1),
        end: DateTime(2027, 5, 31),
        status: ScheduleStatus.suspended,
      );
      expect(suspended.isCurrentOn(DateTime(2026, 11, 11)), isFalse);
    });
  });

  group('DemoScheduleRepository.getCurrentEntries', () {
    test('drops expired and suspended entries from demo data', () async {
      final repo = DemoScheduleRepository();
      final entries = await repo.getCurrentEntries([
        'at01-b01',
        'at03-b01',
      ], asOf: DateTime(2026, 11, 11));
      expect(entries.any((e) => e.id.endsWith('-old')), isFalse);
      expect(entries.any((e) => e.id.endsWith('-paused')), isFalse);
      expect(entries, isNotEmpty);
    });

    test('returns nothing after the academic year ends', () async {
      final repo = DemoScheduleRepository();
      final entries = await repo.getCurrentEntries([
        'at01-b01',
      ], asOf: DateTime(2027, 7, 1));
      expect(entries, isEmpty);
    });

    test('sorts by day then start time', () async {
      final repo = DemoScheduleRepository(
        entries: [
          _entry(
            'late-sun',
            start: DateTime(2026),
            end: DateTime(2027),
            startTime: const ClockTime(19, 0),
          ),
          _entry(
            'mon',
            start: DateTime(2026),
            end: DateTime(2027),
            day: DayOfWeek.monday,
            startTime: const ClockTime(8, 0),
          ),
          _entry(
            'sat',
            start: DateTime(2026),
            end: DateTime(2027),
            day: DayOfWeek.saturday,
          ),
          _entry(
            'early-sun',
            start: DateTime(2026),
            end: DateTime(2027),
            startTime: const ClockTime(9, 0),
          ),
        ],
      );
      final entries = await repo.getCurrentEntries([
        'a1',
      ], asOf: DateTime(2026, 6, 1));
      expect(entries.map((e) => e.id), ['sat', 'early-sun', 'late-sun', 'mon']);
    });
  });

  test('ClockTime formats in 12-hour style', () {
    expect(const ClockTime(0, 0).format(), '12:00 AM');
    expect(const ClockTime(9, 5).format(), '9:05 AM');
    expect(const ClockTime(12, 0).format(), '12:00 PM');
    expect(const ClockTime(18, 30).format(), '6:30 PM');
  });
}
