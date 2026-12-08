import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart'
    show PostgrestClient, PostgrestException;
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/demo/prototype_demo_data.dart';
import 'package:thanawia/data/listings/listing_query.dart';
import 'package:thanawia/data/listings/supabase_listings_repository.dart';

import '../../../tool/catalog/catalog_encoder.dart';

// SupabaseCatalogSource through the REAL database client (PostgREST), with the
// network replaced by a fake: what the app asks for, how it pages, and what
// happens when the server or the network fails.

/// Answers the catalog tables like the database API would, and records the
/// requests.
class _FakeApi extends http.BaseClient {
  _FakeApi(this.tables);

  final Map<String, List<Map<String, Object?>>> tables;
  final List<http.BaseRequest> requests = [];
  int? failWithStatus;
  Exception? failWithError;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request);
    final error = failWithError;
    if (error != null) throw error;
    final status = failWithStatus;
    if (status != null) {
      return _json(
        {
          'code': 'PGRST301',
          'message': 'JWT expired',
          'details': null,
          'hint': null,
        },
        status,
        request,
      );
    }
    final table = request.url.pathSegments.last;
    final rows = tables[table] ?? const [];
    final limit = int.tryParse(request.url.queryParameters['limit'] ?? '');
    final offset =
        int.tryParse(request.url.queryParameters['offset'] ?? '') ?? 0;
    final page = limit == null ? rows : rows.skip(offset).take(limit).toList();
    return _json(page, 200, request);
  }

  http.StreamedResponse _json(
    Object body,
    int status,
    http.BaseRequest request,
  ) => http.StreamedResponse(
    Stream.value(utf8.encode(jsonEncode(body))),
    status,
    request: request,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

Map<String, List<Map<String, Object?>>> _tables() {
  final rows = rowsFromSnapshot(prototypeDemoData().toSnapshot());
  return {
    'subjects': rows.subjects,
    'areas': rows.areas,
    'grades': rows.grades,
    'centers': rows.centers,
    'branches': rows.branches,
    'teachers': rows.teachers,
    'offerings': rows.offerings,
    'contact_channels': rows.contactChannels,
  };
}

SupabaseCatalogSource _source(_FakeApi api, {int pageSize = 1000}) =>
    SupabaseCatalogSource(
      PostgrestClient('https://example.test/rest/v1', httpClient: api),
      pageSize: pageSize,
    );

void main() {
  test('reads every catalog table, ordered, with the offering embeds', () async {
    final api = _FakeApi(_tables());
    final rows = await _source(api).fetch();

    expect(rows.teachers, hasLength(7));
    expect(rows.offerings, hasLength(13));
    expect(rows.offerings.first['schedule_slots'], isA<List<Object?>>());

    final byTable = {
      for (final r in api.requests) r.url.pathSegments.last: r.url,
    };
    expect(
      byTable.keys,
      containsAll([
        'subjects',
        'areas',
        'grades',
        'centers',
        'branches',
        'teachers',
        'offerings',
        'contact_channels',
        'track_subjects',
      ]),
    );
    // One embedded request for offerings (grades and slots together), not one
    // request per offering.
    final select = byTable['offerings']!.queryParameters['select']!;
    expect(select, contains('offering_grades(grade_id)'));
    expect(select, contains('schedule_slots('));
    // The education classification of each class (Phase 7A).
    expect(
      select,
      contains('system_id,track_scope,track_ids,academic_year_id'),
    );
    // Stable paging order, and no status filter: security is the database's job.
    for (final MapEntry(key: table, value: url) in byTable.entries) {
      expect(
        url.queryParameters['order'],
        startsWith(switch (table) {
          'track_subjects' => 'track_id.asc',
          'class_details' => 'offering_id.asc',
          'teacher_profile_details' || 'teacher_subjects' => 'teacher_id.asc',
          _ => 'id.asc',
        }),
      );
      expect(url.queryParameters.keys.any((k) => k == 'status'), isFalse);
    }
  });

  test('every request carries only the public read path (GET)', () async {
    final api = _FakeApi(_tables());
    await _source(api).fetch();
    expect(api.requests.map((r) => r.method).toSet(), {'GET'});
  });

  test('pages through a table bigger than one request', () async {
    final tables = _tables();
    final api = _FakeApi(tables);
    final rows = await _source(api, pageSize: 2).fetch();
    expect(rows.teachers, hasLength(7));
    expect(rows.offerings, hasLength(13));
    // 7 teachers at 2 per page: 4 requests; the last page is short.
    final teacherCalls = api.requests.where(
      (r) => r.url.pathSegments.last == 'teachers',
    );
    expect(teacherCalls, hasLength(4));
    // No row is lost or repeated.
    expect({for (final t in rows.teachers) t['id']}, hasLength(7));
  });

  test('the decoded rows give the same catalog as the demo data', () async {
    final api = _FakeApi(_tables());
    final repo = SupabaseListingsRepository(
      source: _source(api),
      clock: FixedClock(DateTime.utc(2026, 11, 17, 12)),
    );
    final page = (await repo.searchTeachers(TeacherSearch()) as Ok).value;
    expect((page as ListingPage).totalCount, 7);
  });

  test('an expired or refused request surfaces as a database error', () async {
    final api = _FakeApi(_tables())..failWithStatus = 401;
    await expectLater(_source(api).fetch(), throwsA(isA<PostgrestException>()));
    final repo = SupabaseListingsRepository(
      source: _source(api),
      clock: FixedClock(DateTime.utc(2026, 11, 17, 12)),
    );
    final result = await repo.subjects();
    expect(result, isA<Err<Object?>>());
    expect((result as Err).failure, isA<UnexpectedFailure>());
  });

  test('no network is an offline failure', () async {
    final api = _FakeApi(_tables())
      ..failWithError = const SocketException('Failed host lookup');
    final repo = SupabaseListingsRepository(
      source: _source(api),
      clock: FixedClock(DateTime.utc(2026, 11, 17, 12)),
    );
    final result = await repo.subjects();
    expect((result as Err).failure, isA<OfflineFailure>());
  });

  test('a request that never answers times out as offline', () async {
    final api = _FakeApi(_tables());
    final never = SupabaseCatalogSource(
      PostgrestClient('https://example.test/rest/v1', httpClient: _Hanging()),
      timeout: const Duration(milliseconds: 50),
    );
    final repo = SupabaseListingsRepository(
      source: never,
      clock: FixedClock(DateTime.utc(2026, 11, 17, 12)),
    );
    expect(api.requests, isEmpty);
    final result = await repo.subjects();
    expect((result as Err).failure, isA<OfflineFailure>());
  });
}

class _Hanging extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      Completer<http.StreamedResponse>().future;
}
