import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/center.dart';
import '../../../core/models/favorite_ref.dart';
import '../../../core/models/teacher.dart';
import '../../centers/application/center_providers.dart';
import '../../teachers/application/teacher_providers.dart';
import '../data/favorites_repository.dart';
import '../data/local_favorites_repository.dart';

/// Composition root for favorites storage.
final favoritesRepositoryProvider = Provider<FavoritesRepository>(
  (ref) => LocalFavoritesRepository(),
);

/// The student's favorites, loaded once and persisted on every change.
class FavoritesController extends AsyncNotifier<Set<FavoriteRef>> {
  @override
  Future<Set<FavoriteRef>> build() =>
      ref.watch(favoritesRepositoryProvider).load();

  bool contains(FavoriteRef ref) => state.value?.contains(ref) ?? false;

  /// Adds [target] if absent, removes it if present. Persists the result.
  Future<void> toggle(FavoriteRef target) async {
    final current = state.value ?? await future;
    final next = Set<FavoriteRef>.from(current);
    if (!next.remove(target)) {
      next.add(target);
    }
    state = AsyncData(next);
    await ref.read(favoritesRepositoryProvider).save(next);
  }
}

final favoritesControllerProvider =
    AsyncNotifierProvider<FavoritesController, Set<FavoriteRef>>(
      FavoritesController.new,
    );

/// Whether one listing is a favorite. Cheap to watch from a button.
final isFavoriteProvider = Provider.family<bool, FavoriteRef>(
  (ref, target) =>
      ref.watch(favoritesControllerProvider).value?.contains(target) ?? false,
);

final favoriteTeachersProvider = FutureProvider<List<Teacher>>((ref) async {
  final favorites = await ref.watch(favoritesControllerProvider.future);
  final ids = [
    for (final f in favorites)
      if (f.kind == FavoriteKind.teacher) f.id,
  ];
  final teachers = await ref.watch(teacherRepositoryProvider).getTeachers(ids);
  teachers.sort((a, b) => a.fullName.compareTo(b.fullName));
  return teachers;
});

final favoriteCentersProvider = FutureProvider<List<Center>>((ref) async {
  final favorites = await ref.watch(favoritesControllerProvider.future);
  final ids = [
    for (final f in favorites)
      if (f.kind == FavoriteKind.center) f.id,
  ];
  final centers = await ref
      .watch(centerRepositoryProvider)
      .getCentersByIds(ids);
  centers.sort((a, b) => a.name.compareTo(b.name));
  return centers;
});
