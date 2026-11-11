import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/models/favorite_ref.dart';
import 'favorites_repository.dart';

/// Stores favorites on the device with `shared_preferences`.
///
/// Favorites are local-only in version 1; they sync to the backend in a later
/// phase.
class LocalFavoritesRepository implements FavoritesRepository {
  LocalFavoritesRepository({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const storageKey = 'favorites.v1';

  final SharedPreferencesAsync _preferences;

  @override
  Future<Set<FavoriteRef>> load() async {
    final raw = await _preferences.getStringList(storageKey) ?? const [];
    return {for (final item in raw) ?FavoriteRef.decode(item)};
  }

  @override
  Future<void> save(Set<FavoriteRef> favorites) async {
    final encoded = favorites.map((f) => f.encode()).toList()..sort();
    await _preferences.setStringList(storageKey, encoded);
  }
}
