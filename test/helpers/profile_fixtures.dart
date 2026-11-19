import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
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

// Hand-built records for tests of the teacher profile: the cases the approved
// demo data deliberately cannot contain (real contact channels, a missing
// schedule or price). They are fictional and are never used by the app.

final verifiedNov10 = Verification(CalendarDate(2026, 11, 10));
final verifiedNov2 = Verification(CalendarDate(2026, 11, 2));
final fixtureArea = Area(
  id: const AreaId('a'),
  name: 'Shoubra',
  governorate: 'Cairo',
  sortOrder: 1,
);
final fixtureSubject = Subject(
  id: const SubjectId('s'),
  name: 'Physics',
  curriculumOrder: 1,
);
final fixtureGrade = Grade(
  id: const GradeId('g'),
  name: 'Secondary 3',
  level: 3,
);
final fixtureCenter = EducationCenter(
  id: const CenterId('c'),
  name: 'Real Center',
  isDemo: false,
);

Branch branchFixture({
  String? address = '12 Example St',
  List<ContactChannel> channels = const [],
}) => Branch(
  id: const BranchId('b'),
  centerId: const CenterId('c'),
  name: 'Main branch',
  areaId: const AreaId('a'),
  isDemo: false,
  sortOrder: 1,
  address: address,
  contactChannels: channels,
);

ContactChannel channelFixture() => ContactChannel(
  kind: ContactChannelKind.call,
  phoneNumber: '+201000000000',
  verification: verifiedNov10,
);

Teacher teacherFixture({
  List<ContactChannel> channels = const [],
  String? about,
}) => Teacher(
  id: const TeacherId('t'),
  name: 'Real Teacher',
  mainSubjectId: const SubjectId('s'),
  isDemo: false,
  about: about,
  contactChannels: channels,
);

Offering offeringFixture({
  required String id,
  Price? price,
  List<ScheduleSlot>? slots,
  Verification? verification,
  String? group,
  bool handles = false,
  TeachingLocation location = const BranchLocation(BranchId('b')),
}) => Offering(
  id: OfferingId(id),
  teacherId: const TeacherId('t'),
  location: location,
  subjectId: const SubjectId('s'),
  gradeIds: const [GradeId('g')],
  groupLabel: group,
  price: price,
  slots: slots ?? [slotFixture()],
  verification: verification ?? verifiedNov10,
  centerHandlesInquiries: handles,
);

ScheduleSlot slotFixture([Weekday day = Weekday.sunday]) =>
    ScheduleSlot(day: day, start: ClockTime(18), end: ClockTime(20));

Price priceFixture(int pounds, [Verification? v]) => Price(
  amount: Money.pounds(pounds),
  unit: PriceUnit.perSession,
  verification: v ?? verifiedNov10,
);

OfferingInfo infoFixture(Offering offering, {BranchInfo? branch}) =>
    OfferingInfo(
      offering: offering,
      subject: fixtureSubject,
      grades: [fixtureGrade],
      currentSlots: offering.slots,
      branch: branch,
    );

/// A real (non-demo) teacher at one branch with the given offerings.
TeacherProfile realProfile({
  required List<Offering> offerings,
  Teacher? teacher,
  Branch? branch,
  bool online = false,
}) {
  final b = branch ?? branchFixture();
  final info = BranchInfo(branch: b, area: fixtureArea, center: fixtureCenter);
  return TeacherProfile(
    teacher: teacher ?? teacherFixture(),
    mainSubject: fixtureSubject,
    locations: [
      TeachingLocationDetails(
        location: online ? const OnlineLocation() : BranchLocation(b.id),
        branch: online ? null : info,
        offerings: [
          for (final o in offerings)
            infoFixture(o, branch: online ? null : info),
        ],
      ),
    ],
  );
}
