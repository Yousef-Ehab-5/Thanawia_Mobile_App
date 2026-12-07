import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/auth/auth_repository.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/data/profile/study_rules.dart';

/// [ProfileRepository] backed by the signed-in student's account: the study
/// details are the account's profile row, so they follow the student to any
/// device and are the same everywhere (the sign-up fills them in; Study
/// preferences edits them).
final class AccountProfileRepository implements ProfileRepository {
  AccountProfileRepository(this._auth, {StudyCatalog Function()? catalog})
    : _catalog = catalog ?? (() => bundledStudyCatalog);

  final AuthRepository _auth;

  /// The catalog in use **now** (the database's lists change while the app is
  /// open), asked for on every read and save.
  final StudyCatalog Function() _catalog;

  @override
  Future<StudyLoad> load() async {
    final account = _auth.current;
    if (account == null) {
      return const StudyLoad(StudentPreferences());
    }
    final check = checkStudy(_catalog(), account.study);
    return StudyLoad(check.valid);
  }

  @override
  Future<Result<StudentPreferences>> save(
    StudentPreferences preferences,
  ) async {
    final check = checkStudy(_catalog(), preferences);
    if (!check.complete || check.clearedAny) {
      return const Err(UnexpectedFailure('incomplete study details'));
    }
    final result = await _auth.updateStudy(check.valid);
    return switch (result) {
      Ok(:final value) => Ok(value.study),
      Err(:final failure) => Err(failure),
    };
  }
}
