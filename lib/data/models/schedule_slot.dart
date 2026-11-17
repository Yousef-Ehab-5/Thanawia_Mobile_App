import 'package:thanawia/core/schedule_time.dart';

/// One weekly class time of an offering, e.g. Sunday 18:00–20:00 (Cairo time).
///
/// Slots may have effective dates; outside them a slot is not current and is
/// never shown (PRD FR-3, §9 "slots expire automatically").
final class ScheduleSlot implements Comparable<ScheduleSlot> {
  /// Throws [ArgumentError] unless [end] is after [start] (FR-3) and
  /// [validUntil] is not before [validFrom].
  ScheduleSlot({
    required this.day,
    required this.start,
    required this.end,
    this.validFrom,
    this.validUntil,
  }) {
    if (!end.isAfter(start)) {
      throw ArgumentError('A slot must end after it starts: $start–$end');
    }
    final from = validFrom;
    final until = validUntil;
    if (from != null && until != null && until.isBefore(from)) {
      throw ArgumentError('validUntil $until is before validFrom $from');
    }
  }

  final Weekday day;
  final ClockTime start;
  final ClockTime end;

  /// First day the slot applies; `null` = already in effect.
  final CalendarDate? validFrom;

  /// Last day the slot applies; `null` = no end date.
  final CalendarDate? validUntil;

  /// Whether the slot applies on [date] (today, from the injected clock).
  bool isCurrentOn(CalendarDate date) {
    final from = validFrom;
    final until = validUntil;
    return (from == null || !date.isBefore(from)) &&
        (until == null || !date.isAfter(until));
  }

  /// Saturday first, then by start time, then by end time (FR-3, P2-d).
  @override
  int compareTo(ScheduleSlot other) {
    final byDay = day.index.compareTo(other.day.index);
    if (byDay != 0) return byDay;
    final byStart = start.compareTo(other.start);
    if (byStart != 0) return byStart;
    return end.compareTo(other.end);
  }

  @override
  bool operator ==(Object other) =>
      other is ScheduleSlot &&
      other.day == day &&
      other.start == start &&
      other.end == end &&
      other.validFrom == validFrom &&
      other.validUntil == validUntil;

  @override
  int get hashCode => Object.hash(day, start, end, validFrom, validUntil);

  @override
  String toString() => 'ScheduleSlot(${day.name} $start–$end)';
}
