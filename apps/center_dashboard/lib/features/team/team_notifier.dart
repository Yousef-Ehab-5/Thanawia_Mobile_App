import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/result.dart';

import 'package:thanawia_center_dashboard/data/account_repository.dart';
import 'package:thanawia_center_dashboard/data/center_management_repository.dart';
import 'package:thanawia_center_dashboard/data/center_team_repository.dart';
import 'package:thanawia_center_dashboard/features/setup/setup_notifier.dart';

/// The center's teachers, members and profile, read again after each change.
final centerTeamProvider =
    AsyncNotifierProvider.family<CenterTeamNotifier, CenterTeam, String>(
      CenterTeamNotifier.new,
    );

class CenterTeamNotifier extends AsyncNotifier<CenterTeam> {
  CenterTeamNotifier(this.centerId);

  final String centerId;

  @override
  Future<CenterTeam> build() async {
    ref.watch(accountIdProvider);
    final result = await ref.read(centerTeamRepositoryProvider).team(centerId);
    return switch (result) {
      Ok(:final value) => value,
      Err(:final failure) => throw LoadFailure(failure),
    };
  }

  /// Runs a change, then reads the team and the setup again (the classes
  /// form lists the active teachers).
  Future<ManageResult> run(
    Future<ManageResult> Function(CenterTeamRepository repo) change,
  ) async {
    final repo = ref.read(centerTeamRepositoryProvider);
    final result = await change(repo);
    if (!ref.mounted || !result.ok) return result;
    final fresh = await repo.team(centerId);
    if (!ref.mounted) return result;
    if (fresh case Ok(:final value)) state = AsyncData(value);
    ref.invalidate(centerSetupProvider(centerId));
    return result;
  }

  /// Creates an invitation, then reads the team again (the list shows it).
  Future<StaffInviteResult> invite(String email) async {
    final repo = ref.read(centerTeamRepositoryProvider);
    final result = await repo.inviteStaff(centerId, email);
    if (!ref.mounted || !result.ok) return result;
    final fresh = await repo.team(centerId);
    if (!ref.mounted) return result;
    if (fresh case Ok(:final value)) state = AsyncData(value);
    return result;
  }

  /// Uploads [image] under a new name, then saves the profile with it.
  Future<ManageResult> saveProfile({
    required String? description,
    required String? coverPath,
    PickedImage? newCover,
    required String fileStem,
  }) async {
    var path = coverPath;
    if (newCover != null) {
      final ext = switch (newCover.contentType) {
        'image/png' => 'png',
        'image/webp' => 'webp',
        _ => 'jpg',
      };
      final uploaded = await ref
          .read(centerTeamRepositoryProvider)
          .uploadCover(centerId, '$fileStem.$ext', newCover);
      if (!uploaded.ok) return uploaded;
      path = uploaded.id;
    }
    return run(
      (repo) =>
          repo.saveProfile(centerId, description: description, coverPath: path),
    );
  }

  /// Uploads a new logo (if any) to the center's folder, then saves the
  /// business details with it.
  Future<ManageResult> saveDetails({
    required String? nameAr,
    required String? businessEmail,
    required String? website,
    required String? logoPath,
    PickedImage? newLogo,
    required String fileStem,
  }) async {
    var path = logoPath;
    if (newLogo != null) {
      final ext = switch (newLogo.contentType) {
        'image/png' => 'png',
        'image/webp' => 'webp',
        _ => 'jpg',
      };
      final uploaded = await ref
          .read(centerTeamRepositoryProvider)
          .uploadCover(centerId, '$fileStem.$ext', newLogo);
      if (!uploaded.ok) return uploaded;
      path = uploaded.id;
    }
    return run(
      (repo) => repo.saveDetails(
        centerId,
        nameAr: nameAr,
        businessEmail: businessEmail,
        website: website,
        logoPath: path,
      ),
    );
  }
}
