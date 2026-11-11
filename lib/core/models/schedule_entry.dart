/// Days of the Egyptian school week, starting on Saturday.
enum DayOfWeek {
  saturday,
  sunday,
  monday,
  tuesday,
  wednesday,
  thursday,
  friday,
}

/// A wall-clock time without a date, 24-hour.
class ClockTime implements Comparable<ClockTime> {
  const ClockTime(this.hour, this.minute)
    : assert(hour >= 0 && hour < 24),
      assert(minute >= 0 && minute < 60);

  final int hour;
  final int minute;

  int get totalMinutes => hour * 60 + minute;

  /// Formats as `6:00 PM`.
  String format() {
    final suffix = hour < 12 ? 'AM' : 'PM';
    final h12 = hour % 12 == 0 ? 12 : hour % 12;
    final mm = minute.toString().padLeft(2, '0');
    return '$h12:$mm $suffix';
  }

  @override
  int compareTo(ClockTime other) => totalMinutes.compareTo(other.totalMinutes);

  @override
  bool operator ==(Object other) =>
      other is ClockTime && other.hour == hour && other.minute == minute;

  @override
  int get hashCode => Object.hash(hour, minute);

  @override
  String toString() => format();
}

enum ScheduleStatus { active, suspended }

/// A recurring weekly class slot for a teacher-branch assignment.
///
/// Entries expire: they are only shown between [startDate] and [endDate]
/// (inclusive, by calendar day) while [status] is active.
class ScheduleEntry {
  const ScheduleEntry({
    required this.id,
    required this.assignmentId,
    required this.day,
    required this.startTime,
    required this.endTime,
    required this.startDate,
    required this.endDate,
    required this.lastUpdated,
    this.status = ScheduleStatus.active,
  });

  final String id;
  final String assignmentId;
  final DayOfWeek day;
  final ClockTime startTime;
  final ClockTime endTime;
  final DateTime startDate;
  final DateTime endDate;
  final DateTime lastUpdated;
  final ScheduleStatus status;

  /// True when the entry should be shown to students on [date].
  bool isCurrentOn(DateTime date) {
    if (status != ScheduleStatus.active) {
      return false;
    }
    final day = DateTime(date.year, date.month, date.day);
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final end = DateTime(endDate.year, endDate.month, endDate.day);
    return !day.isBefore(start) && !day.isAfter(end);
  }

  String get timeRange => '${startTime.format()} - ${endTime.format()}';

  @override
  bool operator ==(Object other) => other is ScheduleEntry && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'ScheduleEntry($id, $day $timeRange)';
}
