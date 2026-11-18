import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/demo/demo_data_set.dart';
import 'package:thanawia/data/models/area.dart';
import 'package:thanawia/data/models/branch.dart';
import 'package:thanawia/data/models/education_center.dart';
import 'package:thanawia/data/models/grade.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/data/models/price.dart';
import 'package:thanawia/data/models/schedule_slot.dart';
import 'package:thanawia/data/models/subject.dart';
import 'package:thanawia/data/models/teacher.dart';
import 'package:thanawia/data/models/verification.dart';

// THE APPROVED FICTIONAL DEMO DATA.
//
// Source: the approved Gate 1 specifications and their previews
// (docs/design/screens/S04, S05, S07, S08 and docs/design/preview/). Names,
// subjects, grades, schedules, prices, descriptions and verification dates are
// copied from there; nothing is added. Every person, center, address and date
// here is fictional and labelled "Demo" in the app (D5).
//
// Demo safety (design system §9): no phone numbers, WhatsApp numbers, links,
// map coordinates or photos, and no contact metadata of any kind (no contact
// channels, no "center handles inquiries" authorizations), so nothing suggests
// a real, verified contact exists. Demo screens show the contact and
// directions buttons disabled, based on `isDemo` alone (DS-1…DS-8).
// Areas and governorates are real place names used only as the pilot
// districts (PRD §3; final list: decision D8).

/// IDs of the approved demo records, for tests and previews.
abstract final class DemoIds {
  static const physics = SubjectId('physics');
  static const chemistry = SubjectId('chemistry');
  static const math = SubjectId('math');
  static const english = SubjectId('english');
  static const arabic = SubjectId('arabic');
  static const biology = SubjectId('biology');

  static const secondary1 = GradeId('secondary-1');
  static const secondary2 = GradeId('secondary-2');
  static const secondary3 = GradeId('secondary-3');

  static const shoubra = AreaId('shoubra');
  static const shoubraElKheima = AreaId('shoubra-el-kheima');
  static const ainShams = AreaId('ain-shams');

  static const horizon = CenterId('demo-center-horizon');
  static const horizonShoubra = BranchId('demo-branch-horizon-shoubra');
  static const horizonAinShams = BranchId('demo-branch-horizon-ain-shams');

  static const omar = TeacherId('demo-teacher-omar-nabil');
  static const mariam = TeacherId('demo-teacher-mariam-adel');
  static const ahmed = TeacherId('demo-teacher-ahmed-hossam');

  static const omarShoubra = OfferingId('demo-offering-omar-shoubra');
  static const omarOnline = OfferingId('demo-offering-omar-online');
  static const mariamShoubraRegular = OfferingId(
    'demo-offering-mariam-shoubra-regular',
  );
  static const mariamShoubraRevision = OfferingId(
    'demo-offering-mariam-shoubra-revision',
  );
  static const ahmedShoubra = OfferingId('demo-offering-ahmed-shoubra');
  static const ahmedAinShams = OfferingId('demo-offering-ahmed-ain-shams');
  static const ahmedOnline = OfferingId('demo-offering-ahmed-online');
}

/// The approved demo data set (S04/S05/S07/S08).
DemoDataSet approvedDemoData() {
  final verified10Nov = Verification(CalendarDate(2026, 11, 10));
  final verified9Nov = Verification(CalendarDate(2026, 11, 9));
  final verified8Nov = Verification(CalendarDate(2026, 11, 8));
  final verified5Nov = Verification(CalendarDate(2026, 11, 5));

  Price perSession(int pounds, Verification verification) => Price(
    amount: Money.pounds(pounds),
    unit: PriceUnit.perSession,
    verification: verification,
  );

  ScheduleSlot slot(Weekday day, ClockTime start, ClockTime end) =>
      ScheduleSlot(day: day, start: start, end: end);

  return DemoDataSet(
    subjects: [
      // Arabic and Biology were added to the Home shortcuts by the owner
      // (Step 4.2 revision). They have no demo teachers or offerings: their
      // lists stay empty rather than invented. Full catalog: decision D8.
      Subject(
        id: DemoIds.physics,
        name: 'Physics',
        curriculumOrder: 1,
        iconKey: 'atom',
      ),
      Subject(
        id: DemoIds.chemistry,
        name: 'Chemistry',
        curriculumOrder: 2,
        iconKey: 'flask',
      ),
      Subject(
        id: DemoIds.math,
        name: 'Math',
        curriculumOrder: 3,
        iconKey: 'calculator',
      ),
      Subject(
        id: DemoIds.english,
        name: 'English',
        curriculumOrder: 4,
        iconKey: 'book',
      ),
      Subject(
        id: DemoIds.arabic,
        name: 'Arabic',
        curriculumOrder: 5,
        iconKey: 'quill',
      ),
      Subject(
        id: DemoIds.biology,
        name: 'Biology',
        curriculumOrder: 6,
        iconKey: 'microscope',
      ),
    ],
    grades: [
      Grade(id: DemoIds.secondary1, name: 'Secondary 1', level: 1),
      Grade(id: DemoIds.secondary2, name: 'Secondary 2', level: 2),
      Grade(id: DemoIds.secondary3, name: 'Secondary 3', level: 3),
    ],
    areas: [
      Area(
        id: DemoIds.shoubra,
        name: 'Shoubra',
        governorate: 'Cairo',
        sortOrder: 1,
      ),
      Area(
        id: DemoIds.shoubraElKheima,
        name: 'Shoubra El Kheima',
        governorate: 'Qalyubia',
        sortOrder: 2,
      ),
      Area(
        id: DemoIds.ainShams,
        name: 'Ain Shams',
        governorate: 'Cairo',
        sortOrder: 3,
      ),
    ],
    centers: [
      EducationCenter(
        id: DemoIds.horizon,
        name: 'Horizon Learning Center',
        description:
            'Subject specialists and small-group classes for secondary-school '
            'students.',
        isDemo: true,
      ),
    ],
    branches: [
      Branch(
        id: DemoIds.horizonShoubra,
        centerId: DemoIds.horizon,
        name: 'Shoubra branch',
        areaId: DemoIds.shoubra,
        address: 'Demo address · Shoubra, Cairo',
        verification: verified9Nov,
        sortOrder: 1,
        isDemo: true,
      ),
      Branch(
        id: DemoIds.horizonAinShams,
        centerId: DemoIds.horizon,
        name: 'Ain Shams branch',
        areaId: DemoIds.ainShams,
        address: 'Demo address · Ain Shams, Cairo',
        verification: verified5Nov,
        sortOrder: 2,
        isDemo: true,
      ),
    ],
    teachers: [
      Teacher(
        id: DemoIds.omar,
        name: 'Omar Nabil',
        mainSubjectId: DemoIds.physics,
        about:
            'A physics teacher for secondary school students, focused on '
            'simplifying concepts and building strong problem-solving skills.',
        isDemo: true,
      ),
      Teacher(
        id: DemoIds.mariam,
        name: 'Mariam Adel',
        mainSubjectId: DemoIds.english,
        about:
            'An English teacher who helps secondary-school students build '
            'grammar, reading and exam-writing confidence.',
        isDemo: true,
      ),
      Teacher(
        id: DemoIds.ahmed,
        name: 'Ahmed Hossam',
        mainSubjectId: DemoIds.math,
        about:
            'A math teacher preparing Secondary 3 students with structured '
            'practice and past-exam problem sets.',
        isDemo: true,
      ),
    ],
    offerings: [
      // Omar Nabil: Shoubra branch and Online (S07).
      Offering(
        id: DemoIds.omarShoubra,
        teacherId: DemoIds.omar,
        location: const BranchLocation(DemoIds.horizonShoubra),
        subjectId: DemoIds.physics,
        gradeIds: const [DemoIds.secondary2, DemoIds.secondary3],
        price: perSession(200, verified10Nov),
        slots: [
          slot(Weekday.sunday, ClockTime(18), ClockTime(20)),
          slot(Weekday.tuesday, ClockTime(17), ClockTime(19)),
        ],
        verification: verified10Nov,
      ),
      Offering(
        id: DemoIds.omarOnline,
        teacherId: DemoIds.omar,
        location: const OnlineLocation(),
        subjectId: DemoIds.physics,
        gradeIds: const [DemoIds.secondary3],
        price: perSession(200, verified10Nov),
        slots: [slot(Weekday.thursday, ClockTime(19), ClockTime(21))],
        verification: verified10Nov,
      ),
      // Mariam Adel: two groups at the Shoubra branch (S07 T-5).
      Offering(
        id: DemoIds.mariamShoubraRegular,
        teacherId: DemoIds.mariam,
        location: const BranchLocation(DemoIds.horizonShoubra),
        subjectId: DemoIds.english,
        gradeIds: const [
          DemoIds.secondary1,
          DemoIds.secondary2,
          DemoIds.secondary3,
        ],
        groupLabel: 'Regular group',
        price: perSession(200, verified8Nov),
        slots: [slot(Weekday.monday, ClockTime(17), ClockTime(19))],
        verification: verified8Nov,
      ),
      Offering(
        id: DemoIds.mariamShoubraRevision,
        teacherId: DemoIds.mariam,
        location: const BranchLocation(DemoIds.horizonShoubra),
        subjectId: DemoIds.english,
        gradeIds: const [DemoIds.secondary3],
        groupLabel: 'Revision group',
        price: perSession(250, verified8Nov),
        slots: [slot(Weekday.wednesday, ClockTime(18), ClockTime(20))],
        verification: verified8Nov,
      ),
      // Ahmed Hossam: Shoubra branch, Ain Shams branch and Online (monthly).
      Offering(
        id: DemoIds.ahmedShoubra,
        teacherId: DemoIds.ahmed,
        location: const BranchLocation(DemoIds.horizonShoubra),
        subjectId: DemoIds.math,
        gradeIds: const [DemoIds.secondary3],
        price: perSession(250, verified5Nov),
        slots: [slot(Weekday.tuesday, ClockTime(16), ClockTime(18))],
        verification: verified5Nov,
      ),
      Offering(
        id: DemoIds.ahmedAinShams,
        teacherId: DemoIds.ahmed,
        location: const BranchLocation(DemoIds.horizonAinShams),
        subjectId: DemoIds.math,
        gradeIds: const [DemoIds.secondary3],
        price: perSession(250, verified5Nov),
        slots: [slot(Weekday.saturday, ClockTime(14), ClockTime(16))],
        verification: verified5Nov,
      ),
      Offering(
        id: DemoIds.ahmedOnline,
        teacherId: DemoIds.ahmed,
        location: const OnlineLocation(),
        subjectId: DemoIds.math,
        gradeIds: const [DemoIds.secondary3],
        price: Price(
          amount: Money.pounds(900),
          unit: PriceUnit.perMonth,
          verification: verified5Nov,
        ),
        slots: [slot(Weekday.saturday, ClockTime(20), ClockTime(21, 30))],
        verification: verified5Nov,
      ),
    ],
  );
}
