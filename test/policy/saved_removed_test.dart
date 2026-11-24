import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/routing/app_routes.dart';

// Owner decision RB-13 (24 Nov 2026, plan §0): Saved, favorites and the bookmark
// are removed from the product, and the Schedule tab takes the third place. This
// keeps them out of lib/ (CLAUDE.md rule 3).

Iterable<File> _libFiles() => Directory('lib')
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart') || f.path.endsWith('.arb'));

void main() {
  test('the tabs are Home, Explore, Schedule, Profile', () {
    expect(AppRoutes.tabs, ['/home', '/explore', '/schedule', '/profile']);
  });

  test('there is no Saved feature folder or screen', () {
    expect(Directory('lib/features/saved').existsSync(), isFalse);
    expect(Directory('lib/features/schedule').existsSync(), isTrue);
  });

  test('nothing in lib/ offers Saved, favorites or a bookmark', () {
    const banned = [
      'Icons.bookmark',
      'SavedScreen',
      'navSaved',
      "'/saved'",
      'AppRoutes.saved',
      'features/saved',
      'FavoritesRepository',
      'favoritesProvider',
    ];
    for (final file in _libFiles()) {
      final source = file.readAsStringSync();
      for (final word in banned) {
        expect(
          source.contains(word),
          isFalse,
          reason: '${file.path} contains $word',
        );
      }
    }
  });
}
