import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/model_validation.dart';

/// A district where branches are located, e.g. Shoubra in Cairo.
///
/// Geography is managed data (Country -> Governorate -> Area): an administrator
/// adds and edits it in the Admin Dashboard and every application reads it from
/// the database, so a new area needs no app update. [active] is false for a
/// place that is no longer offered: it stays valid for the students and
/// branches that already use it but is not offered for new choices.
final class Area {
  Area({
    required this.id,
    required String name,
    required String governorate,
    required this.sortOrder,
    String? nameAr,
    String? governorateAr,
    this.governorateId,
    this.governorateOrder,
    this.active = true,
    this.latitude,
    this.longitude,
  }) : name = requireText(name, 'name'),
       governorate = requireText(governorate, 'governorate'),
       nameAr = requireTextOrNull(nameAr, 'nameAr'),
       governorateAr = requireTextOrNull(governorateAr, 'governorateAr');

  final AreaId id;

  /// English display name, e.g. "Shoubra".
  final String name;

  /// Arabic name, when the administrator entered one. Searched alongside the
  /// English name; the interface itself is English in V1.
  final String? nameAr;

  /// e.g. "Cairo" or "Qalyubia". Labels read "{name}, {governorate}".
  final String governorate;

  /// The governorate's Arabic name.
  final String? governorateAr;

  /// The governorate's id, when the source carries it.
  final String? governorateId;

  /// The governorate's configured position, when the source carries it.
  final int? governorateOrder;

  /// Position in area pickers and filter lists.
  final int sortOrder;

  /// Whether the area is offered for new choices: the area, its governorate
  /// and the country are all switched on (the server's own rule).
  final bool active;

  /// Where the area is, when known.
  final double? latitude;
  final double? longitude;

  @override
  bool operator ==(Object other) =>
      other is Area &&
      other.id == id &&
      other.name == name &&
      other.nameAr == nameAr &&
      other.governorate == governorate &&
      other.governorateAr == governorateAr &&
      other.governorateId == governorateId &&
      other.governorateOrder == governorateOrder &&
      other.sortOrder == sortOrder &&
      other.active == active &&
      other.latitude == latitude &&
      other.longitude == longitude;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    nameAr,
    governorate,
    governorateAr,
    governorateId,
    governorateOrder,
    sortOrder,
    active,
    latitude,
    longitude,
  );

  @override
  String toString() => 'Area($id, $name, $governorate)';
}
