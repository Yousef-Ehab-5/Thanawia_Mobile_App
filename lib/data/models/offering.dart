import 'package:thanawia/core/collection_equality.dart';
import 'package:thanawia/data/models/class_details.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/listing_status.dart';
import 'package:thanawia/data/models/model_validation.dart';
import 'package:thanawia/data/models/price.dart';
import 'package:thanawia/data/models/schedule_slot.dart';
import 'package:thanawia/data/models/verification.dart';

/// How classes are held. It follows from the location unless the class says
/// otherwise ([ClassDetails.delivery]); a hybrid class is both.
enum TeachingMode { inPerson, online }

/// Where an offering takes place: a center branch, a teacher's private group,
/// or online.
sealed class TeachingLocation {
  const TeachingLocation();

  TeachingMode get mode;
}

/// Classes at a center branch (in person).
final class BranchLocation extends TeachingLocation {
  const BranchLocation(this.branchId);

  final BranchId branchId;

  @override
  TeachingMode get mode => TeachingMode.inPerson;

  @override
  bool operator ==(Object other) =>
      other is BranchLocation && other.branchId == branchId;

  @override
  int get hashCode => Object.hash(BranchLocation, branchId);

  @override
  String toString() => 'BranchLocation($branchId)';
}

/// A teacher's own private group. It belongs to no center. Only its name and
/// area are public; the address goes to confirmed students alone.
final class PrivateGroupLocation extends TeachingLocation {
  const PrivateGroupLocation(this.name, [this.areaId]);

  final String name;
  final AreaId? areaId;

  @override
  TeachingMode get mode => TeachingMode.inPerson;

  @override
  bool operator ==(Object other) =>
      other is PrivateGroupLocation &&
      other.name == name &&
      other.areaId == areaId;

  @override
  int get hashCode => Object.hash(PrivateGroupLocation, name, areaId);

  @override
  String toString() => 'PrivateGroupLocation($name, $areaId)';
}

/// Online classes. Not tied to a place, so they count in every area (R-4).
final class OnlineLocation extends TeachingLocation {
  const OnlineLocation();

  @override
  TeachingMode get mode => TeachingMode.online;

  @override
  bool operator ==(Object other) => other is OnlineLocation;

  @override
  int get hashCode => (OnlineLocation).hashCode;

  @override
  String toString() => 'OnlineLocation()';
}

/// How a class covers the tracks of its grades (migration 21).
enum TrackScope {
  /// The class's grades have no track in its system.
  none,

  /// Every track of its grades.
  all,

  /// Only [OfferingClassification.trackIds].
  listed,
}

/// The education classification a center gave a class: its system, track
/// scope and academic year. Null on an [Offering] while it is not classified
/// (a class made before classifications existed): such a class is shown to
/// everyone, as before, and is never guessed.
final class OfferingClassification {
  OfferingClassification({
    required this.systemId,
    required this.trackScope,
    Iterable<AcademicTrackId> trackIds = const [],
    required this.academicYearId,
  }) : trackIds = Set.unmodifiable(trackIds) {
    if ((trackScope == TrackScope.listed) != this.trackIds.isNotEmpty) {
      throw ArgumentError.value(
        trackIds,
        'trackIds',
        'are given exactly when the scope is "listed"',
      );
    }
  }

  final EducationSystemId systemId;
  final TrackScope trackScope;
  final Set<AcademicTrackId> trackIds;
  final String academicYearId;

  @override
  bool operator ==(Object other) =>
      other is OfferingClassification &&
      other.systemId == systemId &&
      other.trackScope == trackScope &&
      setsEqual(other.trackIds, trackIds) &&
      other.academicYearId == academicYearId;

  @override
  int get hashCode => Object.hash(
    systemId,
    trackScope,
    Object.hashAllUnordered(trackIds),
    academicYearId,
  );
}

/// What a teacher teaches at one location: subject, grades, optional group,
/// schedule and price (PRD §11). It links a [Teacher] to a [Branch] (or to
/// Online), and it is the unit that search filters match against (S05 §4.10).
///
/// Every offering carries its **own** location, mode, schedule, price and
/// verification, so a teacher's Shoubra price can never be shown for another
/// branch.
final class Offering {
  Offering({
    required this.id,
    required this.teacherId,
    required this.location,
    required this.subjectId,
    required Iterable<GradeId> gradeIds,
    String? groupLabel,
    this.price,
    Iterable<ScheduleSlot> slots = const [],
    this.verification,
    this.centerHandlesInquiries = false,
    this.status = ListingStatus.published,
    this.classification,
    this.details,
  }) : gradeIds = requireUnique(gradeIds, 'gradeIds'),
       groupLabel = requireTextOrNull(groupLabel, 'groupLabel'),
       slots = List.unmodifiable(
         requireUnique(slots, 'slots').toList()..sort(),
       ) {
    if (this.gradeIds.isEmpty) {
      throw ArgumentError.value(gradeIds, 'gradeIds', 'must not be empty');
    }
    if (this.slots.isNotEmpty && verification == null) {
      throw ArgumentError(
        'An offering with a schedule needs a verification (never show an '
        'unverified schedule).',
      );
    }
    if (centerHandlesInquiries && location is! BranchLocation) {
      throw ArgumentError('Only a center branch can handle inquiries (T-6).');
    }
  }

  final OfferingId id;
  final TeacherId teacherId;
  final TeachingLocation location;
  final SubjectId subjectId;

  /// The grades this offering is for (at least one).
  final List<GradeId> gradeIds;

  /// e.g. "Regular group" or "Revision group" when a teacher runs several
  /// groups at one location (T-5); otherwise `null`.
  final String? groupLabel;

  /// The verified price, or `null` → "Price not available" (T-4).
  final Price? price;

  /// All slots, sorted Saturday first, then by time. Repositories pass on only
  /// the slots that are current today.
  final List<ScheduleSlot> slots;

  /// The latest check of this offering (it exists at this location; its
  /// schedule). Required whenever there are slots.
  final Verification? verification;

  /// True when the branch's center is authorized to handle inquiries for this
  /// teacher at this branch, so "Contact center" may be offered when the
  /// teacher has no verified channel (T-6). Always false online.
  final bool centerHandlesInquiries;

  final ListingStatus status;

  /// The education classification, or null while the class has none.
  final OfferingClassification? classification;

  /// Title, delivery and hosting facts, or null for a class made before them.
  final ClassDetails? details;

  /// The one way it is taught, for places and labels that show one.
  TeachingMode get mode => switch (details?.delivery) {
    DeliveryMode.online => TeachingMode.online,
    DeliveryMode.inPerson || DeliveryMode.hybrid => TeachingMode.inPerson,
    null => location.mode,
  };

  /// Every way it can be attended; a hybrid class has both.
  Set<TeachingMode> get modes => details?.delivery == DeliveryMode.hybrid
      ? const {TeachingMode.inPerson, TeachingMode.online}
      : {mode};

  bool get isPublished => status == ListingStatus.published;

  @override
  bool operator ==(Object other) =>
      other is Offering &&
      other.id == id &&
      other.teacherId == teacherId &&
      other.location == location &&
      other.subjectId == subjectId &&
      listsEqual(other.gradeIds, gradeIds) &&
      other.groupLabel == groupLabel &&
      other.price == price &&
      listsEqual(other.slots, slots) &&
      other.verification == verification &&
      other.centerHandlesInquiries == centerHandlesInquiries &&
      other.status == status &&
      other.classification == classification &&
      other.details == details;

  @override
  int get hashCode => Object.hash(
    id,
    teacherId,
    location,
    subjectId,
    Object.hashAll(gradeIds),
    groupLabel,
    price,
    Object.hashAll(slots),
    verification,
    centerHandlesInquiries,
    status,
    classification,
    details,
  );

  @override
  String toString() => 'Offering($id)';
}
