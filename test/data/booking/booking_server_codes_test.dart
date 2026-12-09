import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/data/booking/booking_rules.dart';
import 'package:thanawia/data/booking/booking_server_codes.dart';

// The database functions and the app must speak the same language: every reason
// code the SQL can return is understood here, and no app mapping refers to a code
// the SQL never returns.

// Both migrations; a function recreated by the later one is read from there.
final _migrations = [
  File(
    'supabase/migrations/20261209000055_booking_packages.sql',
  ).readAsStringSync(),
  File(
    'supabase/migrations/20261126000007_registration_workflow.sql',
  ).readAsStringSync(),
  File(
    'supabase/migrations/20261126000006_registration_booking.sql',
  ).readAsStringSync(),
];

/// The SQL text of one function (its latest definition).
String _function(String name) {
  for (final sql in _migrations) {
    for (final head in [
      'create function public.$name(',
      'create or replace function public.$name(',
    ]) {
      final start = sql.indexOf(head);
      if (start < 0) continue;
      final end = sql.indexOf('\$\$;', sql.indexOf('\$\$', start) + 2);
      return sql.substring(start, end);
    }
  }
  fail('function $name not found');
}

/// Every `'reason', '<code>'` in a function's source.
Set<String> _reasons(String functionSql) => {
  for (final m in RegExp(r"'reason',\s*'([a-z_]+)'").allMatches(functionSql))
    m.group(1)!,
};

/// The availability codes of `period_availability` (`select '<code>'::text`).
Set<String> _availabilityCodes() => {
  for (final m in RegExp(
    r"select '([a-z_]+)'::text",
  ).allMatches(_function('period_availability')))
    m.group(1)!,
};

void main() {
  test('every request_booking refusal is a BookingRefusal', () {
    final codes = _reasons(_function('request_booking'));
    expect(codes, isNotEmpty);
    for (final code in codes) {
      expect(bookingRefusalFromCode(code), isNotNull, reason: code);
    }
  });

  test('every availability code is understood (they become refusals too)', () {
    final codes = _availabilityCodes()..remove('available');
    expect(codes, containsAll(['no_seats', 'not_enabled', 'ended']));
    for (final code in codes) {
      expect(bookingRefusalFromCode(code), isNotNull, reason: code);
    }
  });

  test('every registration refusal is a RegistrationRefusal', () {
    final codes = {
      ..._reasons(_function('submit_registration')),
      ..._reasons(_function('cancel_registration')),
      ..._reasons(_function('decide_registration')),
      ..._reasons(_function('edit_registration')),
      ..._reasons(_function('update_registration_contact')),
      ..._reasons(_function('request_registration_correction')),
      ..._reasons(_function('return_registration_for_correction')),
      ..._reasons(_function('apply_registration_correction')),
      ..._reasons(_function('grant_submission_retry')),
    };
    expect(codes, containsAll(['already_active', 'window_closed']));
    for (final code in codes) {
      expect(registrationRefusalFromCode(code), isNotNull, reason: code);
    }
  });

  test('every decide_booking refusal is a ConfirmRefusal', () {
    final codes = _reasons(_function('decide_booking'));
    expect(
      codes,
      containsAll(['no_seats', 'expired', 'registration_not_confirmed']),
    );
    for (final code in codes) {
      expect(confirmRefusalFromCode(code), isNotNull, reason: code);
    }
  });

  test('every cancel_booking answer is understood', () {
    final source = _function('cancel_booking');
    for (final code in _reasons(source)) {
      final outcome = source.contains("'contact_center', 'reason', '$code'")
          ? 'contact_center'
          : 'refused';
      expect(
        cancelAnswerFromJson({'outcome': outcome, 'reason': code}),
        isNotNull,
        reason: code,
      );
    }
    expect(cancelAnswerFromJson({'outcome': 'canceled'}), isA<CancelDone>());
    expect(
      cancelAnswerFromJson({
        'outcome': 'contact_center',
        'reason': 'deadline_passed',
      }),
      isA<CancelNeedsCenter>().having(
        (c) => c.reason,
        'reason',
        ContactReason.deadlinePassed,
      ),
    );
  });

  test('no mapping is dead: each app value is reachable from a real code', () {
    final all = {
      ..._reasons(_function('request_booking')),
      ..._availabilityCodes(),
    };
    final mapped = {for (final c in all) ?bookingRefusalFromCode(c)};
    // Refusals the server cannot produce yet are listed explicitly, so adding
    // one is a decision, not an accident.
    const appOnly = {
      BookingRefusal.groupNotFound, // the app looks the group up first
      BookingRefusal
          .timeConflict, // a warning across teachers, not a server refusal
    };
    expect(
      {...mapped, ...appOnly},
      containsAll(BookingRefusal.values),
      reason: 'a BookingRefusal has no server code',
    );
  });

  test('unknown codes are not guessed', () {
    expect(bookingRefusalFromCode('something_new'), isNull);
    expect(registrationRefusalFromCode('something_new'), isNull);
    expect(confirmRefusalFromCode('something_new'), isNull);
    expect(cancelAnswerFromJson({'outcome': 'refused', 'reason': 'x'}), isNull);
  });
}
