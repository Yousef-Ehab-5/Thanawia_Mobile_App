import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/catalog/area_cache.dart';
import 'package:thanawia/data/catalog/catalog_rows.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_listings_repository.dart';
import 'package:thanawia/data/listings/listing_query.dart';
import 'package:thanawia/data/models/area.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/data/profile/study_rules.dart';

// Geography is managed data (migration 37): areas come from the database, may
// be switched off, carry Arabic names, and a new one needs no app update.

Area _area(
  String id,
  String name, {
  String? nameAr,
  String governorate = 'Cairo',
  String? governorateAr,
  bool active = true,
  int order = 1,
}) => Area(
  id: AreaId(id),
  name: name,
  nameAr: nameAr,
  governorate: governorate,
  governorateAr: governorateAr,
  active: active,
  sortOrder: order,
);

void main() {
  group('StudyCatalog areas', () {
    test('withAreas keeps the systems, grades and tracks', () {
      final catalog = bundledStudyCatalog.withAreas([
        _area('dokki', 'Dokki', governorate: 'Giza'),
      ]);
      expect(catalog.areas.single.id, const AreaId('dokki'));
      expect(catalog.systems, bundledStudyCatalog.systems);
      expect(catalog.grades, bundledStudyCatalog.grades);
      expect(catalog.areasKnown, isTrue);
    });

    test('an empty list means the areas are not known yet', () {
      final catalog = bundledStudyCatalog.withAreas(const []);
      expect(catalog.areas, isEmpty);
      expect(catalog.areasKnown, isFalse);
    });

    test('pickers offer active areas and the one already chosen', () {
      final catalog = bundledStudyCatalog.withAreas([
        _area('a', 'A'),
        _area('b', 'B', active: false, order: 2),
        _area('c', 'C', active: false, order: 3),
      ]);
      expect(catalog.selectableAreas().map((a) => a.id.value), ['a']);
      expect(
        catalog.selectableAreas(const AreaId('b')).map((a) => a.id.value),
        ['a', 'b'],
      );
      // All areas stay known, so a stored area is still recognised.
      expect(catalog.area(const AreaId('c')), isNotNull);
    });
  });

  group('checkStudy with changing areas', () {
    const student = StudentPreferences(
      gradeId: secondary3,
      systemChoice: DecidedSystem(thanaweyaAmma),
      trackId: taScience,
      areaId: AreaId('dokki'),
    );

    test('a stored area that was switched off is kept and complete', () {
      final catalog = bundledStudyCatalog.withAreas([
        _area('dokki', 'Dokki', governorate: 'Giza', active: false),
        _area('other', 'Other', order: 2),
      ]);
      final check = checkStudy(catalog, student);
      expect(check.complete, isTrue);
      expect(check.clearedAny, isFalse);
      expect(check.valid.areaId, const AreaId('dokki'));
    });

    test('with the list known, an area that is not in it is dropped', () {
      final catalog = bundledStudyCatalog.withAreas([_area('other', 'Other')]);
      final check = checkStudy(catalog, student);
      expect(check.complete, isFalse);
      expect(check.clearedAny, isTrue);
      expect(check.valid.areaId, isNull);
    });

    test('with no list at all the area is kept, not dropped (offline)', () {
      final catalog = bundledStudyCatalog.withAreas(const []);
      final check = checkStudy(catalog, student);
      expect(check.complete, isTrue);
      expect(check.clearedAny, isFalse);
      expect(check.valid.areaId, const AreaId('dokki'));
    });
  });

  group('the copy of the areas kept on the device', () {
    test('encodes and decodes everything', () {
      final areas = [
        _area(
          'dokki',
          'Dokki',
          nameAr: 'الدقي',
          governorate: 'Giza',
          governorateAr: 'الجيزة',
          order: 4,
        ),
        _area('old', 'Old', active: false),
      ];
      final decoded = decodeAreas(encodeAreas(areas));
      expect(decoded, areas);
    });

    test('anything unreadable gives an empty list, never an error', () {
      expect(decodeAreas('not json'), isEmpty);
      expect(decodeAreas('{"a":1}'), isEmpty);
      expect(decodeAreas('[{"id":1}]'), isEmpty);
    });
  });

  group('rows from the database', () {
    test('the new area columns are read', () {
      const rows = CatalogRows(
        subjects: [],
        areas: [
          {
            'id': 'dokki',
            'name': 'Dokki',
            'name_ar': 'الدقي',
            'governorate': 'Giza',
            'governorate_ar': 'الجيزة',
            'governorate_id': 'giza',
            'sort_order': 4,
            'active': false,
            'latitude': 30.038,
            'longitude': 31,
          },
        ],
        grades: [],
        centers: [],
        branches: [],
        teachers: [],
        offerings: [],
        contactChannels: [],
        trackSubjects: [],
      );
      final area = snapshotFromRows(rows).areas.single;
      expect(area.nameAr, 'الدقي');
      expect(area.governorateAr, 'الجيزة');
      expect(area.governorateId, 'giza');
      expect(area.active, isFalse);
      expect(area.latitude, 30.038);
      expect(area.longitude, 31.0);
    });

    test('an older schema without the columns still loads', () {
      const rows = CatalogRows(
        subjects: [],
        areas: [
          {
            'id': 'shoubra',
            'name': 'Shoubra',
            'governorate': 'Cairo',
            'sort_order': 1,
          },
        ],
        grades: [],
        centers: [],
        branches: [],
        teachers: [],
        offerings: [],
        contactChannels: [],
        trackSubjects: [],
      );
      final area = snapshotFromRows(rows).areas.single;
      expect(area.active, isTrue);
      expect(area.nameAr, isNull);
    });
  });

  group('search by area name', () {
    final clock = FixedClock(DateTime.utc(2026, 11, 17, 12));

    DemoListingsRepository repo() {
      final data = approvedDemoData();
      return DemoListingsRepository(
        clock: clock,
        data: data.copyWith(
          areas: [
            for (final a in data.areas)
              Area(
                id: a.id,
                name: a.name,
                nameAr: a.id == const AreaId('shoubra') ? 'شبرا' : null,
                governorate: a.governorate,
                governorateAr: a.governorate == 'Cairo' ? 'القاهرة' : null,
                sortOrder: a.sortOrder,
              ),
          ],
        ),
      );
    }

    int count(Result<dynamic> r) => switch (r) {
      Ok(:final value) => (value as dynamic).totalCount as int,
      _ => -1,
    };

    test('centers are found by the Arabic name of their area', () async {
      final r = repo();
      final byArabic = await r.searchCenters(
        CenterSearch(filters: ListingFilters(query: 'شبرا')),
      );
      final byEnglish = await r.searchCenters(
        CenterSearch(filters: ListingFilters(query: 'Shoubra')),
      );
      expect(count(byArabic), greaterThan(0));
      expect(count(byArabic), count(byEnglish));
    });

    test('the governorate name works too, in either language', () async {
      final r = repo();
      final arabic = await r.searchCenters(
        CenterSearch(filters: ListingFilters(query: 'القاهرة')),
      );
      final english = await r.searchCenters(
        CenterSearch(filters: ListingFilters(query: 'cairo')),
      );
      expect(count(arabic), greaterThan(0));
      expect(count(arabic), count(english));
    });

    test('spelling variants still match (alef, ta marbuta)', () async {
      final r = repo();
      final plain = await r.searchCenters(
        CenterSearch(filters: ListingFilters(query: 'القاهره')),
      );
      expect(count(plain), greaterThan(0));
    });
  });
}
