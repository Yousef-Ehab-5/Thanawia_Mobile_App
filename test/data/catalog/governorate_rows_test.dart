import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/location_choices.dart';
import 'package:thanawia/data/catalog/area_cache.dart';
import 'package:thanawia/data/catalog/catalog_rows.dart';
import 'package:thanawia/display/location_choices.dart';
import 'package:thanawia/l10n/generated/app_localizations_en.dart';

// Areas follow their governorate and country, as the server does: an area under
// a switched-off one is not offered for new choices, and governorates keep their
// configured order. Names here are made-up test values.

CatalogRow _area(String id, String governorate, int order, {bool on = true}) =>
    {
      'id': id,
      'name': 'Area $id',
      'governorate': 'Gov $governorate',
      'governorate_id': governorate,
      'sort_order': order,
      'active': on,
    };

CatalogRow _governorate(
  String id,
  int order, {
  bool on = true,
  bool countryOn = true,
}) => {
  'id': id,
  'sort_order': order,
  'active': on,
  'countries': {'active': countryOn},
};

CatalogRows _rows(List<CatalogRow> areas, List<CatalogRow> governorates) =>
    CatalogRows(
      subjects: const [],
      areas: areas,
      grades: const [],
      centers: const [],
      branches: const [],
      teachers: const [],
      offerings: const [],
      governorates: governorates,
    );

void main() {
  final snapshot = snapshotFromRows(
    _rows(
      [
        _area('a1', 'g-second', 1),
        _area('b1', 'g-first', 2),
        _area('c1', 'g-off', 3),
        _area('d1', 'g-country-off', 4),
        _area('a2', 'g-second', 5, on: false),
      ],
      [
        _governorate('g-second', 2),
        _governorate('g-first', 1),
        _governorate('g-off', 3, on: false),
        _governorate('g-country-off', 4, countryOn: false),
      ],
    ),
  );
  bool offered(String id) =>
      snapshot.areas.singleWhere((a) => a.id.value == id).active;

  test('a switched-off governorate or country withdraws its areas', () {
    expect(offered('a1'), isTrue);
    expect(offered('b1'), isTrue);
    expect(offered('c1'), isFalse);
    expect(offered('d1'), isFalse);
    expect(offered('a2'), isFalse);
  });

  test('governorates follow their configured order in the picker', () {
    final view = LocationView(
      places: locationPlaces([
        for (final a in snapshot.areas)
          if (a.active) a,
      ], AppLocalizationsEn()),
      status: LocationListStatus.ready,
    );
    expect(view.groups.map((g) => g.key), ['g-first', 'g-second']);
  });

  test('the device copy keeps the governorate order', () {
    final copy = decodeAreas(encodeAreas(snapshot.areas));
    expect(copy, snapshot.areas);
    expect(copy.first.governorateOrder, 2);
  });
}
