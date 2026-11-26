import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/auth/secure_auth_storage.dart';
import 'package:thanawia/data/auth/supabase_auth_repository.dart';

// NO SERVER: a saved session restored while the network is down. Found on the
// emulator against the hosted project: an offline start showed the sign-in
// screen although the session was valid, because the start waited for the
// profile and treated a network failure as "signed out".

class _MemoryStore implements SecretStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

const _userId = '00000000-0000-4000-8000-0000000000a1';

String _b64(Map<String, Object?> json) =>
    base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');

/// A session that is valid for an hour, for a client whose server is
/// unreachable (port 9): every request fails at the connection.
Future<SupabaseClient> _offlineClientWithSession() async {
  final client = SupabaseClient(
    'http://127.0.0.1:9',
    'test-publishable-key',
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
  final expiresAt = DateTime.now().add(const Duration(hours: 1));
  final token =
      '${_b64({'alg': 'HS256', 'typ': 'JWT'})}.'
      '${_b64({'sub': _userId, 'role': 'authenticated', 'exp': expiresAt.millisecondsSinceEpoch ~/ 1000})}.'
      'signature';
  await client.auth.recoverSession(
    jsonEncode({
      'access_token': token,
      'token_type': 'bearer',
      'expires_in': 3600,
      'expires_at': expiresAt.millisecondsSinceEpoch ~/ 1000,
      'refresh_token': 'refresh-token',
      'user': {
        'id': _userId,
        'aud': 'authenticated',
        'email': 'saved.student@example.test',
        'created_at': '2026-11-26T10:00:00Z',
        'app_metadata': <String, Object?>{},
        'user_metadata': <String, Object?>{},
      },
    }),
  );
  return client;
}

Map<String, Object?> _savedRow() => {
  'id': _userId,
  'first_name': 'Saved',
  'second_name': 'Dev',
  'last_name': 'Student',
  'date_of_birth': '2010-11-03',
  'area_id': 'shoubra',
  'system_id': 'thanaweya-amma',
  'grade_id': 'secondary-3',
  'track_id': 'ta-science',
};

void main() {
  test('offline with a saved profile: the student stays signed in', () async {
    final client = await _offlineClientWithSession();
    final store = _MemoryStore()
      ..values['thanawia.profile.v1'] = jsonEncode({
        'id': _userId,
        'row': _savedRow(),
      });
    final repo = SupabaseAuthRepository(client, profileStore: store);
    await repo.restore();
    expect(repo.current?.id, _userId);
    expect(repo.current?.firstName, 'Saved');
    // The background refresh fails (offline) and keeps the saved profile.
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(repo.current?.firstName, 'Saved');
    expect(store.values, isNotEmpty);
  });

  test('signing out forgets the saved profile and the session, even '
      'offline', () async {
    final client = await _offlineClientWithSession();
    final store = _MemoryStore()
      ..values['thanawia.profile.v1'] = jsonEncode({
        'id': _userId,
        'row': _savedRow(),
      });
    final repo = SupabaseAuthRepository(client, profileStore: store);
    await repo.restore();
    expect(repo.current, isNotNull);
    final result = await repo.signOut();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(repo.current, isNull);
    expect(client.auth.currentSession, isNull);
    expect(store.values.containsKey('thanawia.profile.v1'), isFalse);
    // Signed out on this phone: the app must say so, not "couldn't sign out".
    expect(result, isA<Ok<bool>>());
  });

  test('a profile saved for another account is never used', () async {
    final client = await _offlineClientWithSession();
    final store = _MemoryStore()
      ..values['thanawia.profile.v1'] = jsonEncode({
        'id': '00000000-0000-4000-8000-0000000000b2',
        'row': _savedRow(),
      });
    final repo = SupabaseAuthRepository(client, profileStore: store);
    await repo.restore();
    expect(repo.current, isNull);
  });

  test('without a saved profile an offline start stays signed out (the '
      'first start needs the server once)', () async {
    final client = await _offlineClientWithSession();
    final repo = SupabaseAuthRepository(client, profileStore: _MemoryStore());
    await repo.restore();
    expect(repo.current, isNull);
  });
}
