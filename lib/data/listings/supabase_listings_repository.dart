import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/catalog/catalog_rows.dart';
import 'package:thanawia/data/catalog/catalog_snapshot.dart';
import 'package:thanawia/data/listings/listing_query.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/listings/listings_repository.dart';
import 'package:thanawia/data/listings/snapshot_listings_repository.dart';
import 'package:thanawia/data/models/area.dart';
import 'package:thanawia/data/models/grade.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/subject.dart';

/// Where the catalog rows come from. The real one reads the database; tests
/// give rows directly.
abstract interface class CatalogSource {
  /// Reads every catalog table. Throws on any problem (the repository turns it
  /// into a [Failure]).
  Future<CatalogRows> fetch();
}

/// Reads the catalog tables through the database API (PostgREST).
///
/// Row level security does the filtering: the public sees only **published**
/// teachers, centers, branches and offerings (and a branch only while its center
/// is published). The app asks for everything it is allowed to see and never
/// sends a status filter, so an unpublished record cannot leak by a missing
/// `where`.
final class SupabaseCatalogSource implements CatalogSource {
  SupabaseCatalogSource(
    this._rest, {
    this.pageSize = 1000,
    this.timeout = const Duration(seconds: 20),
  });

  final PostgrestClient _rest;

  /// Rows per request (the API's default maximum is 1000).
  final int pageSize;

  /// How long one table may take before the load counts as failed.
  final Duration timeout;

  @override
  Future<CatalogRows> fetch() async {
    final results = await Future.wait([
      // Every readable column: the active flag, and the Arabic name once
      // migration 40 is applied; an older schema must still load.
      _all('subjects', '*'),
      // Every readable column: the Arabic names, the parent governorate, the
      // active flag and the coordinates exist from migration 37 on.
      _all('areas', '*'),
      _all('grades', '*'),
      // Named columns: internal ones are not readable by clients (migration
      // 43), so `*` would be refused.
      _all(
        'centers',
        'id,name,name_ar,description,cover_path,logo_path,status,is_demo',
      ),
      _all(
        'branches',
        'id,center_id,name,area_id,address,opening_information,sort_order,'
            'verified_on,status,is_demo',
      ),
      _all(
        'teachers',
        'id,name,name_ar,main_subject_id,about,photo_path,status,is_demo,'
            'verification_status',
      ),
      _all(
        'offerings',
        'id,teacher_id,branch_id,subject_id,group_label,price_piasters,'
            'price_unit,price_verified_on,verified_on,center_handles_inquiries,'
            'status,is_demo,system_id,track_scope,track_ids,academic_year_id,'
            'offering_grades(grade_id),'
            'schedule_slots(day,start_time,end_time,valid_from,valid_until)',
      ),
      _all(
        'contact_channels',
        'id,teacher_id,center_id,branch_id,kind,phone_number,verified_on',
      ),
      _all('track_subjects', 'track_id,subject_id,active', order: 'track_id'),
      // The order and on/off state of each governorate and its country: an
      // area under a switched-off one is not offered for new choices.
      _all('governorates', 'id,sort_order,active,countries(active)'),
      _optional(
        'class_details',
        'offering_id,hosting,delivery_mode,title,description,group_name,'
            'area_id,online_platform',
        order: 'offering_id',
      ),
      _optional(
        'teacher_profile_details',
        'teacher_id,experience,qualifications,delivery_modes',
        order: 'teacher_id',
      ),
      _teacherLinks(),
      _optional(
        'teacher_subjects',
        'teacher_id,subject_id',
        order: 'teacher_id',
      ),
    ]);
    return CatalogRows(
      subjects: results[0],
      areas: results[1],
      grades: results[2],
      centers: results[3],
      branches: results[4],
      teachers: results[5],
      offerings: results[6],
      contactChannels: results[7],
      trackSubjects: results[8],
      governorates: results[9],
      classDetails: results[10],
      teacherDetails: results[11],
      teacherLinks: results[12],
      teacherSubjects: results[13],
    );
  }

  /// A table newer than the database may be (migrations 45 and 46): missing
  /// means "no such information", not a failed catalog. Anything else fails.
  Future<List<CatalogRow>> _optional(
    String table,
    String columns, {
    String order = 'id',
  }) async {
    try {
      return await _all(table, columns, order: order);
    } on PostgrestException catch (error) {
      if (error.code == 'PGRST205' || error.code == '42P01') return const [];
      rethrow;
    }
  }

  /// Before migration 54 there is no platform column to ask for.
  Future<List<CatalogRow>> _teacherLinks() async {
    const columns = 'id,teacher_id,kind,label,url,status';
    try {
      return await _optional('teacher_links', '$columns,platform');
    } on PostgrestException catch (error) {
      if (error.code != '42703') rethrow;
      return _optional('teacher_links', columns);
    }
  }

  Future<List<CatalogRow>> _all(
    String table,
    String columns, {
    String order = 'id',
  }) async {
    final rows = <CatalogRow>[];
    var from = 0;
    while (true) {
      final page = await _rest
          .from(table)
          .select(columns)
          .order(order, ascending: true)
          .range(from, from + pageSize - 1)
          .timeout(timeout);
      rows.addAll(page);
      if (page.length < pageSize) return rows;
      from += pageSize;
    }
  }
}

/// [ListingsRepository] on the real backend.
///
/// The catalog is read from the database (published records only, enforced by
/// row level security), turned into a validated [CatalogSnapshot], and searched
/// by the shared [SnapshotListingsRepository], the same engine the demo uses, so
/// matching, filtering and sorting are identical in both. The catalog is small
/// (tens to hundreds of listings per area), so one read per few minutes is
/// cheaper and faster than a request per keystroke; when it outgrows that, the
/// search moves into a database function behind this same interface.
///
/// **Resilience:** a load that fails while an earlier catalog is in memory keeps
/// showing the earlier one (stale but usable offline). With nothing in memory
/// the failure is returned: [OfflineFailure] when the network is the problem,
/// [UnexpectedFailure] otherwise, and the next call tries again (Retry).
final class SupabaseListingsRepository
    implements ListingsRepository, RefreshableListings {
  SupabaseListingsRepository({
    required this._source,
    required this._clock,
    this._images = const CatalogImageUrls.none(),
    this._maxAge = const Duration(minutes: 5),
  });

  final CatalogSource _source;
  final Clock _clock;
  final CatalogImageUrls _images;
  final Duration _maxAge;

  SnapshotListingsRepository? _engine;
  DateTime? _loadedAt;
  Future<Result<SnapshotListingsRepository>>? _loading;

  /// Forgets the loaded catalog so the next call reads the database again.
  @override
  void refresh() {
    _loadedAt = null;
  }

  Future<Result<SnapshotListingsRepository>> _ready() {
    final engine = _engine;
    final loadedAt = _loadedAt;
    if (engine != null &&
        loadedAt != null &&
        _clock.now().difference(loadedAt) < _maxAge) {
      return Future.value(Ok(engine));
    }
    return _loading ??= _load().whenComplete(() => _loading = null);
  }

  Future<Result<SnapshotListingsRepository>> _load() async {
    try {
      final rows = await _source.fetch();
      final snapshot = snapshotFromRows(rows, images: _images);
      final engine = SnapshotListingsRepository(
        clock: _clock,
        snapshot: snapshot,
      );
      _engine = engine;
      _loadedAt = _clock.now();
      return Ok(engine);
    } on Object catch (error) {
      final stale = _engine;
      if (stale != null) return Ok(stale);
      return Err(catalogFailure(error));
    }
  }

  Future<Result<T>> _with<T>(
    Future<Result<T>> Function(SnapshotListingsRepository engine) read,
  ) async {
    return switch (await _ready()) {
      Ok(:final value) => read(value),
      Err(:final failure) => Err(failure),
    };
  }

  @override
  Future<Result<List<Subject>>> subjects() => _with((e) => e.subjects());

  @override
  Future<Result<List<Grade>>> grades() => _with((e) => e.grades());

  @override
  Future<Result<List<Area>>> areas() => _with((e) => e.areas());

  @override
  Future<Result<Map<AcademicTrackId, Set<SubjectId>>?>> trackSubjects() =>
      _with((e) => e.trackSubjects());

  @override
  Future<Result<ListingPage<TeacherSummary>>> searchTeachers(
    TeacherSearch search,
  ) => _with((e) => e.searchTeachers(search));

  @override
  Future<Result<ListingPage<CenterSummary>>> searchCenters(
    CenterSearch search,
  ) => _with((e) => e.searchCenters(search));

  @override
  Future<Result<TeacherProfile>> teacherProfile(TeacherId id) =>
      _with((e) => e.teacherProfile(id));

  @override
  Future<Result<CenterProfile>> centerProfile(CenterId id) =>
      _with((e) => e.centerProfile(id));
}

/// What a catalog read that threw means for the screen: offline (Retry makes
/// sense when the connection is back) or an unexpected problem.
Failure catalogFailure(Object error) {
  if (error is TimeoutException) return const OfflineFailure();
  final text = error.toString();
  if (error is PostgrestException) {
    // A missing table means the catalog migration was not applied yet; say so in
    // the failure code so it shows in logs and in the Retry state's diagnostics.
    return UnexpectedFailure('postgrest ${error.code ?? ''}'.trim());
  }
  if (error is FormatException) {
    return UnexpectedFailure('catalog format: ${error.message}');
  }
  if (text.contains('SocketException') ||
      text.contains('Failed host lookup') ||
      text.contains('ClientException') ||
      text.contains('Connection') ||
      text.contains('HandshakeException')) {
    return const OfflineFailure();
  }
  return UnexpectedFailure(error.runtimeType.toString());
}
