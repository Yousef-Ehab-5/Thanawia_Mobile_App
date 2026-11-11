import '../../../core/models/favorite_ref.dart';

/// Persistent storage for the student's favorites.
abstract interface class FavoritesRepository {
  Future<Set<FavoriteRef>> load();

  Future<void> save(Set<FavoriteRef> favorites);
}
