import '../models/center.dart';
import '../models/center_branch.dart';
import '../models/geo_location.dart';

/// Fictional centers and branches in the product vision's launch area
/// (Shoubra, Shoubra El Kheima, Rod El Farag, Ramses). Street addresses and
/// phone numbers are invented.
final List<Center> demoCenters = [
  Center(
    id: 'c01',
    name: 'Al-Nour Educational Center',
    description:
        'Secondary-school center with two branches in north Cairo. '
        'Offers science and language classes for Thanaweya Amma students.',
    contactPhone: '+20 10 0000 0101',
    lastUpdated: DateTime(2026, 11, 3),
  ),
  Center(
    id: 'c02',
    name: 'Horizon Academy',
    description:
        'Multi-subject academy with evening groups and a branch near Ramses.',
    contactPhone: '+20 10 0000 0102',
    lastUpdated: DateTime(2026, 11, 5),
  ),
  Center(
    id: 'c03',
    name: 'Bridge Center',
    description: 'Single-branch center in Shoubra focused on small groups.',
    contactPhone: '+20 10 0000 0103',
    lastUpdated: DateTime(2026, 10, 28),
  ),
  Center(
    id: 'c04',
    name: 'Qalyub Minds Center',
    description:
        'Center serving Shoubra El Kheima and Rod El Farag with weekend groups.',
    contactPhone: '+20 10 0000 0104',
    lastUpdated: DateTime(2026, 11, 2),
  ),
];

final List<CenterBranch> demoBranches = [
  CenterBranch(
    id: 'b01',
    centerId: 'c01',
    name: 'Shoubra',
    location: _shoubra('14 Shoubra Street'),
    phone: '+20 10 0000 0201',
  ),
  CenterBranch(
    id: 'b02',
    centerId: 'c01',
    name: 'Rod El Farag',
    location: _rodElFarag('3 El Teraa Street'),
    phone: '+20 10 0000 0202',
  ),
  CenterBranch(
    id: 'b03',
    centerId: 'c02',
    name: 'Shoubra El Kheima',
    location: _shoubraElKheima('21 Mostorod Road'),
    phone: '+20 10 0000 0203',
  ),
  CenterBranch(
    id: 'b04',
    centerId: 'c02',
    name: 'Ramses',
    location: _ramses('8 Ramses Square side street'),
    phone: '+20 10 0000 0204',
  ),
  CenterBranch(
    id: 'b05',
    centerId: 'c03',
    name: 'Shoubra',
    location: _shoubra('40 Khulusi Street'),
    phone: '+20 10 0000 0205',
  ),
  CenterBranch(
    id: 'b06',
    centerId: 'c04',
    name: 'Shoubra El Kheima',
    location: _shoubraElKheima('5 El Mahkama Street'),
    phone: '+20 10 0000 0206',
  ),
  CenterBranch(
    id: 'b07',
    centerId: 'c04',
    name: 'Rod El Farag',
    location: _rodElFarag('17 Shoubra Corniche'),
    phone: '+20 10 0000 0207',
  ),
];

GeoLocation _shoubra(String street) => GeoLocation(
  latitude: 30.1005,
  longitude: 31.2420,
  governorate: 'Cairo',
  city: 'Cairo',
  district: 'Shoubra',
  street: street,
);

GeoLocation _rodElFarag(String street) => GeoLocation(
  latitude: 30.0840,
  longitude: 31.2425,
  governorate: 'Cairo',
  city: 'Cairo',
  district: 'Rod El Farag',
  street: street,
);

GeoLocation _shoubraElKheima(String street) => GeoLocation(
  latitude: 30.1286,
  longitude: 31.2422,
  governorate: 'Qalyubia',
  city: 'Shoubra El Kheima',
  district: 'Shoubra El Kheima',
  street: street,
);

GeoLocation _ramses(String street) => GeoLocation(
  latitude: 30.0620,
  longitude: 31.2480,
  governorate: 'Cairo',
  city: 'Cairo',
  district: 'Ramses',
  street: street,
);
