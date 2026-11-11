import '../../../core/models/center.dart';
import '../../../core/models/center_branch.dart';

/// Read access to centers and their branches.
abstract interface class CenterRepository {
  Future<List<Center>> getCenters();

  Future<Center?> getCenter(String id);

  Future<List<Center>> getCentersByIds(Iterable<String> ids);

  Future<CenterBranch?> getBranch(String id);

  Future<List<CenterBranch>> getBranches(Iterable<String> ids);

  Future<List<CenterBranch>> getBranchesForCenter(String centerId);

  Future<List<CenterBranch>> getAllBranches();
}
