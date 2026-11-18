import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/models/area.dart';
import 'package:thanawia/data/models/grade.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/data/models/price.dart';
import 'package:thanawia/data/models/schedule_slot.dart';
import 'package:thanawia/data/models/verification.dart';

import '../helpers/display.dart';

// Formatting rules from the approved specs (S04 §10, S05 §4.6, S07 §4.3, §4.6,
// design system §7.12 and §10).

Price _price(int pounds, [PriceUnit unit = PriceUnit.perSession]) => Price(
  amount: Money.pounds(pounds),
  unit: unit,
  verification: Verification(CalendarDate(2026, 11, 10)),
);

Grade _grade(int level) =>
    Grade(id: GradeId('g$level'), name: 'Secondary $level', level: level);

void main() {
  final f = testFormatters;

  group('prices', () {
    test('an exact price per session', () {
      final price = f.offeringPrice(_price(200));
      expect(price.amount, 'EGP 200');
      expect(price.unit, '/ session');
      expect(price.semanticLabel, '200 Egyptian pounds per session');
      expect(
        price.bannerSemanticLabel,
        'Price: 200 Egyptian pounds per session',
      );
    });

    test('a monthly price, with thousands separated', () {
      final price = f.offeringPrice(_price(1250, PriceUnit.perMonth));
      expect(price.amount, 'EGP 1,250');
      expect(price.unit, '/ month');
      expect(price.semanticLabel, '1,250 Egyptian pounds per month');
    });

    test('"From" only when the prices differ (FR-2)', () {
      final same = f.price(PriceSummary.of([_price(200), _price(200)])!);
      expect(same.amount, 'EGP 200');
      final differ = f.price(PriceSummary.of([_price(250), _price(200)])!);
      expect(differ.amount, 'From EGP 200');
      expect(differ.semanticLabel, 'from 200 Egyptian pounds per session');
    });

    test('per-session prices win over monthly ones', () {
      final price = f.price(
        PriceSummary.of([_price(900, PriceUnit.perMonth), _price(250)])!,
      );
      expect(price.amount, 'EGP 250');
      expect(price.unit, '/ session');
    });
  });

  group('times', () {
    String range(int h1, int m1, int h2, int m2) =>
        f.timeRange(ClockTime(h1, m1), ClockTime(h2, m2));

    test('12-hour clock with one shared period', () {
      expect(range(18, 0, 20, 0), '6:00–8:00 PM');
      expect(range(14, 0, 16, 0), '2:00–4:00 PM');
      expect(range(20, 0, 21, 30), '8:00–9:30 PM');
      expect(range(9, 0, 10, 15), '9:00–10:15 AM');
    });

    test('both periods when a class crosses noon', () {
      expect(range(11, 0, 13, 0), '11:00 AM–1:00 PM');
    });

    test('noon and midnight read as 12', () {
      expect(range(12, 0, 13, 30), '12:00–1:30 PM');
      expect(range(0, 0, 1, 0), '12:00–1:00 AM');
    });

    test('a slot is "Day · time"', () {
      final slot = ScheduleSlot(
        day: Weekday.sunday,
        start: ClockTime(18),
        end: ClockTime(20),
      );
      expect(f.slotLabel(slot), 'Sunday · 6:00–8:00 PM');
    });

    test('all seven weekday names', () {
      expect(Weekday.values.map(f.weekday), [
        'Saturday',
        'Sunday',
        'Monday',
        'Tuesday',
        'Wednesday',
        'Thursday',
        'Friday',
      ]);
    });
  });

  group('dates', () {
    test('"9 Nov 2026" and the last-verified line', () {
      expect(f.date(CalendarDate(2026, 11, 9)), '9 Nov 2026');
      expect(f.date(CalendarDate(2027, 1, 15)), '15 Jan 2027');
      expect(
        f.lastVerified(CalendarDate(2026, 11, 5)),
        'Last verified 5 Nov 2026',
      );
    });
  });

  group('grades', () {
    test('one, two, a range, a list, or nothing', () {
      expect(f.gradesLabel([_grade(3)]), 'Secondary 3');
      expect(f.gradesLabel([_grade(2), _grade(3)]), 'Secondary 2 & 3');
      expect(f.gradesLabel([_grade(1), _grade(2), _grade(3)]), 'Secondary 1–3');
      expect(
        f.gradesLabel([_grade(1), _grade(3), _grade(4)]),
        'Secondary 1, 3, 4',
      );
      expect(f.gradesLabel(const []), isNull);
    });
  });

  group('areas, modes and counts', () {
    final shoubra = Area(
      id: const AreaId('shoubra'),
      name: 'Shoubra',
      governorate: 'Cairo',
      sortOrder: 1,
    );

    test('areas', () {
      expect(f.areaLabel(shoubra), 'Shoubra, Cairo');
      expect(f.areaWithMore(shoubra, 1), 'Shoubra, Cairo · +1 more');
      expect(f.areaWithMoreSpoken(shoubra, 1), 'Shoubra, Cairo and 1 more');
    });

    test('teaching modes', () {
      expect(f.modeLabel({TeachingMode.inPerson}), 'In-person');
      expect(f.modeLabel({TeachingMode.online}), 'Online');
      expect(
        f.modeLabel({TeachingMode.inPerson, TeachingMode.online}),
        'In-person & Online',
      );
      expect(
        f.modeSpoken({TeachingMode.inPerson, TeachingMode.online}),
        'In-person and Online',
      );
    });

    test('branch counts', () {
      expect(f.branchCount(1), '1 branch');
      expect(f.branchCount(2), '2 branches');
      expect(
        f.branchWithCount('Shoubra branch', 2),
        'Shoubra branch · 2 branches',
      );
      expect(f.branchWithCount('Shoubra branch', 1), 'Shoubra branch');
    });

    test('subject lines show three, then "+n more"', () {
      expect(f.subjectsLine(const []), isNull);
      expect(f.subjectsLine(['Physics']), 'Physics');
      expect(
        f.subjectsLine(['Physics', 'Math', 'English']),
        'Physics · Math · English',
      );
      expect(
        f.subjectsLine(['Physics', 'Chemistry', 'Math', 'English']),
        'Physics · Chemistry · Math · +1 more',
      );
    });
  });

  test('PriceDisplay has value equality', () {
    expect(f.offeringPrice(_price(200)), f.offeringPrice(_price(200)));
    expect(f.offeringPrice(_price(200)), isNot(f.offeringPrice(_price(250))));
  });
}
