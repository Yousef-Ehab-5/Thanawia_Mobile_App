import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/cairo_time.dart';
import 'package:thanawia/core/calendar_math.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia_admin_dashboard/data/admin_account_repository.dart';
import 'package:thanawia_admin_dashboard/data/admin_attendance.dart';
import 'package:thanawia_admin_dashboard/data/admin_models.dart';
import 'package:thanawia_admin_dashboard/data/admin_repository.dart';
import 'package:thanawia_admin_dashboard/data/geography.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_sections.dart';
import 'package:thanawia_dashboard_kit/class_catalog.dart';
import 'package:thanawia_dashboard_kit/dashboard_router.dart';
import 'package:thanawia_dashboard_kit/image_picking.dart';
import 'package:thanawia_dashboard_kit/lifecycle_history.dart';
import 'package:thanawia_dashboard_kit/load_failure.dart';

/// Bumped by Refresh and after every change: every read watches it, so the
/// dashboard shows the server's state again (no optimistic updates).
final refreshTickProvider = NotifierProvider<RefreshTick, RefreshState>(
  RefreshTick.new,
);

final class RefreshState {
  const RefreshState(this.tick, this.at);

  final int tick;

  /// When the dashboard last read the server.
  final DateTime? at;
}

/// How often the dashboard reads again on its own (null: never, in tests).
final refreshIntervalProvider = Provider<Duration?>(
  (ref) => const Duration(minutes: 1),
);

class RefreshTick extends Notifier<RefreshState> {
  Timer? _timer;

  @override
  RefreshState build() {
    // Review queues and figures are read again every minute while open (no
    // live feed for administrators; the top bar says when it last read).
    final every = ref.watch(refreshIntervalProvider);
    if (every != null) _timer = Timer.periodic(every, (_) => refresh());
    ref.onDispose(() => _timer?.cancel());
    return RefreshState(0, ref.read(clockProvider).now());
  }

  void refresh() =>
      state = RefreshState(state.tick + 1, ref.read(clockProvider).now());
}

T _value<T>(Result<T> r) => switch (r) {
  Ok(:final value) => value,
  Err(:final failure) => throw LoadFailure(failure),
};

/// The search, filter and page of one list.
final class ListQuery {
  const ListQuery({this.search = '', this.filter = 'all', this.offset = 0});

  final String search;
  final String filter;
  final int offset;

  @override
  bool operator ==(Object other) =>
      other is ListQuery &&
      other.search == search &&
      other.filter == filter &&
      other.offset == offset;

  @override
  int get hashCode => Object.hash(search, filter, offset);
}

/// The lists of the dashboard, each with its own query.
enum AdminList {
  students,
  centers,
  branches,
  teachers,
  classes,
  registrations,
  bookings,
  invitations,
  grants,
  audit,
}

final listQueryProvider =
    NotifierProvider.family<ListQueryNotifier, ListQuery, AdminList>(
      ListQueryNotifier.new,
    );

class ListQueryNotifier extends Notifier<ListQuery> {
  ListQueryNotifier(this.list);

  final AdminList list;

  @override
  ListQuery build() {
    final section = _sectionOf[list];
    if (section == null) return const ListQuery();
    // Back, Forward and a typed address change what the list shows.
    ref.listen(dashboardLocationProvider, (_, next) {
      if (next.section == section) {
        state = _fromParams(next.params, state.search);
      }
    });
    final location = ref.read(dashboardLocationProvider);
    return location.section == section
        ? _fromParams(location.params, '')
        : const ListQuery();
  }

  ListQuery _fromParams(Map<String, String> params, String kept) => ListQuery(
    search: _publicSearch.contains(list) ? params['q'] ?? '' : kept,
    filter: params['filter'] ?? 'all',
    offset: (int.tryParse(params['page'] ?? '') ?? 0).clamp(0, 1000000),
  );

  /// What the address carries for this list.
  static Map<String, String> params(AdminList list, ListQuery q) => {
    if (_publicSearch.contains(list) && q.search.isNotEmpty) 'q': q.search,
    if (q.filter != 'all') 'filter': q.filter,
    if (q.offset > 0) 'page': '${q.offset}',
  };

  void _set(ListQuery next) {
    state = next;
    final section = _sectionOf[list];
    if (ref.read(dashboardLocationProvider).section != section) return;
    final values = params(list, next);
    ref.read(dashboardLocationProvider.notifier).change({
      'q': values['q'],
      'filter': values['filter'],
      'page': values['page'],
    });
  }

  void search(String text) =>
      _set(ListQuery(search: text.trim(), filter: state.filter));

  void filter(String value) =>
      _set(ListQuery(search: state.search, filter: value));

  void page(int offset) => _set(
    ListQuery(
      search: state.search,
      filter: state.filter,
      offset: offset < 0 ? 0 : offset,
    ),
  );
}

/// The lists whose filters and page live in the address, by section name.
/// Invitations and roles share one section, so they stay in memory.
const _sectionOf = {
  AdminList.students: 'students',
  AdminList.centers: 'centers',
  AdminList.branches: 'branches',
  AdminList.teachers: 'teachers',
  AdminList.classes: 'classes',
  AdminList.registrations: 'registrations',
  AdminList.bookings: 'bookings',
  AdminList.audit: 'audit',
};

/// Only searches over public records go into the address: a student's name
/// or an email would otherwise stay in the browser's history.
const _publicSearch = {
  AdminList.centers,
  AdminList.branches,
  AdminList.teachers,
  AdminList.classes,
};

/// The view choices of a section's list, for the address.
final sectionParamsProvider = Provider.autoDispose
    .family<Map<String, String>, AdminSection>((ref, section) {
      final list = _sectionOf.entries
          .where((e) => e.value == section.name)
          .firstOrNull
          ?.key;
      return list == null
          ? const {}
          : ListQueryNotifier.params(list, ref.watch(listQueryProvider(list)));
    });

/// A second filter some lists have (a role next to a status, an entity next
/// to an action).
final secondFilterProvider =
    NotifierProvider.family<SecondFilterNotifier, String, AdminList>(
      SecondFilterNotifier.new,
    );

class SecondFilterNotifier extends Notifier<String> {
  SecondFilterNotifier(this.list);

  final AdminList list;

  @override
  String build() => 'all';

  void choose(String value) {
    state = value;
    ref.read(listQueryProvider(list).notifier).page(0);
  }
}

AdminRepository _repo(Ref ref) {
  ref.watch(refreshTickProvider.select((s) => s.tick));
  return ref.watch(adminRepositoryProvider);
}

final identityProvider = Provider<AdminIdentity>(
  (ref) =>
      ref.watch(adminAccessProvider).value?.identity ??
      const AdminIdentity.none(),
);

final overviewProvider = FutureProvider.autoDispose<Overview>(
  (ref) async => _value(await _repo(ref).overview()),
);

/// Kept while the dashboard is open: the sidebar badge reads it.
final queuesProvider = FutureProvider<Queues>(
  (ref) async => _value(await _repo(ref).queues()),
);

final systemStatusProvider = FutureProvider.autoDispose<SystemStatus>(
  (ref) async => _value(await _repo(ref).systemStatus()),
);

final studentsProvider = FutureProvider.autoDispose<PageOf<StudentRow>>((
  ref,
) async {
  final q = ref.watch(listQueryProvider(AdminList.students));
  return _value(
    await _repo(
      ref,
    ).students(search: q.search, filter: q.filter, offset: q.offset),
  );
});

final studentDetailProvider = FutureProvider.autoDispose
    .family<StudentDetail, String>(
      (ref, id) async => _value(await _repo(ref).studentDetail(id)),
    );

final centersProvider = FutureProvider.autoDispose<PageOf<CenterRow>>((
  ref,
) async {
  final q = ref.watch(listQueryProvider(AdminList.centers));
  return _value(
    await _repo(
      ref,
    ).centers(search: q.search, filter: q.filter, offset: q.offset),
  );
});

final centerDetailProvider = FutureProvider.autoDispose
    .family<CenterDetail, String>(
      (ref, id) async => _value(await _repo(ref).centerDetail(id)),
    );

final branchesProvider = FutureProvider.autoDispose<PageOf<BranchRow>>((
  ref,
) async {
  final q = ref.watch(listQueryProvider(AdminList.branches));
  return _value(await _repo(ref).branches(search: q.search, offset: q.offset));
});

final teachersProvider = FutureProvider.autoDispose<PageOf<TeacherRow>>((
  ref,
) async {
  final q = ref.watch(listQueryProvider(AdminList.teachers));
  return _value(
    await _repo(
      ref,
    ).teachers(search: q.search, filter: q.filter, offset: q.offset),
  );
});

final teacherDetailProvider = FutureProvider.autoDispose
    .family<TeacherDetail, String>(
      (ref, id) async => _value(await _repo(ref).teacherDetail(id)),
    );

final invitationsProvider = FutureProvider.autoDispose<PageOf<InvitationRow>>((
  ref,
) async {
  final q = ref.watch(listQueryProvider(AdminList.invitations));
  final role = ref.watch(secondFilterProvider(AdminList.invitations));
  return _value(
    await _repo(
      ref,
    ).invitations(status: q.filter, role: role, offset: q.offset),
  );
});

final classesProvider = FutureProvider.autoDispose<PageOf<ClassRow>>((
  ref,
) async {
  final q = ref.watch(listQueryProvider(AdminList.classes));
  return _value(
    await _repo(
      ref,
    ).classes(search: q.search, status: q.filter, offset: q.offset),
  );
});

final registrationsProvider =
    FutureProvider.autoDispose<PageOf<RegistrationRow>>((ref) async {
      final q = ref.watch(listQueryProvider(AdminList.registrations));
      return _value(
        await _repo(
          ref,
        ).registrations(search: q.search, status: q.filter, offset: q.offset),
      );
    });

final bookingsProvider = FutureProvider.autoDispose<PageOf<BookingRow>>((
  ref,
) async {
  final q = ref.watch(listQueryProvider(AdminList.bookings));
  return _value(
    await _repo(
      ref,
    ).bookings(search: q.search, status: q.filter, offset: q.offset),
  );
});

/// The lifecycle history of a registration or booking: (entity, id).
final lifecycleHistoryProvider = FutureProvider.autoDispose
    .family<DashboardHistory, (String, String)>(
      (ref, key) async => _value(await _repo(ref).history(key.$1, key.$2)),
    );

final bookingDetailProvider = FutureProvider.autoDispose
    .family<BookingDetail, String>(
      (ref, id) async => _value(await _repo(ref).bookingDetail(id)),
    );

/// The class catalog (choices of a classification).
final classCatalogProvider = FutureProvider<ClassCatalog>(
  (ref) async => _value(await _repo(ref).classCatalog()),
);

/// The catalog stays while the dashboard is open (forms choose from it).
final catalogProvider = FutureProvider<Catalog>(
  (ref) async => _value(await _repo(ref).catalog()),
);

/// Countries, governorates and areas with how much each is used.
final geographyProvider = FutureProvider<Geography>(
  (ref) async => _value(await _repo(ref).geography()),
);

final grantsProvider = FutureProvider.autoDispose<PageOf<GrantRow>>((
  ref,
) async {
  final q = ref.watch(listQueryProvider(AdminList.grants));
  final role = ref.watch(secondFilterProvider(AdminList.grants));
  return _value(
    await _repo(
      ref,
    ).grants(role: role, status: q.filter, search: q.search, offset: q.offset),
  );
});

final auditProvider = FutureProvider.autoDispose<PageOf<AuditEntry>>((
  ref,
) async {
  final q = ref.watch(listQueryProvider(AdminList.audit));
  final entity = ref.watch(secondFilterProvider(AdminList.audit));
  return _value(
    await _repo(ref).auditLog(
      search: q.search,
      action: q.filter,
      entity: entity,
      offset: q.offset,
    ),
  );
});

/// The analytics range: the last [days] days up to today (Cairo).
final reportRangeProvider = NotifierProvider<ReportRange, int>(ReportRange.new);

class ReportRange extends Notifier<int> {
  @override
  int build() => 30;

  void choose(int days) => state = days;
}

final reportProvider = FutureProvider.autoDispose<AdminReport>((ref) async {
  final days = ref.watch(reportRangeProvider);
  final today = cairoDateOf(ref.read(clockProvider).now());
  return _value(await _repo(ref).report(today.addDays(-days + 1), today));
});

/// The attendance range (days up to today, Cairo) and the center filter.
final attendanceRangeProvider = NotifierProvider<AttendanceRange, int>(
  AttendanceRange.new,
);

class AttendanceRange extends Notifier<int> {
  @override
  int build() => 7;

  void choose(int days) => state = days;
}

final attendanceCenterProvider = NotifierProvider<AttendanceCenter, String?>(
  AttendanceCenter.new,
);

class AttendanceCenter extends Notifier<String?> {
  @override
  String? build() => null;

  void choose(String? centerId) => state = centerId;
}

/// Read again every 15 seconds while the attendance page is open (counts
/// only; no student data crosses this read).
final attendanceOverviewProvider =
    FutureProvider.autoDispose<AttendanceOverview>((ref) async {
      final days = ref.watch(attendanceRangeProvider);
      final center = ref.watch(attendanceCenterProvider);
      final every = ref.watch(attendancePollProvider);
      if (every != null) {
        final timer = Timer(every, ref.invalidateSelf);
        ref.onDispose(timer.cancel);
      }
      final today = cairoDateOf(ref.read(clockProvider).now());
      return _value(
        await _repo(
          ref,
        ).attendanceOverview(today.addDays(-days + 1), today, centerId: center),
      );
    });

/// How often the attendance page reads again by itself (null in tests).
final attendancePollProvider = Provider<Duration?>(
  (ref) => const Duration(seconds: 15),
);

/// The scan log: the result filter and how many entries are shown (pages of
/// 25 appended as "Show more" is chosen).
final scanResultFilterProvider = NotifierProvider<ScanResultFilter, String?>(
  ScanResultFilter.new,
);

class ScanResultFilter extends Notifier<String?> {
  @override
  String? build() => null;

  void choose(String? result) => state = result;
}

final scanLogPagesProvider = NotifierProvider.autoDispose<ScanLogPages, int>(
  ScanLogPages.new,
);

class ScanLogPages extends Notifier<int> {
  @override
  int build() {
    // A new filter starts again from the newest entries.
    ref.watch(scanResultFilterProvider);
    ref.watch(attendanceCenterProvider);
    return 1;
  }

  void more() => state = state + 1;
}

final scanLogProvider = FutureProvider.autoDispose<ScanLog>((ref) async {
  final pages = ref.watch(scanLogPagesProvider);
  final center = ref.watch(attendanceCenterProvider);
  final result = ref.watch(scanResultFilterProvider);
  final repo = _repo(ref);
  // Pages read one after the other and shown together.
  var all = const <ScanLogEntry>[];
  var total = 0;
  for (var i = 0; i < pages; i++) {
    final page = _value(
      await repo.scanLog(
        offset: i * pageSize,
        centerId: center,
        result: result,
      ),
    );
    all = [...all, ...page.rows];
    total = page.total;
    if (page.rows.length < pageSize) break;
  }
  return ScanLog(total: total, rows: all);
});

/// Every change an administrator makes, as intent methods. Each one goes to
/// the server, which checks the administrator again; on success the
/// dashboard reads again. The state is true while a change is sent.
final adminActionsProvider = NotifierProvider<AdminActions, bool>(
  AdminActions.new,
);

class AdminActions extends Notifier<bool> {
  @override
  bool build() => false;

  AdminRepository get _r => ref.read(adminRepositoryProvider);

  Future<ActionResult> _run(Future<ActionResult> Function() change) async {
    state = true;
    final result = await change();
    if (!ref.mounted) return result;
    state = false;
    if (result.ok) {
      ref.read(refreshTickProvider.notifier).refresh();
    } else if (result.message == adminMessage('not_found') ||
        result.message == adminMessage('mfa_required')) {
      // Access may have ended: check it again.
      ref.invalidate(adminAccessProvider);
    }
    return result;
  }

  Future<ActionResult> setSuspension(
    String accountId, {
    required bool suspend,
    required String reason,
  }) =>
      _run(() => _r.setSuspension(accountId, suspend: suspend, reason: reason));

  Future<ActionResult> saveCenter({
    required String? centerId,
    required String name,
    required String description,
    required bool isDemo,
  }) => _run(
    () => _r.saveCenter(
      centerId: centerId,
      name: name,
      description: description,
      isDemo: isDemo,
    ),
  );

  Future<ActionResult> setCenterState(
    String centerId,
    String action, {
    String? reason,
  }) => _run(() => _r.setCenterState(centerId, action, reason: reason));

  Future<ActionResult> uploadCenterCover(String centerId) =>
      _pickAnd((image) => _r.uploadCenterCover(centerId, image));

  Future<ActionResult> uploadTeacherPhoto(String teacherId) =>
      _pickAnd((image) => _r.uploadTeacherPhoto(teacherId, image));

  Future<ActionResult> _pickAnd(
    Future<ActionResult> Function(PickedImage) upload,
  ) async {
    final image = await ref.read(imageFilePickerProvider).pick();
    if (image == null) return const ActionResult(false, 'No photo chosen.');
    if (image.bytes.length > 2 * 1024 * 1024) {
      return const ActionResult(false, 'Choose a photo under 2 MB.');
    }
    return _run(() => upload(image));
  }

  Future<ActionResult> addContact({
    required String ownerKind,
    required String ownerId,
    required String kind,
    required String phone,
  }) => _run(
    () => _r.addContact(
      ownerKind: ownerKind,
      ownerId: ownerId,
      kind: kind,
      phone: phone,
    ),
  );

  Future<ActionResult> saveTeacher({
    required String? teacherId,
    required String name,
    required String subjectId,
    required String about,
    required bool isDemo,
  }) => _run(
    () => _r.saveTeacher(
      teacherId: teacherId,
      name: name,
      subjectId: subjectId,
      about: about,
      isDemo: isDemo,
    ),
  );

  Future<ActionResult> setTeacherState(
    String teacherId,
    String action, {
    String? reason,
  }) => _run(() => _r.setTeacherState(teacherId, action, reason: reason));

  Future<(ActionResult, NewInvitation?)> invite({
    required String role,
    required String? targetId,
    required String email,
  }) async {
    state = true;
    final (result, invitation) = await _r.invite(
      role: role,
      targetId: targetId,
      email: email,
    );
    if (!ref.mounted) return (result, invitation);
    state = false;
    if (result.ok) ref.read(refreshTickProvider.notifier).refresh();
    return (result, invitation);
  }

  Future<ActionResult> revokeInvitation(String id) =>
      _run(() => _r.revokeInvitation(id));

  Future<ActionResult> classifyClass(
    String classId,
    ClassClassification classification,
    String reason,
  ) => _run(() => _r.classifyClass(classId, classification, reason));

  Future<ActionResult> cancelBooking(String bookingId, String reason) =>
      _run(() => _r.cancelBooking(bookingId, reason));

  Future<ActionResult> saveCatalog(
    CatalogKind kind, {
    required String? id,
    required Map<String, Object?> data,
  }) => _run(() => _r.saveCatalog(kind, id: id, data: data));

  Future<ActionResult> setCatalogActive(
    CatalogKind kind,
    String id, {
    required bool active,
  }) => _run(() => _r.setCatalogActive(kind, id, active: active));

  Future<ActionResult> saveGovernorate({
    required String? id,
    required Map<String, Object?> data,
  }) => _run(() => _r.saveGovernorate(id: id, data: data));

  Future<ActionResult> saveArea({
    required String? id,
    required Map<String, Object?> data,
  }) => _run(() => _r.saveArea(id: id, data: data));

  Future<ActionResult> setGeoActive(
    String kind,
    String id, {
    required bool active,
    String? reason,
  }) => _run(() => _r.setGeoActive(kind, id, active: active, reason: reason));

  Future<ActionResult> deleteGeo(String kind, String id, String reason) =>
      _run(() => _r.deleteGeo(kind, id, reason));

  Future<ActionResult> revokeGrant(String grantId, String reason) =>
      _run(() => _r.revokeGrant(grantId, reason));

  Future<ActionResult> setAdminLevel(
    String grantId,
    String level,
    String reason,
  ) => _run(() => _r.setAdminLevel(grantId, level, reason));
}
