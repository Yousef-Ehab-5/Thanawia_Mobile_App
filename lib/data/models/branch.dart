import 'package:thanawia/core/collection_equality.dart';
import 'package:thanawia/data/models/contact_channel.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/listing_status.dart';
import 'package:thanawia/data/models/model_validation.dart';
import 'package:thanawia/data/models/verification.dart';

/// One location of an [EducationCenter], e.g. its Shoubra branch.
///
/// Everything a student sees for a branch belongs to that branch: its address,
/// contact channels, verification date, and the teachers, schedule and prices
/// of the offerings held there (PRD FR-1).
final class Branch {
  Branch({
    required this.id,
    required this.centerId,
    required String name,
    required this.areaId,
    required this.isDemo,
    required this.sortOrder,
    String? address,
    String? openingInformation,
    Iterable<ContactChannel> contactChannels = const [],
    this.verification,
    this.status = ListingStatus.published,
  }) : name = requireText(name, 'name'),
       address = requireTextOrNull(address, 'address'),
       openingInformation = _openingOrNull(openingInformation),
       contactChannels = requireContactChannels(
         contactChannels,
         isDemo: isDemo,
       );

  final BranchId id;
  final CenterId centerId;

  /// e.g. "Shoubra branch".
  final String name;

  final AreaId areaId;

  /// Street address; `null` hides the address line and Directions (FR-7).
  /// Demo addresses read "Demo address · {area}".
  final String? address;

  /// The opening information exactly as recorded for this branch, e.g. "Open
  /// Saturday to Thursday, 4:00–9:00 PM" (F8-2). **Optional**: `null` (also for
  /// blank text) when there is none. The app never composes, translates or
  /// reformats it, and shows it only when the branch has a [verification]
  /// record (FR-4). **No runtime demo branch has any (F8-7).**
  final String? openingInformation;

  /// The branch's verified channels (used by "Contact center", C-4).
  final List<ContactChannel> contactChannels;

  /// The latest check of the branch's own information (address, contact):
  /// "Branch information last verified {date}". `null` hides the line.
  final Verification? verification;

  /// The center's own branch order (e.g. main branch first). Branch lists and
  /// "first branch" fallbacks follow it.
  final int sortOrder;

  final bool isDemo;

  final ListingStatus status;

  bool get isPublished => status == ListingStatus.published;

  @override
  bool operator ==(Object other) =>
      other is Branch &&
      other.id == id &&
      other.centerId == centerId &&
      other.name == name &&
      other.areaId == areaId &&
      other.address == address &&
      other.openingInformation == openingInformation &&
      listsEqual(other.contactChannels, contactChannels) &&
      other.verification == verification &&
      other.sortOrder == sortOrder &&
      other.isDemo == isDemo &&
      other.status == status;

  @override
  int get hashCode => Object.hash(
    id,
    centerId,
    name,
    areaId,
    address,
    openingInformation,
    Object.hashAll(contactChannels),
    verification,
    sortOrder,
    isDemo,
    status,
  );

  @override
  String toString() => 'Branch($id, $name)';
}

/// Blank opening text is no text: it is hidden, never shown as an empty row.
String? _openingOrNull(String? value) {
  final text = value?.trim();
  return text == null || text.isEmpty ? null : text;
}
