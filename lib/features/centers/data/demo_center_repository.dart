import '../../../core/demo_data/demo_centers.dart';
import '../../../core/models/center.dart';
import '../../../core/models/center_branch.dart';
import 'center_repository.dart';

/// In-memory implementation backed by deterministic demo data.
class DemoCenterRepository implements CenterRepository {
  DemoCenterRepository({List<Center>? centers, List<CenterBranch>? branches})
    : _centers = List.unmodifiable(centers ?? demoCenters),
      _branches = List.unmodifiable(branches ?? demoBranches);

  final List<Center> _centers;
  final List<CenterBranch> _branches;

  @override
  Future<List<Center>> getCenters() async => _centers;

  @override
  Future<Center?> getCenter(String id) async {
    for (final c in _centers) {
      if (c.id == id) {
        return c;
      }
    }
    return null;
  }

  @override
  Future<List<Center>> getCentersByIds(Iterable<String> ids) async {
    final wanted = ids.toSet();
    return _centers.where((c) => wanted.contains(c.id)).toList();
  }

  @override
  Future<CenterBranch?> getBranch(String id) async {
    for (final b in _branches) {
      if (b.id == id) {
        return b;
      }
    }
    return null;
  }

  @override
  Future<List<CenterBranch>> getBranches(Iterable<String> ids) async {
    final wanted = ids.toSet();
    return _branches.where((b) => wanted.contains(b.id)).toList();
  }

  @override
  Future<List<CenterBranch>> getBranchesForCenter(String centerId) async =>
      _branches.where((b) => b.centerId == centerId).toList();

  @override
  Future<List<CenterBranch>> getAllBranches() async => _branches;
}
