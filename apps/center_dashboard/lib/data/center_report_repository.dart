import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/listings/supabase_listings_repository.dart'
    show catalogFailure;

// The center's report for a range of Cairo dates, computed on the server
// (center_report, migration 12) from its own rows.

final class PeriodFill with ValueEquality {
  const PeriodFill({
    required this.classTitle,
    required this.branchName,
    required this.label,
    required this.quota,
    required this.confirmed,
    required this.held,
  });

  final String classTitle;
  final String branchName;
  final String label;
  final int quota;
  final int confirmed;

  /// Requests still holding a seat (not yet decided, not expired).
  final int held;

  @override
  List<Object?> get props => [classTitle, label, quota, confirmed, held];
}

final class CenterReport with ValueEquality {
  const CenterReport({
    required this.requests,
    required this.confirmed,
    required this.rejected,
    required this.waiting,
    required this.expired,
    required this.canceledByStudent,
    required this.canceledByCenter,
    required this.medianDecisionHours,
    required this.registrations,
    required this.registrationsConfirmed,
    required this.registrationsPending,
    required this.registrationsRejected,
    required this.studentsConfirmed,
    required this.periods,
  });

  final int requests;
  final int confirmed;
  final int rejected;
  final int waiting;
  final int expired;
  final int canceledByStudent;
  final int canceledByCenter;

  /// Null when nothing was decided in the range.
  final double? medianDecisionHours;
  final int registrations;
  final int registrationsConfirmed;
  final int registrationsPending;
  final int registrationsRejected;
  final int studentsConfirmed;
  final List<PeriodFill> periods;

  @override
  List<Object?> get props => [
    requests,
    confirmed,
    rejected,
    waiting,
    expired,
    canceledByStudent,
    canceledByCenter,
    medianDecisionHours,
    registrations,
    studentsConfirmed,
    periods,
  ];
}

abstract interface class CenterReportRepository {
  Future<Result<CenterReport>> report(
    String centerId,
    DateTime from,
    DateTime to,
  );
}

String _date(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}'
    '-${d.day.toString().padLeft(2, '0')}';

final class SupabaseCenterReportRepository implements CenterReportRepository {
  SupabaseCenterReportRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<Result<CenterReport>> report(
    String centerId,
    DateTime from,
    DateTime to,
  ) async {
    try {
      final j = await _client.rpc<Map<String, dynamic>>(
        'center_report',
        params: {
          'p_center_id': centerId,
          'p_from': _date(from),
          'p_to': _date(to),
        },
      );
      if (j['outcome'] != 'report') return const Err(NotFoundFailure());
      final b = j['bookings'] as Map<String, dynamic>;
      final r = j['registrations'] as Map<String, dynamic>;
      int n(Map<String, dynamic> m, String k) => (m[k] as num?)?.toInt() ?? 0;
      return Ok(
        CenterReport(
          requests: n(b, 'total'),
          confirmed: n(b, 'confirmed'),
          rejected: n(b, 'rejected'),
          waiting: n(b, 'waiting'),
          expired: n(b, 'expired'),
          canceledByStudent: n(b, 'canceled_by_student'),
          canceledByCenter: n(b, 'canceled_by_center'),
          medianDecisionHours: (b['median_decision_hours'] as num?)?.toDouble(),
          registrations: n(r, 'total'),
          registrationsConfirmed: n(r, 'confirmed'),
          registrationsPending: n(r, 'pending'),
          registrationsRejected: n(r, 'rejected'),
          studentsConfirmed: (j['students_confirmed'] as num?)?.toInt() ?? 0,
          periods: [
            for (final p in (j['periods'] as List).cast<Map<String, dynamic>>())
              PeriodFill(
                classTitle: p['class_title'] as String? ?? 'Class',
                branchName: p['branch_name'] as String? ?? '',
                label: p['label'] as String,
                quota: n(p, 'quota'),
                confirmed: n(p, 'confirmed'),
                held: n(p, 'held'),
              ),
          ],
        ),
      );
    } on Object catch (e) {
      return Err(catalogFailure(e));
    }
  }
}

final centerReportRepositoryProvider = Provider<CenterReportRepository>(
  (ref) => throw UnimplementedError(
    'centerReportRepositoryProvider must be overridden in main.dart or in '
    'the test.',
  ),
);
