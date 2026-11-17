import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/models/area.dart';
import 'package:thanawia/data/models/branch.dart';
import 'package:thanawia/data/models/contact_channel.dart';
import 'package:thanawia/data/models/education_center.dart';
import 'package:thanawia/data/models/grade.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/data/models/price.dart';
import 'package:thanawia/data/models/schedule_slot.dart';
import 'package:thanawia/data/models/subject.dart';
import 'package:thanawia/data/models/teacher.dart';
import 'package:thanawia/data/models/verification.dart';

final _verified = Verification(CalendarDate(2026, 11, 10));

/// Correctly formatted but unassignable: +999 is reserved by the ITU and is
/// not a country code, so this can't be anyone's real number.
const _testNumber = '+99900000000';

ScheduleSlot _slot(Weekday day, int startHour, int endHour) => ScheduleSlot(
  day: day,
  start: ClockTime(startHour),
  end: ClockTime(endHour),
);

Price _price(int pounds, [PriceUnit unit = PriceUnit.perSession]) =>
    Price(amount: Money.pounds(pounds), unit: unit, verification: _verified);

Offering _offering({
  TeachingLocation location = const BranchLocation(BranchId('b')),
  List<GradeId> gradeIds = const [GradeId('g3')],
  List<ScheduleSlot>? slots,
  Verification? verification,
  bool centerHandlesInquiries = false,
}) => Offering(
  id: const OfferingId('o'),
  teacherId: const TeacherId('t'),
  location: location,
  subjectId: const SubjectId('physics'),
  gradeIds: gradeIds,
  slots: slots ?? const [],
  verification: verification,
  centerHandlesInquiries: centerHandlesInquiries,
);

void main() {
  group('taxonomy', () {
    test('subjects, grades and areas need names', () {
      expect(
        () => Subject(id: const SubjectId('x'), name: ' ', curriculumOrder: 1),
        throwsArgumentError,
      );
      expect(
        () => Grade(id: const GradeId('x'), name: '', level: 1),
        throwsArgumentError,
      );
      expect(
        () => Grade(id: const GradeId('x'), name: 'Secondary 0', level: 0),
        throwsArgumentError,
      );
      expect(
        () => Area(
          id: const AreaId('x'),
          name: 'Shoubra',
          governorate: '',
          sortOrder: 1,
        ),
        throwsArgumentError,
      );
    });
  });

  group('contact channels', () {
    test('real channels need an international number', () {
      expect(
        () => ContactChannel(
          kind: ContactChannelKind.call,
          phoneNumber: '0100',
          verification: _verified,
        ),
        throwsArgumentError,
      );
      final channel = ContactChannel(
        kind: ContactChannelKind.call,
        phoneNumber: _testNumber,
        verification: _verified,
      );
      expect(channel.verification, _verified);
    });

    test('demo listings have no contact channels at all', () {
      final channel = ContactChannel(
        kind: ContactChannelKind.whatsApp,
        phoneNumber: _testNumber,
        verification: _verified,
      );
      expect(
        () => Teacher(
          id: const TeacherId('t'),
          name: 'Test Teacher',
          mainSubjectId: const SubjectId('physics'),
          isDemo: true,
          contactChannels: [channel],
        ),
        throwsArgumentError,
      );
      expect(
        () => Branch(
          id: const BranchId('b'),
          centerId: const CenterId('c'),
          name: 'Test branch',
          areaId: const AreaId('a'),
          isDemo: true,
          sortOrder: 1,
          contactChannels: [channel],
        ),
        throwsArgumentError,
      );
      expect(
        Branch(
          id: const BranchId('b'),
          centerId: const CenterId('c'),
          name: 'Test branch',
          areaId: const AreaId('a'),
          isDemo: false,
          sortOrder: 1,
          contactChannels: [channel],
        ).contactChannels,
        [channel],
        reason: 'real listings keep their verified channels',
      );
    });

    test('one channel per kind', () {
      final call = ContactChannel(
        kind: ContactChannelKind.call,
        phoneNumber: _testNumber,
        verification: _verified,
      );
      expect(
        () => EducationCenter(
          id: const CenterId('c'),
          name: 'Test Center',
          isDemo: false,
          contactChannels: [call, call],
        ),
        throwsArgumentError,
      );
    });
  });

  group('listings', () {
    test('names are required; missing details are null, never blank', () {
      expect(
        () => Teacher(
          id: const TeacherId('t'),
          name: '',
          mainSubjectId: const SubjectId('physics'),
          isDemo: true,
        ),
        throwsArgumentError,
      );
      expect(
        () => Teacher(
          id: const TeacherId('t'),
          name: 'Test Teacher',
          mainSubjectId: const SubjectId('physics'),
          isDemo: true,
          about: '  ',
        ),
        throwsArgumentError,
      );
      expect(
        () => Branch(
          id: const BranchId('b'),
          centerId: const CenterId('c'),
          name: 'Test branch',
          areaId: const AreaId('a'),
          isDemo: true,
          sortOrder: 1,
          address: '',
        ),
        throwsArgumentError,
      );
      final teacher = Teacher(
        id: const TeacherId('t'),
        name: 'Test Teacher',
        mainSubjectId: const SubjectId('physics'),
        isDemo: true,
      );
      expect(teacher.about, isNull);
      expect(teacher.contactChannels, isEmpty);
      expect(teacher.isPublished, isTrue);
    });

    test('lists inside models cannot be changed', () {
      final teacher = Teacher(
        id: const TeacherId('t'),
        name: 'Test Teacher',
        mainSubjectId: const SubjectId('physics'),
        isDemo: true,
      );
      expect(
        () => teacher.contactChannels.add(
          ContactChannel(
            kind: ContactChannelKind.call,
            phoneNumber: _testNumber,
            verification: _verified,
          ),
        ),
        throwsUnsupportedError,
      );
      expect(
        () => _offering().gradeIds.add(const GradeId('g1')),
        throwsUnsupportedError,
      );
    });
  });

  group('schedule slots', () {
    test('end after start (FR-3)', () {
      expect(() => _slot(Weekday.sunday, 18, 18), throwsArgumentError);
      expect(() => _slot(Weekday.sunday, 20, 18), throwsArgumentError);
    });

    test('effective dates decide whether a slot is current', () {
      final slot = ScheduleSlot(
        day: Weekday.sunday,
        start: ClockTime(18),
        end: ClockTime(20),
        validFrom: CalendarDate(2026, 11, 1),
        validUntil: CalendarDate(2026, 11, 30),
      );
      expect(slot.isCurrentOn(CalendarDate(2026, 10, 31)), isFalse);
      expect(slot.isCurrentOn(CalendarDate(2026, 11, 1)), isTrue);
      expect(slot.isCurrentOn(CalendarDate(2026, 11, 30)), isTrue);
      expect(slot.isCurrentOn(CalendarDate(2026, 12, 1)), isFalse);
      expect(
        () => ScheduleSlot(
          day: Weekday.sunday,
          start: ClockTime(18),
          end: ClockTime(20),
          validFrom: CalendarDate(2026, 11, 30),
          validUntil: CalendarDate(2026, 11, 1),
        ),
        throwsArgumentError,
      );
    });

    test('sort Saturday first, then by start time', () {
      final slots = [
        _slot(Weekday.tuesday, 17, 19),
        _slot(Weekday.sunday, 18, 20),
        _slot(Weekday.saturday, 14, 16),
        _slot(Weekday.tuesday, 16, 18),
      ]..sort();
      expect(slots.map((s) => '${s.day.name} ${s.start}'), [
        'saturday 14:00',
        'sunday 18:00',
        'tuesday 16:00',
        'tuesday 17:00',
      ]);
    });
  });

  group('offerings', () {
    test('mode follows the location', () {
      expect(_offering().mode, TeachingMode.inPerson);
      expect(
        _offering(location: const OnlineLocation()).mode,
        TeachingMode.online,
      );
    });

    test('need at least one grade and no duplicates', () {
      expect(() => _offering(gradeIds: const []), throwsArgumentError);
      expect(
        () => _offering(gradeIds: const [GradeId('g3'), GradeId('g3')]),
        throwsArgumentError,
      );
    });

    test('a schedule must be verified', () {
      expect(
        () => _offering(slots: [_slot(Weekday.sunday, 18, 20)]),
        throwsArgumentError,
      );
      final offering = _offering(
        slots: [_slot(Weekday.tuesday, 17, 19), _slot(Weekday.sunday, 18, 20)],
        verification: _verified,
      );
      expect(offering.slots.first.day, Weekday.sunday, reason: 'sorted');
    });

    test('online offerings have no center handling inquiries (T-6)', () {
      expect(
        () => _offering(
          location: const OnlineLocation(),
          centerHandlesInquiries: true,
        ),
        throwsArgumentError,
      );
    });

    test('have value equality', () {
      expect(_offering(), _offering());
      expect(
        _offering(),
        isNot(_offering(location: const BranchLocation(BranchId('other')))),
      );
    });
  });

  group('price summaries (derived, FR-2)', () {
    test('prefer per-session prices and report variation ("From")', () {
      final summary = PriceSummary.of([
        _price(250),
        _price(200),
        _price(900, PriceUnit.perMonth),
      ])!;
      expect(summary.unit, PriceUnit.perSession);
      expect(summary.lowest, Money.pounds(200));
      expect(summary.highest, Money.pounds(250));
      expect(summary.varies, isTrue);
    });

    test('use monthly prices only when there is no per-session price', () {
      final summary = PriceSummary.of([null, _price(900, PriceUnit.perMonth)])!;
      expect(summary.unit, PriceUnit.perMonth);
      expect(summary.varies, isFalse);
    });

    test('are null without any verified price', () {
      expect(PriceSummary.of([null, null]), isNull);
      expect(PriceSummary.of(const []), isNull);
    });
  });
}
