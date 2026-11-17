import 'package:thanawia/core/schedule_time.dart';

/// Proof that a piece of listing information was checked by staff on a given
/// date (PRD §9, FR-4).
///
/// Who verified it and from what source (in person, phone, official page,
/// teacher consent) are recorded on the server for staff only; the app needs
/// the date. "Last verified" dates shown on screens are derived from these
/// records, never stored separately (ADR-001).
final class Verification {
  const Verification(this.verifiedOn);

  final CalendarDate verifiedOn;

  @override
  bool operator ==(Object other) =>
      other is Verification && other.verifiedOn == verifiedOn;

  @override
  int get hashCode => verifiedOn.hashCode;

  @override
  String toString() => 'Verification($verifiedOn)';
}

/// The most recent date in [dates], ignoring `null`s; `null` if there is none.
CalendarDate? latestDate(Iterable<CalendarDate?> dates) {
  CalendarDate? latest;
  for (final date in dates) {
    if (date != null && (latest == null || date.isAfter(latest))) {
      latest = date;
    }
  }
  return latest;
}

/// The oldest date in [dates], ignoring `null`s; `null` if there is none.
CalendarDate? earliestDate(Iterable<CalendarDate?> dates) {
  CalendarDate? earliest;
  for (final date in dates) {
    if (date != null && (earliest == null || date.isBefore(earliest))) {
      earliest = date;
    }
  }
  return earliest;
}
