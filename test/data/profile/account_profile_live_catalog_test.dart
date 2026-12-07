import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/auth/auth_repository.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/models/account.dart';
import 'package:thanawia/data/models/area.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/profile/account_profile_repository.dart';
import 'package:thanawia/data/profile/profile_repository.dart';

/// Finding 87: the signed-in student's profile must be checked against the list
/// of areas the database has, not the three bundled with the app.
final class _Auth implements AuthRepository {
  _Auth(this.study);

  StudentPreferences study;

  @override
  StudentAccount? get current => StudentAccount(
    id: 'a1',
    email: 'student@example.test',
    firstName: 'A',
    secondName: 'B',
    lastName: 'C',
    dateOfBirth: CalendarDate(2010, 1, 1),
    study: study,
  );

  @override
  Future<Result<StudentAccount>> updateStudy(StudentPreferences next) async {
    study = next;
    return Ok(current!);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const dokki = AreaId('dokki');
  const choice = StudentPreferences(
    gradeId: secondary3,
    systemChoice: DecidedSystem(thanaweyaAmma),
    trackId: taScience,
    areaId: dokki,
  );
  final live = bundledStudyCatalog.withAreas([
    ...bundledStudyCatalog.areas,
    Area(id: dokki, name: 'Dokki', governorate: 'Giza', sortOrder: 4),
  ]);

  test('an area added by an administrator can be saved', () async {
    final repo = AccountProfileRepository(
      _Auth(const StudentPreferences()),
      catalog: () => live,
    );
    final result = await repo.save(choice);
    expect(result, isA<Ok<StudentPreferences>>());
  });

  test('a stored area added by an administrator is read back', () async {
    final repo = AccountProfileRepository(_Auth(choice), catalog: () => live);
    expect((await repo.load()).preferences.areaId, dokki);
  });

  test('the catalog is asked each time, so a later list is used', () async {
    var catalog = bundledStudyCatalog;
    final repo = AccountProfileRepository(
      _Auth(const StudentPreferences()),
      catalog: () => catalog,
    );
    expect(await repo.save(choice), isA<Err<StudentPreferences>>());
    catalog = live;
    expect(await repo.save(choice), isA<Ok<StudentPreferences>>());
  });
}
