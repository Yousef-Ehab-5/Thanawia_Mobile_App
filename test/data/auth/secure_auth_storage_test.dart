import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thanawia/data/auth/secure_auth_storage.dart';

/// An in-memory [SecretStore] whose reads, writes and deletes can be made to
/// fail, like a Keystore that is unavailable or whose key was invalidated.
class _FakeStore implements SecretStore {
  final Map<String, String> values = {};
  bool failReads = false;
  bool failWrites = false;
  bool failDeletes = false;

  @override
  Future<String?> read(String key) async {
    if (failReads) throw StateError('keystore unavailable');
    return values[key];
  }

  @override
  Future<void> write(String key, String value) async {
    if (failWrites) throw StateError('keystore unavailable');
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    if (failDeletes) throw StateError('keystore unavailable');
    values.remove(key);
  }
}

void main() {
  group('SecureSessionStorage', () {
    test('keeps the session and gives it back', () async {
      final store = _FakeStore();
      final storage = SecureSessionStorage(store);
      expect(await storage.hasAccessToken(), isFalse);
      await storage.persistSession('{"session":"abc"}');
      expect(await storage.hasAccessToken(), isTrue);
      expect(await storage.accessToken(), '{"session":"abc"}');
      expect(store.values[sessionStorageKey], '{"session":"abc"}');
    });

    test('removes the session', () async {
      final store = _FakeStore();
      final storage = SecureSessionStorage(store);
      await storage.persistSession('x');
      await storage.removePersistedSession();
      expect(await storage.hasAccessToken(), isFalse);
      expect(store.values, isEmpty);
    });

    test('a read that fails clears the entry and starts signed out', () async {
      final store = _FakeStore()..values[sessionStorageKey] = 'old';
      final storage = SecureSessionStorage(store);
      store.failReads = true;
      expect(await storage.accessToken(), isNull);
      expect(await storage.hasAccessToken(), isFalse);
      // The broken entry is deleted, so the next start is clean.
      store.failReads = false;
      expect(store.values.containsKey(sessionStorageKey), isFalse);
    });

    test('a read and a delete that both fail still never throw', () async {
      final store = _FakeStore()
        ..failReads = true
        ..failDeletes = true;
      final storage = SecureSessionStorage(store);
      expect(await storage.accessToken(), isNull);
      await storage.removePersistedSession();
    });

    test(
      'a write that fails does not throw (signed in for this run)',
      () async {
        final store = _FakeStore()..failWrites = true;
        final storage = SecureSessionStorage(store);
        await storage.persistSession('x');
        expect(store.values, isEmpty);
      },
    );
  });

  group('SecureCodeVerifierStorage', () {
    test('stores each verifier under its own prefixed key', () async {
      final store = _FakeStore();
      final storage = SecureCodeVerifierStorage(store);
      await storage.setItem(key: 'a-code-verifier', value: 'v1');
      await storage.setItem(key: 'b-code-verifier', value: 'v2');
      expect(await storage.getItem(key: 'a-code-verifier'), 'v1');
      expect(await storage.getItem(key: 'b-code-verifier'), 'v2');
      expect(
        store.values.keys,
        everyElement(startsWith(codeVerifierKeyPrefix)),
      );
      await storage.removeItem(key: 'a-code-verifier');
      expect(await storage.getItem(key: 'a-code-verifier'), isNull);
      expect(await storage.getItem(key: 'b-code-verifier'), 'v2');
    });

    test('never mixes with the session entry', () async {
      final store = _FakeStore();
      await SecureSessionStorage(store).persistSession('session');
      final storage = SecureCodeVerifierStorage(store);
      await storage.removeItem(key: sessionStorageKey);
      expect(store.values[sessionStorageKey], 'session');
    });

    test('failures never throw', () async {
      final store = _FakeStore()
        ..failReads = true
        ..failWrites = true
        ..failDeletes = true;
      final storage = SecureCodeVerifierStorage(store);
      await storage.setItem(key: 'k', value: 'v');
      expect(await storage.getItem(key: 'k'), isNull);
      await storage.removeItem(key: 'k');
    });
  });

  group('removeLegacyPlainSession', () {
    test(
      'deletes the plain session and verifier, keeps everything else',
      () async {
        SharedPreferences.setMockInitialValues({
          'sb-abcdefgh-auth-token': '{"refresh_token":"secret"}',
          'sb-abcdefgh-auth-token-code-verifier': 'verifier',
          'SUPABASE_PERSIST_SESSION_KEY': 'other',
          'something_else': 'keep',
        });
        expect(await removeLegacyPlainSession(), 2);
        final preferences = await SharedPreferences.getInstance();
        expect(preferences.getKeys(), {
          'SUPABASE_PERSIST_SESSION_KEY',
          'something_else',
        });
      },
    );

    test('does nothing when there is nothing to remove', () async {
      SharedPreferences.setMockInitialValues({'something_else': 'keep'});
      expect(await removeLegacyPlainSession(), 0);
    });
  });
}
