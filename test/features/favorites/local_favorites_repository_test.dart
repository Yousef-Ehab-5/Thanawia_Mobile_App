import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:thanawia/core/models/favorite_ref.dart';
import 'package:thanawia/features/favorites/data/local_favorites_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  test('starts empty', () async {
    final repo = LocalFavoritesRepository();
    expect(await repo.load(), isEmpty);
  });

  test('round-trips favorites across repository instances', () async {
    final first = LocalFavoritesRepository();
    await first.save({
      const FavoriteRef.teacher('t01'),
      const FavoriteRef.center('c02'),
    });

    final second = LocalFavoritesRepository();
    expect(await second.load(), {
      const FavoriteRef.teacher('t01'),
      const FavoriteRef.center('c02'),
    });
  });

  test('ignores corrupt stored values', () async {
    final prefs = SharedPreferencesAsync();
    await prefs.setStringList(LocalFavoritesRepository.storageKey, [
      'teacher:t01',
      'garbage',
      'unknownkind:x',
      ':',
    ]);
    final repo = LocalFavoritesRepository(preferences: prefs);
    expect(await repo.load(), {const FavoriteRef.teacher('t01')});
  });

  test('FavoriteRef encode/decode are inverses', () {
    const ref = FavoriteRef.center('c04');
    expect(FavoriteRef.decode(ref.encode()), ref);
    expect(FavoriteRef.decode('teacher:'), isNull);
    expect(FavoriteRef.decode('nope'), isNull);
  });
}
