import 'geo_location.dart';

/// A physical branch of a center. Teachers are assigned to branches, not to
/// centers, because a teacher may teach at only some of a center's branches.
class CenterBranch {
  const CenterBranch({
    required this.id,
    required this.centerId,
    required this.name,
    required this.location,
    required this.phone,
  });

  final String id;
  final String centerId;

  /// Short branch label, usually the district (e.g. "Shoubra").
  final String name;
  final GeoLocation location;
  final String phone;

  CenterBranch copyWith({String? name, GeoLocation? location, String? phone}) {
    return CenterBranch(
      id: id,
      centerId: centerId,
      name: name ?? this.name,
      location: location ?? this.location,
      phone: phone ?? this.phone,
    );
  }

  @override
  bool operator ==(Object other) => other is CenterBranch && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'CenterBranch($id, $name)';
}
