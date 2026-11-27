import 'package:thanawia_center_dashboard/data/center_management_repository.dart';

// The center's lectures for one week, derived from the classes' booking
// periods (the same sessions the students' Schedule shows). Pure: no clock,
// no Flutter, so it is unit tested directly.

final class ScheduleEntry {
  const ScheduleEntry({
    required this.date,
    required this.start,
    required this.end,
    required this.item,
    required this.period,
  });

  final DateTime date;
  final String start;
  final String end;
  final ManagedClass item;
  final PeriodRow period;
}

/// The Saturday that starts the week of [day] (the Egyptian school week).
DateTime weekStartOf(DateTime day) {
  final d = DateTime(day.year, day.month, day.day);
  // DateTime.saturday == 6; days since the last Saturday.
  final back = (d.weekday - DateTime.saturday) % 7;
  return DateTime(d.year, d.month, d.day - back);
}

/// Every lecture from [weekStart] to the following Friday, ordered by day
/// and time; only [branchId]'s when given. Archived classes stay: their
/// booked students still attend the lectures already scheduled.
List<ScheduleEntry> weekEntries(
  CenterSetup setup,
  DateTime weekStart, {
  String? branchId,
}) {
  final end = DateTime(weekStart.year, weekStart.month, weekStart.day + 7);
  final out = <ScheduleEntry>[
    for (final c in setup.classes)
      if (branchId == null || c.branchId == branchId)
        for (final p in c.periods)
          for (final (date, start, finish) in p.sessions)
            if (!date.isBefore(weekStart) && date.isBefore(end))
              ScheduleEntry(
                date: date,
                start: start,
                end: finish,
                item: c,
                period: p,
              ),
  ];
  out.sort((a, b) {
    final d = a.date.compareTo(b.date);
    return d != 0 ? d : a.start.compareTo(b.start);
  });
  return out;
}

/// The class a session change belongs to, for the "Recent changes" list.
ManagedClass? classOfPeriod(CenterSetup setup, String periodId) {
  for (final c in setup.classes) {
    if (c.periods.any((p) => p.id == periodId)) return c;
  }
  return null;
}
