import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia_admin_dashboard/data/admin_models.dart';
import 'package:thanawia_admin_dashboard/data/admin_repository.dart';
import 'package:thanawia_admin_dashboard/data/admin_rows.dart';
import 'package:thanawia_dashboard_kit/lifecycle_history.dart';

import 'support/fakes.dart';

// The mapping of real PostgreSQL answers (test/fixtures, exported by
// supabase/local-postgres/export_admin_fixtures.py from the scenario of
// supabase/tests/admin_dashboard_test.sql).
void main() {
  test('whoami: an owner at aal2', () {
    final who = identityFromJson(fixture('whoami'));
    expect(who.isAdmin, isTrue);
    expect(who.isOwner, isTrue);
    expect(who.levelLabel, 'Platform owner');
    expect(identityFromJson({'is_admin': false}), const AdminIdentity.none());
  });

  test('overview: every metric is read, attention and recent actions', () {
    final o = overviewFromJson(fixture('overview'));
    expect(o.metrics.of(Metric.bookingsConfirmed), greaterThanOrEqualTo(1));
    expect(o.metrics.of(Metric.studentsActive), greaterThanOrEqualTo(1));
    final keys = (fixture('overview')['metrics'] as Json).keys.toSet();
    // The dashboard knows every figure the server sends, and no other.
    expect({for (final m in Metric.values) m.key}, keys);
    expect(o.recent, isNotEmpty);
    expect(
      o.attention.teachersToVerify.map((t) => t.name),
      contains('AD New Teacher'),
    );
  });

  test('queues and system status', () {
    final q = queuesFromJson(fixture('queues'));
    expect(q.centersToVerify.map((c) => c.name), contains('AD New Center'));
    expect(q.securityEvents.map((e) => e.entity), contains('role_invitation'));
    final s = statusFromJson(fixture('status'));
    expect(s.tablesWithoutRls, 0);
    expect(s.realtimeTables, isA<List<String>>());
  });

  test('students and one student (no birth date or guardian)', () {
    final page = pageOf(fixture('students'), studentFromJson);
    expect(page.total, greaterThanOrEqualTo(1));
    final detail = fixture('student_detail')['student'] as Json;
    expect(detail.containsKey('date_of_birth'), isFalse);
    expect(detail.containsKey('guardian'), isFalse);
    final s = studentDetailFromJson(detail);
    expect(s.bookings.single.status, 'confirmed');
    expect(s.suspended, isFalse);
  });

  test('centers, one center and its impact', () {
    final page = pageOf(fixture('centers'), centerFromJson);
    expect(
      page.rows.map((c) => c.name),
      containsAll(['AD A', 'AD New Center']),
    );
    final c = centerDetailFromJson(fixture('center_detail'));
    expect(c.name, 'AD A');
    expect(c.impact.bookingsConfirmed, 1);
    expect(c.impact.classesListed, 1);
    expect(c.members.single.role, 'center_owner');
    expect(c.teachers.single.status, 'active');
    expect(c.invitations.single.status, 'pending');
    expect(c.classes.single.confirmed, 1);
  });

  test('branches, teachers and one teacher', () {
    expect(
      pageOf(fixture('branches'), branchFromJson).rows.single.name,
      'A one',
    );
    final teachers = pageOf(fixture('teachers'), teacherFromJson);
    expect(teachers.rows.map((t) => t.name), contains('AD Teacher X'));
    final t = teacherDetailFromJson(fixture('teacher_detail'));
    expect(t.account?.email, 'ad-teacher_x@example.test');
    expect(t.centers.single.name, 'AD A');
    expect(t.subject, isNotEmpty);
  });

  test('invitations hold no code', () {
    final json = fixture('invitations');
    expect(json.toString().contains('code'), isFalse);
    final rows = pageOf(json, invitationFromJson).rows;
    expect(rows.single.role, 'center_owner');
    expect(rows.single.revocable, isTrue);
  });

  test('classes with the seats of current periods', () {
    final c = pageOf(
      fixture('classes'),
      classFromJson,
    ).rows.firstWhere((c) => c.id == 'ad-o');
    final p = c.periods.single;
    expect((p.quota, p.confirmed, p.held, p.seatsLeft), (4, 1, 0, 3));
  });

  test('bookings and one booking with its history', () {
    final b = pageOf(fixture('bookings'), bookingFromJson).rows.single;
    expect(b.status, 'confirmed');
    final d = bookingDetailFromJson(fixture('booking_detail'));
    expect(d.cancelable, isTrue);
    expect(d.seatsLeft, 3);
    // Center and student decisions are fields of the booking itself; the
    // history holds administrator actions only (none yet here).
    expect(d.decidedAt, isNotNull);
    expect(d.history, isEmpty);
  });

  test('the lifecycle history of a booking, from the server', () {
    final h = dashboardHistoryFromJson(fixture('booking_history'));
    expect(h.complete, isTrue);
    expect(h.confirmedAt, isNotNull);
    expect(
      [for (final e in h.events) (e.event, e.actor)],
      [('booking_requested', 'student'), ('booking_confirmed', 'center_owner')],
    );
    expect(h.events.every((e) => e.actorId == null), isTrue);
    expect(
      dashboardHistoryTitle(h.events[1]),
      'Booking confirmed by a center owner',
    );
  });

  test('catalog: every kind, links named from their items', () {
    final c = catalogFromJson(fixture('catalog'));
    for (final k in CatalogKind.values) {
      expect(c.of(k), isNotEmpty, reason: k.label);
    }
    final option = c.of(CatalogKind.trackOption).first;
    expect(option.id.split('|'), hasLength(3));
    expect(option.name.split(' · '), hasLength(3));
    expect(c.choices(CatalogKind.subject).every((s) => s.active), isTrue);
  });

  test('grants, audit entries (details as text) and the report', () {
    final grants = pageOf(fixture('grants'), grantFromJson).rows;
    expect(
      grants.where((g) => g.role == 'thanawia_admin').map((g) => g.adminLevel),
      containsAll(['owner', 'staff']),
    );
    final audit = pageOf(fixture('audit'), auditFromJson).rows;
    final unlist = audit.firstWhere((a) => a.action == 'unlist');
    expect(unlist.reason, 'Fixture reason');
    expect(unlist.details, contains('status_before: published'));
    expect(audit.any((a) => (a.details ?? '').contains('by_admin')), isFalse);

    final r = reportFromJson(fixture('report'));
    expect(r.requests.requests, 1);
    expect(r.requests.approvalRate, 1.0);
    expect(r.requests.cancellationRate, 0.0);
    expect(r.active.enrollments, 1);
    expect(r.active.byCenter.single.name, 'AD A');
    expect(r.weeks, isNotEmpty);
  });

  test('rates are not invented when nothing was decided', () {
    const none = RequestFigures(
      requests: 0,
      confirmed: 0,
      rejected: 0,
      canceled: 0,
      expired: 0,
      waiting: 0,
      uniqueStudents: 0,
    );
    expect(none.approvalRate, isNull);
    expect(none.cancellationRate, isNull);
  });

  test('every refusal has a sentence', () {
    for (final reason in [
      'not_found',
      'mfa_required',
      'owner_only',
      'reason_required',
      'not_yourself',
      'last_owner',
      'not_verified',
      'teacher_already_linked',
      'not_cancelable',
    ]) {
      expect(
        adminMessage(reason),
        isNot(contains('($reason)')),
        reason: reason,
      );
    }
  });

  test('classes carry their classification or the review hints', () {
    final rows = pageOf(fixture('classes'), classFromJson).rows;
    final legacy = rows.firstWhere((c) => c.id == 'ad-o');
    expect(legacy.classified, isFalse);
    expect(legacy.classificationText, isNull);
    expect(legacy.gradeIds, ['secondary-3']);
    expect(legacy.subjectId, 'physics');
    final ta = legacy.suggestions.firstWhere(
      (h) => h.systemId == 'thanaweya-amma',
    );
    expect(ta.needsTracks, isTrue);
    expect(ta.tracks, containsAll(['Mathematics', 'Science']));
    expect(ta.tracks, isNot(contains('Literary')));
    expect(
      classificationWords({
        'classified': true,
        'system': 'Thanaweya Amma',
        'track_scope': 'all',
        'academic_year': '2026–2027',
      }),
      'Thanaweya Amma · All tracks · 2026–2027',
    );
  });
}
