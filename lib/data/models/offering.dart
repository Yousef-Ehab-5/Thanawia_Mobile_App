import 'package:thanawia/core/collection_equality.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/listing_status.dart';
import 'package:thanawia/data/models/model_validation.dart';
import 'package:thanawia/data/models/price.dart';
import 'package:thanawia/data/models/schedule_slot.dart';
import 'package:thanawia/data/models/verification.dart';

/// How classes are held. It follows from the location: branch classes are in
/// person, online classes are online (S07: "every offering at a location shares
/// that mode").
enum TeachingMode { inPerson, online }

/// Where an offering takes place: a center branch, or online.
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
    if (centerHandlesInquiries && location is OnlineLocation) {
      throw ArgumentError(
        'Online offerings have no center to handle inquiries (T-6).',
      );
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

  TeachingMode get mode => location.mode;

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
      other.status == status;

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
  );

  @override
  String toString() => 'Offering($id)';
}
