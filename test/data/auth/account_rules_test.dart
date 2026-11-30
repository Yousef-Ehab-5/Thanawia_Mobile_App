import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/auth/account_rules.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/models/account.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/profile/profile_repository.dart';

// The sign-up rules: names, date of birth, email, password and, above all, the
// study choices: which branch a student of each system and grade may choose.

final _today = CalendarDate(2026, 11, 24);

SignUpData _data({
  String first = 'Mariam',
  String second = 'Adel',
  String last = 'Hassan',
  CalendarDate? born,
  String email = 'mariam@example.com',
  String password = 'secret123',
  String whatsapp = '010 1234 5678',
  StudentPreferences? study,
}) => SignUpData(
  firstName: first,
  secondName: second,
  lastName: last,
  dateOfBirth: born ?? CalendarDate(2010, 5, 3),
  whatsappNumber: whatsapp,
  email: email,
  password: password,
  study:
      study ??
      const StudentPreferences(
        areaId: shoubraArea,
        gradeId: secondary1,
        systemChoice: DecidedSystem(thanaweyaAmma),
      ),
);

Set<SignUpField> _fields(SignUpData d) => {
  for (final i in validateSignUp(
    d,
    catalog: bundledStudyCatalog,
    today: _today,
  ))
    i.field,
};

StudentPreferences _study(
  EducationSystemId system,
  GradeId grade, [
  AcademicTrackId? track,
]) => StudentPreferences(
  areaId: shoubraArea,
  gradeId: grade,
  systemChoice: DecidedSystem(system),
  trackId: track,
);

void main() {
  test('a complete valid form has no problems', () {
    expect(_fields(_data()), isEmpty);
  });

  group('names', () {
    test('each of the three is required, 2 to 40 letters', () {
      expect(_fields(_data(first: '')), {SignUpField.firstName});
      expect(_fields(_data(second: ' ')), {SignUpField.secondName});
      expect(_fields(_data(last: 'A')), {SignUpField.lastName});
      expect(_fields(_data(first: 'x' * 41)), {SignUpField.firstName});
      expect(_fields(_data(first: 'Ali')), isEmpty);
    });
  });

  group('WhatsApp number', () {
    test('is required and must be a mobile number', () {
      expect(_fields(_data(whatsapp: '')), {SignUpField.whatsapp});
      expect(_fields(_data(whatsapp: '12345')), {SignUpField.whatsapp});
      expect(_fields(_data(whatsapp: 'not a phone')), {SignUpField.whatsapp});
      expect(_fields(_data(whatsapp: '+20 101 234 5678')), isEmpty);
    });

    test('is stored in the international form, like the server', () {
      expect(normalizePhone('010 1234 5678'), '+201012345678');
      expect(normalizePhone('(010) 1234-5678'), '+201012345678');
      expect(normalizePhone('00201012345678'), '+201012345678');
      expect(normalizePhone('201012345678'), '+201012345678');
      expect(normalizePhone('+447700900123'), '+447700900123');
      expect(normalizePhone('0101234'), isNull);
      expect(normalizePhone(''), isNull);
    });
  });

  test('completing a profile does not ask the email or password again', () {
    final d = _data(email: '', password: '');
    expect(_fields(d), {SignUpField.email, SignUpField.password});
    expect(
      validateSignUp(
        d,
        catalog: bundledStudyCatalog,
        today: _today,
        includeAccount: false,
      ),
      isEmpty,
    );
  });

  group('date of birth', () {
    test('is required', () {
      final d = SignUpData(
        firstName: 'Mariam',
        secondName: 'Adel',
        lastName: 'Hassan',
        dateOfBirth: null,
        whatsappNumber: '010 1234 5678',
        email: 'a@b.co',
        password: 'secret123',
        study: _study(thanaweyaAmma, secondary1),
      );
      expect(_fields(d), {SignUpField.dateOfBirth});
    });

    test('must make the student 10 to 30 years old', () {
      expect(_fields(_data(born: CalendarDate(2020, 1, 1))), {
        SignUpField.dateOfBirth,
      });
      expect(_fields(_data(born: CalendarDate(1990, 1, 1))), {
        SignUpField.dateOfBirth,
      });
      expect(_fields(_data(born: CalendarDate(2027, 1, 1))), {
        SignUpField.dateOfBirth,
      });
      // Exactly 10 today, and exactly 30 today, are allowed.
      expect(_fields(_data(born: CalendarDate(2016, 11, 24))), isEmpty);
      expect(_fields(_data(born: CalendarDate(1996, 11, 24))), isEmpty);
      // Not yet 10: one day short.
      expect(_fields(_data(born: CalendarDate(2016, 11, 25))), {
        SignUpField.dateOfBirth,
      });
    });
  });

  group('email and password', () {
    test('the email must look like an address', () {
      expect(_fields(_data(email: '')), {SignUpField.email});
      expect(_fields(_data(email: 'mariam')), {SignUpField.email});
      expect(_fields(_data(email: 'a@b')), {SignUpField.email});
      expect(_fields(_data(email: '  Mariam@Example.COM ')), isEmpty);
      expect(normalizeEmail('  Mariam@Example.COM '), 'mariam@example.com');
    });

    test('the password needs 8 characters with a letter and a number', () {
      expect(_fields(_data(password: '')), {SignUpField.password});
      expect(_fields(_data(password: 'short1')), {SignUpField.password});
      expect(_fields(_data(password: 'onlyletters')), {SignUpField.password});
      expect(_fields(_data(password: '12345678')), {SignUpField.password});
      expect(_fields(_data(password: 'abcdefg1')), isEmpty);
    });
  });

  group('Thanaweya Amma', () {
    test('Grade 1 has no branch yet, and refuses one', () {
      expect(_fields(_data(study: _study(thanaweyaAmma, secondary1))), isEmpty);
      expect(
        _fields(_data(study: _study(thanaweyaAmma, secondary1, taLiterary))),
        {SignUpField.track},
      );
    });

    test('Grade 2 chooses Literary or Scientific', () {
      expect(_fields(_data(study: _study(thanaweyaAmma, secondary2))), {
        SignUpField.track,
      });
      for (final t in [taLiterary, taScientific]) {
        expect(
          _fields(_data(study: _study(thanaweyaAmma, secondary2, t))),
          isEmpty,
        );
      }
      // The Grade 3 branches are not available in Grade 2.
      expect(
        _fields(_data(study: _study(thanaweyaAmma, secondary2, taScience))),
        {SignUpField.track},
      );
    });

    test('Grade 3 chooses Literary, Scientific Science or Mathematics', () {
      for (final t in [taLiterary, taScience, taMathematics]) {
        expect(
          _fields(_data(study: _study(thanaweyaAmma, secondary3, t))),
          isEmpty,
        );
      }
      expect(
        _fields(_data(study: _study(thanaweyaAmma, secondary3, taScientific))),
        {SignUpField.track},
      );
    });
  });

  group('Egyptian Baccalaureate', () {
    test('Grade 1 has no branch yet', () {
      expect(
        _fields(_data(study: _study(egyptianBaccalaureate, secondary1))),
        isEmpty,
      );
    });

    test('Grades 2 and 3 choose one of the four branches', () {
      final four = [
        ebMedicineLifeSciences,
        ebEngineeringComputerScience,
        ebBusiness,
        ebArtsLiterature,
      ];
      for (final grade in [secondary2, secondary3]) {
        expect(_fields(_data(study: _study(egyptianBaccalaureate, grade))), {
          SignUpField.track,
        });
        for (final t in four) {
          expect(
            _fields(_data(study: _study(egyptianBaccalaureate, grade, t))),
            isEmpty,
          );
        }
        // A Thanaweya Amma branch is not a Baccalaureate branch.
        expect(
          _fields(
            _data(study: _study(egyptianBaccalaureate, grade, taLiterary)),
          ),
          {SignUpField.track},
        );
      }
    });
  });

  test('area, system and grade are all required', () {
    final d = _data(study: const StudentPreferences());
    expect(_fields(d), {
      SignUpField.area,
      SignUpField.system,
      SignUpField.grade,
    });
  });

  test('"not decided yet" is not a system for an account', () {
    final d = _data(
      study: const StudentPreferences(
        areaId: shoubraArea,
        gradeId: secondary1,
        systemChoice: UndecidedSystem(),
      ),
    );
    expect(_fields(d), {SignUpField.system});
  });
}
