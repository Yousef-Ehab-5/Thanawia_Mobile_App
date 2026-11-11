/// A physical location following the product vision's location model
/// (latitude, longitude, governorate, city, district, street).
class GeoLocation {
  const GeoLocation({
    required this.latitude,
    required this.longitude,
    required this.governorate,
    required this.city,
    required this.district,
    required this.street,
  });

  final double latitude;
  final double longitude;
  final String governorate;
  final String city;
  final String district;
  final String street;

  /// Human-readable single-line address.
  String get addressLine => '$street, $district, $city, $governorate';

  @override
  bool operator ==(Object other) =>
      other is GeoLocation &&
      other.latitude == latitude &&
      other.longitude == longitude &&
      other.governorate == governorate &&
      other.city == city &&
      other.district == district &&
      other.street == street;

  @override
  int get hashCode =>
      Object.hash(latitude, longitude, governorate, city, district, street);
}
