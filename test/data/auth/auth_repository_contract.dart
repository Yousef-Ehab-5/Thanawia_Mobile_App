import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/auth/auth_repository.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/models/account.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/profile/profile_repository.dart';

/// What the implementation answers when someone signs up with an address that
/// already has an account.
enum DuplicateEmailBehaviour {
  /// "Confirm email" is off (development): a clear refusal, `emailTaken`.
  clearRefusal,

  /// "Confirm email" is on (production): the same neutral answer as for a new
  /// address, so nothing reveals the account (email-enumeration protection).
  neutral,
}

/// Creates a valid sign-up for a student whose email contains [tag], so a real
/// server (shared between runs) never meets the same address twice.
SignUpData contractStudent(String tag, {String password = 'secret123'}) =>
    SignUpData(
      firstName: 'Mariam',
      secondName: 'Adel',
      lastName: 'Hassan',
      dateOfBirth: CalendarDate(2010, 5, 3),
      whatsappNumber: '010 1234 5678',
      email: 'contract-$tag@example.test',
      password: password,
      study: const StudentPreferences(
        areaId: shoubraArea,
        gradeId: secondary3,
        systemChoice: DecidedSystem(thanaweyaAmma),
        trackId: taScience,
      ),
    );

/// The behaviour every [AuthRepository] must show, whether it keeps accounts in
/// memory (Demo) or on a Supabase server. Run it against each implementation.
///
/// [create] makes a fresh repository with nobody signed in. [unique] returns a
/// value that has never been used before (a counter, or random text).
void authRepositoryContract({
  required String name,
  required Future<AuthRepository> Function() create,
  required String Function() unique,
  DuplicateEmailBehaviour duplicate = DuplicateEmailBehaviour.clearRefusal,
  bool Function()? skipWhen,
  String? skipReason,
}) {
  group('AuthRepository contract: $name', () {
    String? skip() => (skipWhen?.call() ?? false) ? skipReason : null;

    test('sign-up signs the student in with the profile they gave', () async {
      final repo = await create();
      final data = contractStudent(unique());
      final result = await repo.signUp(data);
      expect(result, isA<Ok<AuthOutcome>>());
      final outcome = (result as Ok<AuthOutcome>).value;
      expect(outcome, isA<SignedIn>());
      final account = (outcome as SignedIn).account;
      expect(account.email, data.email.toLowerCase());
      expect(account.fullName, 'Mariam Adel Hassan');
      expect(account.study.areaId, shoubraArea);
      expect(account.study.trackId, taScience);
      expect(repo.current, account);
    }, skip: skip());

    test('sign out, then sign in again with the same password', () async {
      final repo = await create();
      final data = contractStudent(unique());
      await repo.signUp(data);
      expect(await repo.signOut(), const Ok(true));
      expect(repo.current, isNull);
      final result = await repo.signIn(
        email: data.email,
        password: data.password,
      );
      expect((result as Ok<AuthOutcome>).value, isA<SignedIn>());
      expect(repo.current, isNotNull);
    }, skip: skip());

    test(
      'a wrong password and an unknown email get the same refusal',
      () async {
        final repo = await create();
        final data = contractStudent(unique());
        await repo.signUp(data);
        await repo.signOut();
        final wrong = await repo.signIn(
          email: data.email,
          password: 'nope12345',
        );
        final unknown = await repo.signIn(
          email: 'nobody-${unique()}@example.test',
          password: 'whatever123',
        );
        const refused = Ok<AuthOutcome>(
          AuthRefused(AuthRefusal.invalidCredentials),
        );
        expect(wrong, refused);
        expect(unknown, refused);
        expect(repo.current, isNull);
      },
      skip: skip(),
    );

    test('a weak password is refused', () async {
      final repo = await create();
      final result = await repo.signUp(
        contractStudent(unique(), password: 'short1'),
      );
      expect((result as Ok<AuthOutcome>).value, isA<AuthRefused>());
      expect(repo.current, isNull);
    }, skip: skip());

    test('an address that already has an account', () async {
      final first = await create();
      final data = contractStudent(unique());
      await first.signUp(data);
      final second = await create();
      final result = await second.signUp(data);
      final outcome = (result as Ok<AuthOutcome>).value;
      switch (duplicate) {
        case DuplicateEmailBehaviour.clearRefusal:
          expect(outcome, const AuthRefused(AuthRefusal.emailTaken));
        case DuplicateEmailBehaviour.neutral:
          // The same answer a brand-new address gets with "Confirm email" on.
          expect(outcome, isA<NeedsEmailConfirmation>());
      }
      expect(second.current, isNull);
    }, skip: skip());

    test('study details are saved and read back', () async {
      final repo = await create();
      await repo.signUp(contractStudent(unique()));
      final updated = await repo.updateStudy(
        const StudentPreferences(
          areaId: ainShamsArea,
          gradeId: secondary3,
          systemChoice: DecidedSystem(thanaweyaAmma),
          trackId: taMathematics,
        ),
      );
      final account = (updated as Ok<StudentAccount>).value;
      expect(account.study.areaId, ainShamsArea);
      expect(account.study.trackId, taMathematics);
      expect(repo.current?.study.areaId, ainShamsArea);
    }, skip: skip());

    test('a new password works and the old one stops working', () async {
      final repo = await create();
      final data = contractStudent(unique());
      await repo.signUp(data);
      expect(
        await repo.updatePassword('brandnew456'),
        const Ok<AuthRefusal?>(null),
      );
      await repo.signOut();
      final old = await repo.signIn(email: data.email, password: data.password);
      expect(
        old,
        const Ok<AuthOutcome>(AuthRefused(AuthRefusal.invalidCredentials)),
      );
      final fresh = await repo.signIn(
        email: data.email,
        password: 'brandnew456',
      );
      expect((fresh as Ok<AuthOutcome>).value, isA<SignedIn>());
    }, skip: skip());

    test('a weak new password is refused and nothing changes', () async {
      final repo = await create();
      final data = contractStudent(unique());
      await repo.signUp(data);
      expect(
        await repo.updatePassword('short1'),
        const Ok<AuthRefusal?>(AuthRefusal.weakPassword),
      );
      await repo.signOut();
      final again = await repo.signIn(
        email: data.email,
        password: data.password,
      );
      expect((again as Ok<AuthOutcome>).value, isA<SignedIn>());
    }, skip: skip());

    test(
      'asking for a reset link never reveals whether an account exists',
      () async {
        final repo = await create();
        final data = contractStudent(unique());
        await repo.signUp(data);
        await repo.signOut();
        expect(await repo.sendPasswordReset(data.email), const Ok(true));
        expect(
          await repo.sendPasswordReset('nobody-${unique()}@example.test'),
          const Ok(true),
        );
      },
      skip: skip(),
    );

    test(
      'asking for the confirmation email again never reveals an account',
      () async {
        final repo = await create();
        expect(
          await repo.resendConfirmation('nobody-${unique()}@example.test'),
          const Ok<AuthRefusal?>(null),
        );
      },
      skip: skip(),
    );

    test('deleting the account needs the right password', () async {
      final repo = await create();
      final data = contractStudent(unique());
      await repo.signUp(data);
      expect(
        await repo.deleteAccount(password: 'wrong-password-1'),
        const Ok<AuthRefusal?>(AuthRefusal.invalidCredentials),
      );
      // Still there: signed in, and able to sign in again later.
      expect(repo.current, isNotNull);
      await repo.signOut();
      final again = await repo.signIn(
        email: data.email,
        password: data.password,
      );
      expect((again as Ok<AuthOutcome>).value, isA<SignedIn>());
    }, skip: skip());

    test('a deleted account is gone and cannot sign in again', () async {
      final repo = await create();
      final data = contractStudent(unique());
      await repo.signUp(data);
      expect(
        await repo.deleteAccount(password: data.password),
        const Ok<AuthRefusal?>(null),
      );
      expect(repo.current, isNull);
      final after = await repo.signIn(
        email: data.email,
        password: data.password,
      );
      expect(
        after,
        const Ok<AuthOutcome>(AuthRefused(AuthRefusal.invalidCredentials)),
      );
      // The same address can be used for a new account.
      final again = await create();
      final fresh = await again.signUp(data);
      expect((fresh as Ok<AuthOutcome>).value, isA<SignedIn>());
    }, skip: skip());

    test('another student is not affected by a deletion', () async {
      final a = await create();
      final b = await create();
      final dataA = contractStudent(unique());
      final dataB = contractStudent(unique());
      await a.signUp(dataA);
      await b.signUp(dataB);
      await a.deleteAccount(password: dataA.password);
      expect(b.current, isNotNull);
      await b.signOut();
      final result = await b.signIn(
        email: dataB.email,
        password: dataB.password,
      );
      expect((result as Ok<AuthOutcome>).value, isA<SignedIn>());
    }, skip: skip());
  });
}
