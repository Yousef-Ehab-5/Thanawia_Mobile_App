import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_data_set.dart';
import 'package:thanawia/data/models/branch.dart';
import 'package:thanawia/data/models/education_center.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/data/models/price.dart';
import 'package:thanawia/data/models/schedule_slot.dart';
import 'package:thanawia/data/models/teacher.dart';
import 'package:thanawia/data/models/verification.dart';

// PROTOTYPE DEMO DATA: the approved fictional set plus more fictional centers
// and teachers, so the prototype can be shown with variety (a second center with
// two branches, a center that does not take registrations yet, and teachers for
// Chemistry, Biology and Arabic, which had none). Everything here is invented
// and labelled "Demo"; there are no contacts, photos or links. Used only by the
// debug composition root, never by tests of the approved screens or releases.

/// IDs of the extra prototype records.
abstract final class PrototypeIds {
  static const nile = CenterId('demo-center-nile');
  static const nileShoubra = BranchId('demo-branch-nile-shoubra');
  static const nileKheima = BranchId('demo-branch-nile-kheima');

  /// A center that does not take registrations or bookings in the app yet.
  static const deltaHub = CenterId('demo-center-delta');
  static const deltaAinShams = BranchId('demo-branch-delta-ain-shams');

  static const sara = TeacherId('demo-teacher-sara-mostafa');
  static const khaled = TeacherId('demo-teacher-khaled-samir');
  static const heba = TeacherId('demo-teacher-heba-tarek');
  static const youssef = TeacherId('demo-teacher-youssef-fathy');
}

/// The approved demo data plus the prototype's extra fictional records.
DemoDataSet prototypeDemoData() {
  final base = approvedDemoData();
  final verified = Verification(CalendarDate(2026, 11, 12));

  Price perSession(int pounds) => Price(
    amount: Money.pounds(pounds),
    unit: PriceUnit.perSession,
    verification: verified,
  );

  ScheduleSlot slot(Weekday day, ClockTime start, ClockTime end) =>
      ScheduleSlot(day: day, start: start, end: end);

  return base.copyWith(
    centers: [
      ...base.centers,
      EducationCenter(
        id: PrototypeIds.nile,
        name: 'Nile Academy',
        description:
            'Small classes and weekly practice tests for secondary-school '
            'students.',
        isDemo: true,
      ),
      EducationCenter(
        id: PrototypeIds.deltaHub,
        name: 'Delta Study Hub',
        description: 'A quiet study space with supervised revision sessions.',
        isDemo: true,
      ),
    ],
    branches: [
      ...base.branches,
      Branch(
        id: PrototypeIds.nileShoubra,
        centerId: PrototypeIds.nile,
        name: 'Shoubra branch',
        areaId: DemoIds.shoubra,
        address: 'Demo address · Shoubra, Cairo',
        verification: verified,
        sortOrder: 1,
        isDemo: true,
      ),
      Branch(
        id: PrototypeIds.nileKheima,
        centerId: PrototypeIds.nile,
        name: 'Shoubra El Kheima branch',
        areaId: DemoIds.shoubraElKheima,
        address: 'Demo address · Shoubra El Kheima, Qalyubia',
        verification: verified,
        sortOrder: 2,
        isDemo: true,
      ),
      Branch(
        id: PrototypeIds.deltaAinShams,
        centerId: PrototypeIds.deltaHub,
        name: 'Ain Shams branch',
        areaId: DemoIds.ainShams,
        address: 'Demo address · Ain Shams, Cairo',
        verification: verified,
        sortOrder: 1,
        isDemo: true,
      ),
    ],
    teachers: [
      ...base.teachers,
      Teacher(
        id: PrototypeIds.sara,
        name: 'Sara Mostafa',
        mainSubjectId: DemoIds.chemistry,
        about:
            'A chemistry teacher who turns reactions and equations into clear '
            'steps students can repeat in the exam.',
        isDemo: true,
      ),
      Teacher(
        id: PrototypeIds.khaled,
        name: 'Khaled Samir',
        mainSubjectId: DemoIds.biology,
        about:
            'A biology teacher using diagrams and short quizzes to make '
            'revision easier.',
        isDemo: true,
      ),
      Teacher(
        id: PrototypeIds.heba,
        name: 'Heba Tarek',
        mainSubjectId: DemoIds.arabic,
        about:
            'An Arabic teacher focused on grammar, reading and writing for '
            'secondary-school students.',
        isDemo: true,
      ),
      Teacher(
        id: PrototypeIds.youssef,
        name: 'Youssef Fathy',
        mainSubjectId: DemoIds.physics,
        about: 'A physics teacher running supervised revision groups.',
        isDemo: true,
      ),
    ],
    offerings: [
      ...base.offerings,
      Offering(
        id: const OfferingId('demo-offering-sara-nile-shoubra'),
        teacherId: PrototypeIds.sara,
        location: const BranchLocation(PrototypeIds.nileShoubra),
        subjectId: DemoIds.chemistry,
        gradeIds: const [DemoIds.secondary2, DemoIds.secondary3],
        price: perSession(220),
        slots: [
          slot(Weekday.monday, ClockTime(17), ClockTime(19)),
          slot(Weekday.thursday, ClockTime(17), ClockTime(19)),
        ],
        verification: verified,
      ),
      // A teacher at a second center: Sara teaches at Nile Academy and at Delta
      // (Ain Shams). The catalog stores this as two active assignments.
      Offering(
        id: const OfferingId('demo-offering-sara-delta-ain-shams'),
        teacherId: PrototypeIds.sara,
        location: const BranchLocation(PrototypeIds.deltaAinShams),
        subjectId: DemoIds.chemistry,
        gradeIds: const [DemoIds.secondary3],
        price: perSession(240),
        slots: [slot(Weekday.tuesday, ClockTime(12), ClockTime(14))],
        verification: verified,
      ),
      Offering(
        id: const OfferingId('demo-offering-sara-online'),
        teacherId: PrototypeIds.sara,
        location: const OnlineLocation(),
        subjectId: DemoIds.chemistry,
        gradeIds: const [DemoIds.secondary3],
        price: Price(
          amount: Money.pounds(800),
          unit: PriceUnit.perMonth,
          verification: verified,
        ),
        slots: [slot(Weekday.friday, ClockTime(19), ClockTime(21))],
        verification: verified,
      ),
      Offering(
        id: const OfferingId('demo-offering-khaled-nile-kheima'),
        teacherId: PrototypeIds.khaled,
        location: const BranchLocation(PrototypeIds.nileKheima),
        subjectId: DemoIds.biology,
        gradeIds: const [DemoIds.secondary1, DemoIds.secondary2],
        price: perSession(180),
        slots: [slot(Weekday.sunday, ClockTime(16), ClockTime(18))],
        verification: verified,
      ),
      Offering(
        id: const OfferingId('demo-offering-heba-nile-shoubra'),
        teacherId: PrototypeIds.heba,
        location: const BranchLocation(PrototypeIds.nileShoubra),
        subjectId: DemoIds.arabic,
        gradeIds: const [
          DemoIds.secondary1,
          DemoIds.secondary2,
          DemoIds.secondary3,
        ],
        price: perSession(150),
        slots: [slot(Weekday.wednesday, ClockTime(16), ClockTime(18))],
        verification: verified,
      ),
      Offering(
        id: const OfferingId('demo-offering-youssef-delta'),
        teacherId: PrototypeIds.youssef,
        location: const BranchLocation(PrototypeIds.deltaAinShams),
        subjectId: DemoIds.physics,
        gradeIds: const [DemoIds.secondary3],
        price: perSession(230),
        slots: [slot(Weekday.saturday, ClockTime(12), ClockTime(14))],
        verification: verified,
      ),
    ],
  );
}
