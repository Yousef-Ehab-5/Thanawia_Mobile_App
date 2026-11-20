import 'package:thanawia/data/models/branch.dart';
import 'package:thanawia/data/models/education_center.dart';
import 'package:thanawia/data/models/listing_status.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/data/models/schedule_slot.dart';
import 'package:thanawia/data/models/teacher.dart';

// Copies of approved demo records with one thing changed, for tests of
// unavailable and missing information. Models have no copyWith on purpose
// (screens never edit records); tests rebuild them here.

/// Replaces the items matching [test] with [change] applied.
List<T> replaceWhere<T>(
  Iterable<T> items,
  bool Function(T) test,
  T Function(T) change,
) => [for (final item in items) test(item) ? change(item) : item];

Teacher teacherWith(
  Teacher t, {
  ListingStatus? status,
  bool removeAbout = false,
  bool removeContact = false,
}) => Teacher(
  id: t.id,
  name: t.name,
  mainSubjectId: t.mainSubjectId,
  isDemo: t.isDemo,
  about: removeAbout ? null : t.about,
  photoUrl: t.photoUrl,
  contactChannels: removeContact ? const [] : t.contactChannels,
  status: status ?? t.status,
);

EducationCenter centerWith(EducationCenter c, {ListingStatus? status}) =>
    EducationCenter(
      id: c.id,
      name: c.name,
      isDemo: c.isDemo,
      description: c.description,
      coverUrl: c.coverUrl,
      contactChannels: c.contactChannels,
      status: status ?? c.status,
    );

Branch branchWith(
  Branch b, {
  ListingStatus? status,
  bool removeAddress = false,
  bool removeVerification = false,
  String? openingInformation,
}) => Branch(
  id: b.id,
  centerId: b.centerId,
  name: b.name,
  areaId: b.areaId,
  isDemo: b.isDemo,
  sortOrder: b.sortOrder,
  address: removeAddress ? null : b.address,
  openingInformation: openingInformation ?? b.openingInformation,
  contactChannels: b.contactChannels,
  verification: removeVerification ? null : b.verification,
  status: status ?? b.status,
);

Offering offeringWith(
  Offering o, {
  ListingStatus? status,
  bool removePrice = false,
  Iterable<ScheduleSlot>? slots,
}) => Offering(
  id: o.id,
  teacherId: o.teacherId,
  location: o.location,
  subjectId: o.subjectId,
  gradeIds: o.gradeIds,
  groupLabel: o.groupLabel,
  price: removePrice ? null : o.price,
  slots: slots ?? o.slots,
  verification: o.verification,
  centerHandlesInquiries: o.centerHandlesInquiries,
  status: status ?? o.status,
);
