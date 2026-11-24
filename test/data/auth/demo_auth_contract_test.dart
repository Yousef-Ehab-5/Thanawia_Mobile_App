import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/auth/auth_repository.dart';
import 'package:thanawia/data/demo/demo_auth_repository.dart';

import 'auth_repository_contract.dart';

// The contract every AuthRepository must meet, run on the in-memory Demo
// implementation here and, in test/supabase_integration, on a real Supabase
// server (when a local test stack is running).

void main() {
  var counter = 0;
  String unique() => 'demo-${++counter}';
  final clock = FixedClock(DateTime.utc(2026, 11, 24, 12));

  // One "server" (the first repository's accounts); every create() is another
  // phone talking to it.
  DemoAuthRepository? server;
  DemoAuthRepository phone({bool confirm = false}) {
    final repository = DemoAuthRepository(clock: clock, sharing: server)
      ..requireEmailConfirmation = confirm;
    server ??= repository;
    return repository;
  }

  setUp(() => server = null);

  authRepositoryContract(
    name: 'Demo (Confirm email off)',
    create: () async => phone(),
    unique: unique,
  );

  group('Demo with Confirm email on', () {
    setUp(() => server = null);

    test('an existing address gets the same answer as a new one', () async {
      final data = contractStudent(unique());
      final fresh = await phone(confirm: true).signUp(data);
      final again = await phone(confirm: true).signUp(data);
      expect((fresh as Ok<AuthOutcome>).value, isA<NeedsEmailConfirmation>());
      expect(again, fresh);
    });

    test(
      'with Confirm email off the clear message stays (development)',
      () async {
        final data = contractStudent(unique());
        await phone().signUp(data);
        final again = await phone().signUp(data);
        expect(
          again,
          const Ok<AuthOutcome>(AuthRefused(AuthRefusal.emailTaken)),
        );
      },
    );
  });
}
