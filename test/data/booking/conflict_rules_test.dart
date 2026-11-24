import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/booking/conflict_rules.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/ids.dart';

// Two classes of different teachers: the same hours cannot both be booked;
// classes close together are allowed with a warning.

PeriodSession _session(
  int day,
  int startHour,
  int endHour, [
  int startMinute = 0,
  int endMinute = 0,
]) => PeriodSession(
  date: CalendarDate(2026, 12, day),
  start: ClockTime(startHour, startMinute),
  end: ClockTime(endHour, endMinute),
);

const _other = BookingId('other');

List<SessionConflict> _check(
  List<PeriodSession> mine,
  List<PeriodSession> theirs,
) => findConflicts(candidate: mine, held: [(_other, theirs)]);

void main() {
  test('the same hours on the same day is an overlap', () {
    final c = _check([_session(6, 16, 18)], [_session(6, 16, 18)]);
    expect(c.single.kind, ConflictKind.overlap);
  });

  test('partly overlapping hours is an overlap', () {
    final c = _check([_session(6, 16, 18)], [_session(6, 17, 19)]);
    expect(c.single.kind, ConflictKind.overlap);
  });

  test('different days never clash', () {
    expect(_check([_session(6, 16, 18)], [_session(7, 16, 18)]), isEmpty);
  });

  test('3 to 5 then 5 to 7 is back to back: allowed, with a warning', () {
    final c = _check([_session(6, 17, 19)], [_session(6, 15, 17)]);
    expect(c.single.kind, ConflictKind.backToBack);
    expect(c.single.otherIsFirst, isTrue);
  });

  test('the other class right after is back to back too', () {
    final c = _check([_session(6, 15, 17)], [_session(6, 17, 19)]);
    expect(c.single.kind, ConflictKind.backToBack);
    expect(c.single.otherIsFirst, isFalse);
  });

  test('a gap of an hour still warns, more than an hour does not', () {
    expect(_check([_session(6, 18, 19)], [_session(6, 16, 17)]), hasLength(1));
    expect(_check([_session(6, 18, 19, 1)], [_session(6, 16, 17)]), isEmpty);
  });

  test('overlaps are listed before warnings', () {
    final c = findConflicts(
      candidate: [_session(6, 17, 19), _session(8, 17, 19)],
      held: [
        (_other, [_session(6, 15, 17), _session(8, 18, 20)]),
      ],
    );
    expect(c.map((e) => e.kind), [
      ConflictKind.overlap,
      ConflictKind.backToBack,
    ]);
  });

  test('nothing held means nothing clashes', () {
    expect(findConflicts(candidate: [_session(6, 16, 18)], held: []), isEmpty);
  });
}
