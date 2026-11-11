import '../models/schedule_entry.dart';

/// Weekly schedule entries for the demo assignments.
///
/// The 2026/2027 academic year runs 1 Sep 2026 to 31 May 2027. One entry is
/// expired and one is suspended on purpose so expiry filtering is exercised.
final List<ScheduleEntry> demoSchedules = [
  _s('at01-b01', DayOfWeek.sunday, 18, 20),
  _s('at01-b01', DayOfWeek.tuesday, 18, 20),
  _s('at01-b04', DayOfWeek.monday, 17, 19),
  _s('at01-b04', DayOfWeek.thursday, 17, 19),
  _s('at02-b05', DayOfWeek.saturday, 16, 18),
  _s('at02-b05', DayOfWeek.wednesday, 16, 18),
  _s('at03-b01', DayOfWeek.monday, 19, 21),
  _s('at03-b06', DayOfWeek.saturday, 10, 12),
  _s('at04-b02', DayOfWeek.tuesday, 16, 18),
  _s('at05-b03', DayOfWeek.sunday, 15, 17),
  _s('at05-b05', DayOfWeek.monday, 15, 17),
  _s('at05-b07', DayOfWeek.wednesday, 15, 17),
  _s('at06-b02', DayOfWeek.thursday, 18, 20),
  _s('at07-b06', DayOfWeek.friday, 10, 12),
  _s('at09-b01', DayOfWeek.wednesday, 18, 20),
  _s('at09-b03', DayOfWeek.saturday, 13, 15),
  _s('at10-b04', DayOfWeek.sunday, 17, 19),
  _s('at11-b07', DayOfWeek.tuesday, 19, 21),
  _s('at12-b05', DayOfWeek.thursday, 14, 16),
  _s('at12-b05-s1', DayOfWeek.saturday, 14, 16),
  // Expired: last academic year. Must never appear in the student UI.
  _s(
    'at01-b01',
    DayOfWeek.thursday,
    18,
    20,
    start: DateTime(2025, 9, 1),
    end: DateTime(2026, 6, 30),
    suffix: 'old',
  ),
  // Suspended: must never appear in the student UI.
  _s(
    'at03-b01',
    DayOfWeek.wednesday,
    19,
    21,
    status: ScheduleStatus.suspended,
    suffix: 'paused',
  ),
];

int _counter = 0;

ScheduleEntry _s(
  String assignmentId,
  DayOfWeek day,
  int startHour,
  int endHour, {
  DateTime? start,
  DateTime? end,
  ScheduleStatus status = ScheduleStatus.active,
  String suffix = '',
}) {
  _counter += 1;
  final id =
      's${_counter.toString().padLeft(2, '0')}'
      '${suffix.isEmpty ? '' : '-$suffix'}';
  return ScheduleEntry(
    id: id,
    assignmentId: assignmentId,
    day: day,
    startTime: ClockTime(startHour, 0),
    endTime: ClockTime(endHour, 0),
    startDate: start ?? DateTime(2026, 9, 1),
    endDate: end ?? DateTime(2027, 5, 31),
    lastUpdated: DateTime(2026, 11, 1),
    status: status,
  );
}
