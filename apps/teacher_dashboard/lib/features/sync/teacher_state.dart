import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/calendar_math.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/infrastructure_providers.dart';

import 'package:thanawia_dashboard_kit/image_picking.dart';
import 'package:thanawia_dashboard_kit/load_failure.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_account_repository.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_attendance.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_change_feed.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_models.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_repository.dart';

/// How often the dashboard reads again without a live signal (`null` in
/// tests: only on demand). While live, three times slower as a safety net.
final refreshIntervalProvider = Provider<Duration?>(
  (ref) => const Duration(seconds: 20),
);

/// The teacher record the dashboard shows (one account normally has one).
final selectedTeacherProvider =
    NotifierProvider<SelectedTeacher, TeacherAccess?>(SelectedTeacher.new);

class SelectedTeacher extends Notifier<TeacherAccess?> {
  @override
  TeacherAccess? build() {
    final access = ref.watch(teacherAccessProvider).value ?? const [];
    return access.isEmpty ? null : access.first;
  }

  void choose(TeacherAccess teacher) => state = teacher;
}

/// The id every read uses; reads fail fast without one.
final currentTeacherIdProvider = Provider<String>((ref) {
  final teacher = ref.watch(selectedTeacherProvider);
  if (teacher == null) throw StateError('No teacher selected');
  return teacher.teacherId;
});

final class SyncState with ValueEquality {
  const SyncState({required this.tick, required this.live, this.updatedAt});

  /// Increases each time everything should be read again.
  final int tick;

  /// Realtime connected (changes arrive as they happen).
  final bool live;
  final DateTime? updatedAt;

  @override
  List<Object?> get props => [tick, live, updatedAt];
}

/// Live signals and polling for the selected teacher. Rebuilt (and its
/// subscription closed) when the account or the teacher changes, and closed
/// at sign-out.
final teacherSyncProvider = NotifierProvider<TeacherSync, SyncState>(
  TeacherSync.new,
);

class TeacherSync extends Notifier<SyncState> {
  Timer? _timer;
  Timer? _debounce;
  StreamSubscription<LiveEvent>? _live;

  @override
  SyncState build() {
    ref.watch(accountIdProvider);
    final teacher = ref.watch(selectedTeacherProvider);
    final every = ref.watch(refreshIntervalProvider);
    final feed = ref.watch(teacherChangeFeedProvider);
    ref.onDispose(() {
      _timer?.cancel();
      _debounce?.cancel();
      unawaited(_live?.cancel());
    });
    _restart(every, live: false);
    if (teacher != null && feed != null) {
      _live = feed.watch(teacher.teacherId).listen((event) {
        switch (event) {
          case LiveEvent.connected || LiveEvent.lost:
            final live = event == LiveEvent.connected;
            if (live == state.live) return;
            state = SyncState(
              tick: state.tick,
              live: live,
              updatedAt: state.updatedAt,
            );
            _restart(every, live: live);
          case LiveEvent.changed:
            _debounce?.cancel();
            _debounce = Timer(const Duration(milliseconds: 600), refresh);
        }
      });
    }
    return SyncState(tick: 0, live: false, updatedAt: _now());
  }

  DateTime _now() => ref.read(clockProvider).now();

  void _restart(Duration? every, {required bool live}) {
    _timer?.cancel();
    if (every == null) return;
    _timer = Timer.periodic(live ? every * 3 : every, (_) => refresh());
  }

  /// Read everything again (after a live signal, a timer, a change or the
  /// Refresh button).
  void refresh() => state = SyncState(
    tick: state.tick + 1,
    live: state.live,
    updatedAt: _now(),
  );
}

/// Runs a read for the selected teacher; a failure becomes a [LoadFailure].
Future<T> _load<T>(
  Ref ref,
  Future<Result<T>> Function(TeacherRepository repo, String teacherId) read,
) async {
  ref.watch(teacherSyncProvider.select((s) => s.tick));
  final id = ref.watch(currentTeacherIdProvider);
  final result = await read(ref.read(teacherRepositoryProvider), id);
  return switch (result) {
    Ok(:final value) => value,
    Err(:final failure) => throw LoadFailure(failure),
  };
}

final overviewProvider = FutureProvider.autoDispose<TeacherOverview>(
  (ref) => _load(ref, (repo, id) => repo.overview(id)),
);

final classesProvider = FutureProvider.autoDispose<List<TeacherClass>>(
  (ref) => _load(ref, (repo, id) => repo.classes(id)),
);

final rosterProvider = FutureProvider.autoDispose<List<RosterEntry>>(
  (ref) => _load(ref, (repo, id) => repo.roster(id)),
);

final centersProvider = FutureProvider.autoDispose<List<CenterAffiliation>>(
  (ref) => _load(ref, (repo, id) => repo.centers(id)),
);

final notificationsProvider = FutureProvider.autoDispose<List<TeacherEvent>>(
  (ref) => _load(ref, (repo, id) => repo.notifications(id)),
);

final profileProvider = FutureProvider.autoDispose<TeacherProfile>(
  (ref) => _load(ref, (repo, id) => repo.profile(id)),
);

/// One week of lectures, Saturday to Friday (Cairo).
final scheduleProvider = FutureProvider.autoDispose
    .family<List<Lecture>, CalendarDate>(
      (ref, weekStart) => _load(
        ref,
        (repo, id) => repo.schedule(id, weekStart, weekStart.addDays(6)),
      ),
    );

/// The lectures of one day (Cairo) with their attendance counts.
final attendanceDayProvider = FutureProvider.autoDispose
    .family<List<AttendanceSession>, CalendarDate>(
      (ref, day) =>
          _load(ref, (repo, id) => repo.attendanceSessions(id, day, day)),
    );

/// The confirmed students of one lecture and how each was recorded.
final attendanceRosterProvider = FutureProvider.autoDispose
    .family<List<AttendanceStudent>, LectureKey>(
      (ref, lecture) =>
          _load(ref, (repo, id) => repo.attendanceRoster(id, lecture)),
    );

final class ReportQuery with ValueEquality {
  const ReportQuery(this.from, this.to, this.centerId);

  final CalendarDate from;
  final CalendarDate to;
  final String? centerId;

  @override
  List<Object?> get props => [from, to, centerId];
}

final reportProvider = FutureProvider.autoDispose
    .family<TeacherReport, ReportQuery>(
      (ref, q) => _load(
        ref,
        (repo, id) => repo.report(id, q.from, q.to, centerId: q.centerId),
      ),
    );

/// Today in Cairo, from the injected clock.
final todayProvider = Provider<CalendarDate>(
  (ref) => ref.watch(clockProvider).today(),
);

/// The changes a teacher may make: answer a center's request and edit the
/// public profile. Each persists on the server first, then everything is read
/// again. The state holds the keys of changes in flight (their buttons are
/// disabled; the server refuses a second answer anyway: `not_pending`).
final teacherActionsProvider = NotifierProvider<TeacherActions, Set<String>>(
  TeacherActions.new,
);

class TeacherActions extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  Future<ActionResult> _run(
    String key,
    Future<ActionResult> Function(TeacherRepository repo, String teacherId) f,
  ) async {
    if (state.contains(key)) {
      return const ActionResult(false, 'Already being saved.');
    }
    state = {...state, key};
    final repo = ref.read(teacherRepositoryProvider);
    final result = await f(repo, ref.read(currentTeacherIdProvider));
    if (!ref.mounted) return result;
    state = {...state}..remove(key);
    if (result.ok) ref.read(teacherSyncProvider.notifier).refresh();
    return result;
  }

  Future<ActionResult> decide(String centerId, {required bool accept}) => _run(
    'center:$centerId',
    (repo, id) => repo.decide(id, centerId, accept: accept),
  );

  /// Marks or corrects one student for one lecture; the server needs a reason
  /// and keeps it, with the teacher's name, in the lecture's history.
  Future<ActionResult> setAttendance({
    required String bookingId,
    required LectureKey lecture,
    required String status,
    required String reason,
  }) => _run(
    'attendance:$bookingId:${lecture.date}:${lecture.start}',
    (repo, id) => repo.setAttendance(
      id,
      bookingId: bookingId,
      lecture: lecture,
      status: status,
      reason: reason,
    ),
  );

  /// Uploads a new photo under a fresh name (if chosen), then saves.
  Future<ActionResult> saveProfile({
    required String? about,
    required String? photoPath,
    PickedImage? newPhoto,
  }) => _run('profile', (repo, id) async {
    var path = photoPath;
    if (newPhoto != null) {
      final stamp = ref.read(clockProvider).now().millisecondsSinceEpoch;
      final uploaded = await repo.uploadPhoto(
        id,
        'photo-$stamp.${imageExtension(newPhoto.contentType)}',
        newPhoto,
      );
      if (!uploaded.ok) return uploaded;
      path = uploaded.id;
    }
    return repo.saveProfile(id, about: about, photoPath: path);
  });
}
