import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/catalog/catalog_rows.dart';
import 'package:thanawia/data/demo/prototype_demo_data.dart';
import 'package:thanawia/data/listings/listing_query.dart';
import 'package:thanawia/data/listings/supabase_listings_repository.dart';
import 'package:thanawia/data/models/ids.dart';

import '../../../tool/catalog/catalog_encoder.dart';

// SupabaseListingsRepository: loading, caching, the stale copy kept while
// offline, failures, and retry. The rows come from a fake source (the REST
// layer itself is tested in supabase_catalog_source_test.dart).

/// A clock the test can move.
class _Clock implements Clock {
  _Clock(this.value);
  DateTime value;

  @override
  DateTime now() => value;

  void advance(Duration d) => value = value.add(d);
}

/// A source that serves the demo catalog as rows, counts its reads, and can be
/// made to fail or to be slow.
class _FakeSource implements CatalogSource {
  _FakeSource() : rows = rowsFromSnapshot(prototypeDemoData().toSnapshot());

  CatalogRows rows;
  int reads = 0;
  Exception? failure;
  Completer<void>? gate;

  @override
  Future<CatalogRows> fetch() async {
    reads++;
    await gate?.future;
    final f = failure;
    if (f != null) throw f;
    return rows;
  }
}

SupabaseListingsRepository _repo(
  _FakeSource source,
  _Clock clock, {
  Duration maxAge = const Duration(minutes: 5),
}) => SupabaseListingsRepository(source: source, clock: clock, maxAge: maxAge);

T _ok<T>(Result<T> r) => (r as Ok<T>).value;
Failure _err<T>(Result<T> r) => (r as Err<T>).failure;

void main() {
  late _FakeSource source;
  late _Clock clock;

  setUp(() {
    source = _FakeSource();
    clock = _Clock(DateTime.utc(2026, 11, 17, 12));
  });

  group('loading', () {
    test('serves the catalog read from the source', () async {
      final repo = _repo(source, clock);
      final page = _ok(await repo.searchTeachers(TeacherSearch()));
      expect(page.totalCount, 7);
      expect(_ok(await repo.subjects()), hasLength(6));
      expect(_ok(await repo.grades()), hasLength(3));
      expect(_ok(await repo.areas()), hasLength(3));
      expect(_ok(await repo.searchCenters(CenterSearch())).totalCount, 3);
      expect(
        _ok(
          await repo.teacherProfile(const TeacherId('demo-teacher-omar-nabil')),
        ).teacher.name,
        'Omar Nabil',
      );
      expect(
        _ok(
          await repo.centerProfile(const CenterId('demo-center-horizon')),
        ).center.name,
        'Horizon Learning Center',
      );
    });

    test(
      'reads the source once for many calls (and once for simultaneous ones)',
      () async {
        final repo = _repo(source, clock);
        source.gate = Completer<void>();
        final calls = [
          repo.subjects(),
          repo.grades(),
          repo.searchTeachers(TeacherSearch()),
        ];
        expect(source.reads, 1, reason: 'simultaneous calls share one read');
        source.gate!.complete();
        await Future.wait(calls);
        await repo.areas();
        expect(source.reads, 1);
      },
    );

    test('reads again after the catalog is older than maxAge', () async {
      final repo = _repo(source, clock, maxAge: const Duration(minutes: 5));
      await repo.subjects();
      clock.advance(const Duration(minutes: 4));
      await repo.subjects();
      expect(source.reads, 1);
      clock.advance(const Duration(minutes: 2));
      await repo.subjects();
      expect(source.reads, 2);
    });

    test('refresh() forces a new read', () async {
      final repo = _repo(source, clock);
      await repo.subjects();
      repo.refresh();
      await repo.subjects();
      expect(source.reads, 2);
    });

    test('a change in the database shows after a refresh', () async {
      final repo = _repo(source, clock);
      expect(_ok(await repo.searchTeachers(TeacherSearch())).totalCount, 7);
      // A teacher is unpublished in the database.
      source.rows = CatalogRows(
        subjects: source.rows.subjects,
        areas: source.rows.areas,
        grades: source.rows.grades,
        centers: source.rows.centers,
        branches: source.rows.branches,
        teachers: [
          for (final t in source.rows.teachers)
            if (t['id'] == 'demo-teacher-omar-nabil')
              {...t, 'status': 'unlisted'}
            else
              t,
        ],
        offerings: source.rows.offerings,
      );
      repo.refresh();
      expect(_ok(await repo.searchTeachers(TeacherSearch())).totalCount, 6);
      expect(
        await repo.teacherProfile(const TeacherId('demo-teacher-omar-nabil')),
        isA<Err<Object?>>(),
      );
    });
  });

  group('when the catalog cannot be read', () {
    test(
      'offline with nothing loaded: an offline failure, then Retry works',
      () async {
        final repo = _repo(source, clock);
        source.failure = const SocketException('Failed host lookup');
        expect(_err(await repo.subjects()), isA<OfflineFailure>());
        expect(
          _err(await repo.searchTeachers(TeacherSearch())),
          isA<OfflineFailure>(),
        );
        // The connection is back: the next call tries again (no stuck error).
        source.failure = null;
        expect(_ok(await repo.searchTeachers(TeacherSearch())).totalCount, 7);
      },
    );

    test('a timeout is reported as offline', () async {
      final repo = _repo(source, clock);
      source.failure = TimeoutException('slow');
      expect(_err(await repo.subjects()), isA<OfflineFailure>());
    });

    test(
      'a database error is an unexpected failure that names the code',
      () async {
        final repo = _repo(source, clock);
        source.failure = const PostgrestException(
          message: 'relation "teachers" does not exist',
          code: '42P01',
        );
        final failure = _err(await repo.subjects());
        expect(failure, isA<UnexpectedFailure>());
        expect(failure.toString(), contains('42P01'));
      },
    );

    test(
      'rows the app does not understand fail the whole load (nothing half-shown)',
      () async {
        final repo = _repo(source, clock);
        source.rows = CatalogRows(
          subjects: source.rows.subjects,
          areas: source.rows.areas,
          grades: source.rows.grades,
          centers: source.rows.centers,
          branches: source.rows.branches,
          teachers: source.rows.teachers,
          offerings: [
            for (final o in source.rows.offerings)
              {...o, 'teacher_id': 'ghost'},
          ],
        );
        expect(
          _err(await repo.searchTeachers(TeacherSearch())),
          isA<UnexpectedFailure>(),
        );
      },
    );

    test(
      'once loaded, a failing refresh keeps showing the earlier catalog',
      () async {
        final repo = _repo(source, clock, maxAge: const Duration(minutes: 5));
        expect(_ok(await repo.searchTeachers(TeacherSearch())).totalCount, 7);
        clock.advance(const Duration(minutes: 10));
        source.failure = const SocketException('no network');
        // Stale but usable: the student can still browse what they already had.
        expect(_ok(await repo.searchTeachers(TeacherSearch())).totalCount, 7);
        expect(source.reads, 2);
      },
    );
  });

  group('catalogFailure', () {
    test('network problems are offline', () {
      expect(catalogFailure(const SocketException('x')), isA<OfflineFailure>());
      expect(catalogFailure(TimeoutException('x')), isA<OfflineFailure>());
      expect(
        catalogFailure(Exception('Failed host lookup: example')),
        isA<OfflineFailure>(),
      );
      expect(
        catalogFailure(Exception('ClientException: connection closed')),
        isA<OfflineFailure>(),
      );
    });

    test('everything else is unexpected', () {
      expect(catalogFailure(StateError('boom')), isA<UnexpectedFailure>());
      expect(
        catalogFailure(const FormatException('bad')),
        isA<UnexpectedFailure>(),
      );
      expect(
        catalogFailure(
          const PostgrestException(message: 'denied', code: '42501'),
        ),
        isA<UnexpectedFailure>(),
      );
    });
  });
}
