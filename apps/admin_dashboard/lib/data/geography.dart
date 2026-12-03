import 'package:thanawia/core/search_text.dart';
import 'package:thanawia/core/value_equality.dart';

// Geography (migration 37): Country -> Governorate -> Area, with how much each
// place is used. Counts are the server's; the dashboard derives only labels.

typedef GeoJson = Map<String, dynamic>;

int _n(Object? v) => (v as num?)?.toInt() ?? 0;
double? _d(Object? v) => (v as num?)?.toDouble();

final class GeoCountry with ValueEquality {
  const GeoCountry({
    required this.id,
    required this.name,
    required this.nameAr,
    required this.active,
  });

  factory GeoCountry.fromJson(GeoJson j) => GeoCountry(
    id: j['id'] as String,
    name: j['name'] as String,
    nameAr: j['name_ar'] as String?,
    active: j['active'] as bool,
  );

  final String id;
  final String name;
  final String? nameAr;
  final bool active;

  @override
  List<Object?> get props => [id, name, nameAr, active];
}

final class GeoGovernorate with ValueEquality {
  const GeoGovernorate({
    required this.id,
    required this.countryId,
    required this.name,
    required this.nameAr,
    required this.active,
    required this.sortOrder,
    required this.latitude,
    required this.longitude,
    required this.areas,
    required this.areasActive,
    required this.centers,
    required this.students,
  });

  factory GeoGovernorate.fromJson(GeoJson j) => GeoGovernorate(
    id: j['id'] as String,
    countryId: j['country_id'] as String,
    name: j['name'] as String,
    nameAr: j['name_ar'] as String?,
    active: j['active'] as bool,
    sortOrder: _n(j['sort_order']),
    latitude: _d(j['latitude']),
    longitude: _d(j['longitude']),
    areas: _n(j['areas']),
    areasActive: _n(j['areas_active']),
    centers: _n(j['centers']),
    students: _n(j['students']),
  );

  final String id;
  final String countryId;
  final String name;
  final String? nameAr;
  final bool active;
  final int sortOrder;
  final double? latitude;
  final double? longitude;
  final int areas;
  final int areasActive;

  /// Centers with a branch in one of its areas.
  final int centers;
  final int students;

  /// Nothing refers to it: it can be deleted (it has no areas).
  bool get deletable => areas == 0;

  @override
  List<Object?> get props => [
    id,
    countryId,
    name,
    nameAr,
    active,
    sortOrder,
    latitude,
    longitude,
    areas,
    areasActive,
    centers,
    students,
  ];
}

final class GeoArea with ValueEquality {
  const GeoArea({
    required this.id,
    required this.governorateId,
    required this.name,
    required this.nameAr,
    required this.active,
    required this.sortOrder,
    required this.latitude,
    required this.longitude,
    required this.branches,
    required this.centers,
    required this.centersListed,
    required this.teachers,
    required this.students,
  });

  factory GeoArea.fromJson(GeoJson j) => GeoArea(
    id: j['id'] as String,
    governorateId: j['governorate_id'] as String,
    name: j['name'] as String,
    nameAr: j['name_ar'] as String?,
    active: j['active'] as bool,
    sortOrder: _n(j['sort_order']),
    latitude: _d(j['latitude']),
    longitude: _d(j['longitude']),
    branches: _n(j['branches']),
    centers: _n(j['centers']),
    centersListed: _n(j['centers_listed']),
    teachers: _n(j['teachers']),
    students: _n(j['students']),
  );

  final String id;
  final String governorateId;
  final String name;
  final String? nameAr;
  final bool active;
  final int sortOrder;
  final double? latitude;
  final double? longitude;
  final int branches;

  /// Centers with a branch here, and how many of them are listed to students.
  final int centers;
  final int centersListed;
  final int teachers;
  final int students;

  /// Whether branches or students use it. A used area is never deleted; it is
  /// switched off instead.
  bool get inUse => branches > 0 || students > 0;

  /// Matches [query] in English or Arabic (case, Arabic diacritics and letter
  /// variants ignored), also through [governorate].
  bool matches(String query, GeoGovernorate? governorate) {
    final q = normalizeSearchText(query);
    if (q.isEmpty) return true;
    return [
      name,
      nameAr,
      governorate?.name,
      governorate?.nameAr,
    ].any((t) => t != null && normalizeSearchText(t).contains(q));
  }

  @override
  List<Object?> get props => [
    id,
    governorateId,
    name,
    nameAr,
    active,
    sortOrder,
    latitude,
    longitude,
    branches,
    centers,
    centersListed,
    teachers,
    students,
  ];
}

final class Geography with ValueEquality {
  const Geography({
    required this.countries,
    required this.governorates,
    required this.areas,
  });

  factory Geography.fromJson(GeoJson j) => Geography(
    countries: [
      for (final c in j['countries'] as List) GeoCountry.fromJson(c as GeoJson),
    ],
    governorates: [
      for (final g in j['governorates'] as List)
        GeoGovernorate.fromJson(g as GeoJson),
    ],
    areas: [for (final a in j['areas'] as List) GeoArea.fromJson(a as GeoJson)],
  );

  final List<GeoCountry> countries;
  final List<GeoGovernorate> governorates;
  final List<GeoArea> areas;

  GeoGovernorate? governorate(String id) =>
      governorates.where((g) => g.id == id).firstOrNull;

  List<GeoArea> areasOf(String governorateId) => [
    for (final a in areas)
      if (a.governorateId == governorateId) a,
  ];

  @override
  List<Object?> get props => [countries, governorates, areas];
}

/// A place with a similar or equal name, found before saving.
final class SimilarArea with ValueEquality {
  const SimilarArea({
    required this.id,
    required this.name,
    required this.nameAr,
    required this.governorate,
    required this.sameGovernorate,
    required this.exact,
  });

  factory SimilarArea.fromJson(GeoJson j) => SimilarArea(
    id: j['id'] as String,
    name: j['name'] as String,
    nameAr: j['name_ar'] as String?,
    governorate: j['governorate'] as String,
    sameGovernorate: j['same_governorate'] as bool,
    exact: j['exact'] as bool,
  );

  final String id;
  final String name;
  final String? nameAr;
  final String governorate;
  final bool sameGovernorate;
  final bool exact;

  @override
  List<Object?> get props => [
    id,
    name,
    nameAr,
    governorate,
    sameGovernorate,
    exact,
  ];
}
