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
  String id = 'b',
  String name = 'Main branch',
  String? address = '12 Example St',
  String? openingInformation,
  List<ContactChannel> channels = const [],
  Verification? verification,
  int sortOrder = 1,
}) => Branch(
  id: BranchId(id),
  centerId: const CenterId('c'),
  name: name,
  areaId: const AreaId('a'),
  isDemo: false,
  sortOrder: sortOrder,
  address: address,
  openingInformation: openingInformation,
  contactChannels: channels,
  verification: verification,
);

/// A verified channel. The default number is fictional, and every number in
/// these fixtures stays in `test/`: demo data has no contact channels at all.
ContactChannel channelFixture({
  ContactChannelKind kind = ContactChannelKind.call,
  String number = '+201000000000',
}) => ContactChannel(
  kind: kind,
  phoneNumber: number,
  verification: verifiedNov10,
);

Teacher teacherFixture({
  List<ContactChannel> channels = const [],
  String? about,
  String? photoUrl,
}) => Teacher(
  photoUrl: photoUrl,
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
  // A real branch is verified by default: Directions need an address AND a
  // verification record (addendum §3).
  final b = branch ?? branchFixture(verification: verifiedNov10);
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

// --- centers -----------------------------------------------------------------

/// A real (non-demo) center, with optional main channels (C-4).
EducationCenter realCenterFixture({
  List<ContactChannel> channels = const [],
  String? description = 'A real center.',
}) => EducationCenter(
  id: const CenterId('c'),
  name: 'Real Center',
  isDemo: false,
  description: description,
  contactChannels: channels,
);

/// One teacher at a branch, with the given offerings there.
BranchTeacher branchTeacherFixture({
  required List<Offering> offerings,
  Teacher? teacher,
  BranchInfo? at,
}) {
  final info =
      at ??
      BranchInfo(
        branch: branchFixture(),
        area: fixtureArea,
        center: fixtureCenter,
      );
  return BranchTeacher(
    teacher: teacher ?? teacherFixture(),
    mainSubject: fixtureSubject,
    offerings: [for (final o in offerings) infoFixture(o, branch: info)],
    lastVerifiedOn: verifiedNov10.verifiedOn,
  );
}

/// A branch of a real center with its teachers.
BranchProfile branchProfileFixture({
  Branch? branch,
  List<BranchTeacher> teachers = const [],
  EducationCenter? center,
}) => BranchProfile(
  info: BranchInfo(
    branch: branch ?? branchFixture(),
    area: fixtureArea,
    center: center ?? realCenterFixture(),
  ),
  teachers: teachers,
);

/// A real center with the given branches.
CenterProfile centerProfileFixture({
  EducationCenter? center,
  required List<BranchProfile> branches,
}) => CenterProfile(center: center ?? realCenterFixture(), branches: branches);
