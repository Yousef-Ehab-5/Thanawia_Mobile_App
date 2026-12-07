@Tags(['local_postgrest'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestClient;
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/catalog/study_reference.dart';
import 'package:thanawia/data/listings/listing_query.dart';
import 'package:thanawia/data/listings/supabase_listings_repository.dart';
import 'package:thanawia/data/models/ids.dart';

import 'local_rest.dart';

// LOCAL TEST DATABASE (PostgreSQL + PostgREST, not hosted Supabase): the
// real-catalog mode over the real API. A request that carries
// `x-thanawia-catalog: real` sees no fictional record; one that does not sees
// everything (the isolated fixtures configuration). Migrations 37 and 38.
// Needs the rows of supabase/local-postgres/real_catalog_rows.sql.

PostgrestClient _client({required bool real}) => PostgrestClient(
  LocalRest.url,
  headers: {if (real) 'x-thanawia-catalog': 'real'},
);

SupabaseListingsRepository _repo({required bool real}) =>
    SupabaseListingsRepository(
      source: SupabaseCatalogSource(_client(real: real)),
      clock: const SystemClock(),
    );

void main() {
  final problem = LocalRest.problem;

  test('the real catalog sees no fictional center or teacher', () async {
    final real = _repo(real: true);
    final centers = switch (await real.searchCenters(CenterSearch())) {
      Ok(:final value) => value.items,
      Err(:final failure) => fail('$failure'),
    };
    expect(centers.where((c) => c.center.isDemo), isEmpty);
    expect(centers.map((c) => c.center.name), contains('RC Real Center'));
    expect(
      centers.map((c) => c.center.name),
      isNot(contains('RC Fictional Center')),
    );

    final teachers = switch (await real.searchTeachers(TeacherSearch())) {
      Ok(:final value) => value.items,
      Err(:final failure) => fail('$failure'),
    };
    expect(teachers.where((t) => t.teacher.isDemo), isEmpty);
    expect(teachers.map((t) => t.teacher.name), contains('RC Real Teacher'));
  }, skip: problem);

  test('the fixtures configuration still sees everything', () async {
    final all = _repo(real: false);
    final centers = switch (await all.searchCenters(CenterSearch())) {
      Ok(:final value) => value.items,
      Err(:final failure) => fail('$failure'),
    };
    expect(centers.map((c) => c.center.name), contains('RC Fictional Center'));
    expect(centers.map((c) => c.center.name), contains('RC Real Center'));
  }, skip: problem);

  test(
    'the areas, with Arabic names and the active flag, come from the database',
    () async {
      final areas = switch (await _repo(real: true).areas()) {
        Ok(:final value) => value,
        Err(:final failure) => fail('$failure'),
      };
      final shoubra = areas.firstWhere((a) => a.id == const AreaId('shoubra'));
      expect(shoubra.nameAr, isNotNull);
      expect(shoubra.governorate, 'Cairo');
      expect(shoubra.governorateId, 'cairo');
      expect(shoubra.active, isTrue);
      // Replacing the areas leaves the systems and tracks as they are.
      final catalog = bundledStudyCatalog.withAreas(areas);
      expect(catalog.area(const AreaId('shoubra')), isNotNull);
      expect(catalog.systems, bundledStudyCatalog.systems);
    },
    skip: problem,
  );

  test(
    'the education systems, grades and tracks come from the database',
    () async {
      final repository = SupabaseStudyReferenceRepository(_client(real: true));
      final reference = switch (await repository.load()) {
        Ok(:final value) => value,
        Err(:final failure) => fail('$failure'),
      };
      // A freshly migrated database holds the approved mapping, so what the app
      // ships for its first run and what the database says agree.
      final live = bundledStudyCatalog.withReference(reference);
      for (final system in bundledStudyCatalog.systems) {
        expect(live.system(system.id)?.name, system.name);
        for (final grade in bundledStudyCatalog.grades) {
          expect(live.grade(grade.id)?.level, grade.level);
          expect(
            live.tracksFor(system.id, grade.id).map((t) => t.id).toSet(),
            bundledStudyCatalog
                .tracksFor(system.id, grade.id)
                .map((t) => t.id)
                .toSet(),
            reason: '${system.id} ${grade.id}',
          );
        }
      }
    },
    skip: problem,
  );

  test('a spoofed header can only hide records, never reveal any', () async {
    // Any other value behaves like no header at all (everything the visitor
    // may already read); it never exposes an unpublished or private row.
    final odd = PostgrestClient(
      LocalRest.url,
      headers: {'x-thanawia-catalog': 'everything'},
    );
    final rows = await odd.from('centers').select('id,status');
    expect(rows.every((r) => r['status'] == 'published'), isTrue);
  }, skip: problem);
}
