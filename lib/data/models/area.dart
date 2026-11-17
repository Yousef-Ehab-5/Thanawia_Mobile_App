import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/model_validation.dart';

/// A district where branches are located, e.g. Shoubra in Cairo.
/// The final pilot area list is decision D8.
final class Area {
  Area({
    required this.id,
    required String name,
    required String governorate,
    required this.sortOrder,
  }) : name = requireText(name, 'name'),
       governorate = requireText(governorate, 'governorate');

  final AreaId id;

  /// English display name, e.g. "Shoubra".
  final String name;

  /// e.g. "Cairo" or "Qalyubia". Labels read "{name}, {governorate}".
  final String governorate;

  /// Position in area pickers and filter lists.
  final int sortOrder;

  @override
  bool operator ==(Object other) =>
      other is Area &&
      other.id == id &&
      other.name == name &&
      other.governorate == governorate &&
      other.sortOrder == sortOrder;

  @override
  int get hashCode => Object.hash(id, name, governorate, sortOrder);

  @override
  String toString() => 'Area($id, $name, $governorate)';
}
