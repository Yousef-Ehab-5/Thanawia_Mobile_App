import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/auth/auth_repository.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/demo/demo_auth_repository.dart';
import 'package:thanawia/data/models/account.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/profile/account_profile_repository.dart';
import 'package:thanawia/data/profile/profile_repository.dart';

// The accounts contract, run against the in-memory implementation. The real
// (Supabase) implementation must give the same answers; it cannot run without a
// server, so its checks are the database tests in supabase/tests and a manual
// run against a real project.

SignUpData _signUp({
  String email = 'mariam@example.com',
  String password = 'secret123',
  StudentPreferences? study,
}) => SignUpData(
  firstName: 'Mariam',
  secondName: 'Adel',
  lastName: 'Hassan',
  dateOfBirth: CalendarDate(2010, 5, 3),
  whatsappNumber: '010 1234 5678',
  email: email,
  password: password,
  study:
      study ??
      const StudentPreferences(
        areaId: shoubraArea,
        gradeId: secondary3,
        systemChoice: DecidedSystem(thanaweyaAmma),
        trackId: taScience,
      ),
);

DemoAuthRepository _repo() =>
    DemoAuthRepository(clock: FixedClock(DateTime.utc(2026, 11, 24, 12)));

AuthOutcome _outcome(Result<AuthOutcome> r) => (r as Ok<AuthOutcome>).value;

void main() {
  test('signing up creates the account and signs the student in', () async {
    final repo = _repo();
    expect(repo.current, isNull);
    final outcome = _outcome(await repo.signUp(_signUp()));
    expect(outcome, isA<SignedIn>());
    final account = (outcome as SignedIn).account;
    expect(account.fullName, 'Mariam Adel Hassan');
    expect(account.email, 'mariam@example.com');
    expect(account.study.trackId, taScience);
    expect(repo.current, account);
  });

  test(
    'the profile is exactly what was typed, with the email normalized',
    () async {
      final repo = _repo();
      final outcome =
          _outcome(await repo.signUp(_signUp(email: '  Mariam@Example.COM ')))
              as SignedIn;
      expect(outcome.account.email, 'mariam@example.com');
      expect(outcome.account.dateOfBirth, CalendarDate(2010, 5, 3));
    },
  );

  test('an email can be used once, whatever its case', () async {
    final repo = _repo();
    await repo.signUp(_signUp());
    final again = _outcome(
      await repo.signUp(_signUp(email: 'MARIAM@example.com')),
    );
    expect(again, const AuthRefused(AuthRefusal.emailTaken));
  });

  test(
    'a weak password or a bad email is refused with the right reason',
    () async {
      final repo = _repo();
      expect(
        _outcome(await repo.signUp(_signUp(password: 'short'))),
        const AuthRefused(AuthRefusal.weakPassword),
      );
      expect(
        _outcome(await repo.signUp(_signUp(email: 'nope'))),
        const AuthRefused(AuthRefusal.invalidEmail),
      );
      expect(repo.current, isNull);
    },
  );

  test(
    'study details that do not fit are refused, nothing is created',
    () async {
      final repo = _repo();
      final outcome = _outcome(
        await repo.signUp(
          _signUp(
            study: const StudentPreferences(
              areaId: shoubraArea,
              gradeId: secondary1,
              systemChoice: DecidedSystem(thanaweyaAmma),
              trackId: taScience,
            ),
          ),
        ),
      );
      expect(outcome, const AuthRefused(AuthRefusal.invalidData));
      expect(
        _outcome(
          await repo.signIn(email: 'mariam@example.com', password: 'secret123'),
        ),
        const AuthRefused(AuthRefusal.invalidCredentials),
      );
    },
  );

  test('sign in needs the right email and password', () async {
    final repo = _repo();
    await repo.signUp(_signUp());
    await repo.signOut();
    expect(repo.current, isNull);

    expect(
      _outcome(
        await repo.signIn(email: 'mariam@example.com', password: 'wrong'),
      ),
      const AuthRefused(AuthRefusal.invalidCredentials),
    );
    expect(
      _outcome(
        await repo.signIn(email: 'other@example.com', password: 'secret123'),
      ),
      const AuthRefused(AuthRefusal.invalidCredentials),
    );
    final ok = _outcome(
      await repo.signIn(email: ' MARIAM@example.com', password: 'secret123'),
    );
    expect(ok, isA<SignedIn>());
    expect(repo.current, isNotNull);
  });

  test(
    'with email confirmation on, the student confirms before signing in',
    () async {
      final repo = _repo()..requireEmailConfirmation = true;
      expect(
        _outcome(await repo.signUp(_signUp())),
        const NeedsEmailConfirmation('mariam@example.com'),
      );
      expect(repo.current, isNull);
      expect(
        _outcome(
          await repo.signIn(email: 'mariam@example.com', password: 'secret123'),
        ),
        const AuthRefused(AuthRefusal.emailNotConfirmed),
      );
      repo.confirmEmail('mariam@example.com');
      expect(
        _outcome(
          await repo.signIn(email: 'mariam@example.com', password: 'secret123'),
        ),
        isA<SignedIn>(),
      );
    },
  );

  test('changes announce signing in, updating and signing out', () async {
    final repo = _repo();
    final seen = <StudentAccount?>[];
    final sub = repo.changes().listen(seen.add);
    await repo.signUp(_signUp());
    await repo.updateStudy(
      const StudentPreferences(
        areaId: ainShamsArea,
        gradeId: secondary3,
        systemChoice: DecidedSystem(thanaweyaAmma),
        trackId: taMathematics,
      ),
    );
    await repo.signOut();
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();
    expect(seen.length, 3);
    expect(seen[0]!.study.areaId, shoubraArea);
    expect(seen[1]!.study.areaId, ainShamsArea);
    expect(seen[1]!.study.trackId, taMathematics);
    expect(seen[2], isNull);
  });

  group('the account profile repository', () {
    test('serves the signed-in student\'s study details', () async {
      final repo = _repo();
      await repo.signUp(_signUp());
      final profile = AccountProfileRepository(repo);
      final load = await profile.load();
      expect(load.preferences.gradeId, secondary3);
      expect(load.preferences.trackId, taScience);
      expect(load.recovery, StudyRecovery.none);
    });

    test('is empty when nobody is signed in', () async {
      final load = await AccountProfileRepository(_repo()).load();
      expect(load.preferences.gradeId, isNull);
    });

    test(
      'saves valid details to the account and refuses invalid ones',
      () async {
        final repo = _repo();
        await repo.signUp(_signUp());
        final profile = AccountProfileRepository(repo);
        final saved = await profile.save(
          const StudentPreferences(
            areaId: shoubraElKheimaArea,
            gradeId: secondary2,
            systemChoice: DecidedSystem(egyptianBaccalaureate),
            trackId: ebBusiness,
          ),
        );
        expect(saved, isA<Ok<StudentPreferences>>());
        expect(repo.current!.study.trackId, ebBusiness);

        final refused = await profile.save(
          const StudentPreferences(
            areaId: shoubraArea,
            gradeId: secondary2,
            systemChoice: DecidedSystem(egyptianBaccalaureate),
          ),
        );
        expect(refused, isA<Err<StudentPreferences>>());
        expect(repo.current!.study.trackId, ebBusiness);
      },
    );
  });
}
