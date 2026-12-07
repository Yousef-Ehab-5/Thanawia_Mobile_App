import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:thanawia/data/models/area.dart';
import 'package:thanawia/data/models/ids.dart';

/// Keeps the last list of areas on the device, so the app can name a student's
/// area and show the pickers offline or while the first read is still running.
/// It is a copy of what the database said, never a source of its own: with no
/// copy and no connection the app says the areas are unavailable (it does not
/// invent any).
abstract interface class AreaCache {
  /// The saved list, or empty when there is none (or it cannot be read).
  Future<List<Area>> load();

  Future<void> save(List<Area> areas);
}

/// For tests and builds that do not read areas from a backend.
final class NoAreaCache implements AreaCache {
  const NoAreaCache();

  @override
  Future<List<Area>> load() async => const [];

  @override
  Future<void> save(List<Area> areas) async {}
}

/// [AreaCache] over shared preferences.
final class PreferencesAreaCache implements AreaCache {
  const PreferencesAreaCache(this._preferences);

  final SharedPreferencesAsync _preferences;

  static const String key = 'thanawia.areas.v1';

  @override
  Future<List<Area>> load() async {
    try {
      final text = await _preferences.getString(key);
      if (text == null) return const [];
      return decodeAreas(text);
    } on Object {
      return const [];
    }
  }

  @override
  Future<void> save(List<Area> areas) async {
    try {
      await _preferences.setString(key, encodeAreas(areas));
    } on Object {
      // A cache that cannot be written is only a missing convenience.
    }
  }
}

String encodeAreas(List<Area> areas) => jsonEncode([
  for (final a in areas)
    {
      'id': a.id.value,
      'name': a.name,
      'nameAr': a.nameAr,
      'governorate': a.governorate,
      'governorateAr': a.governorateAr,
      'governorateId': a.governorateId,
      'governorateOrder': a.governorateOrder,
      'sortOrder': a.sortOrder,
      'active': a.active,
      'latitude': a.latitude,
      'longitude': a.longitude,
    },
]);

/// Reads what [encodeAreas] wrote. Anything unreadable gives an empty list.
List<Area> decodeAreas(String text) {
  try {
    final decoded = jsonDecode(text);
    if (decoded is! List) return const [];
    return [
      for (final item in decoded)
        if (item is Map<String, dynamic>)
          Area(
            id: AreaId(item['id'] as String),
            name: item['name'] as String,
            nameAr: item['nameAr'] as String?,
            governorate: item['governorate'] as String,
            governorateAr: item['governorateAr'] as String?,
            governorateId: item['governorateId'] as String?,
            governorateOrder: item['governorateOrder'] as int?,
            sortOrder: item['sortOrder'] as int,
            active: item['active'] as bool? ?? true,
            latitude: (item['latitude'] as num?)?.toDouble(),
            longitude: (item['longitude'] as num?)?.toDouble(),
          ),
    ];
  } on Object {
    return const [];
  }
}
