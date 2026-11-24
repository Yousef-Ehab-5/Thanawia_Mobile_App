import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Where the sign-in session lives on the device (authentication completion
/// phase, S3).
///
/// `supabase_flutter` keeps the session (including the refresh token) and the
/// PKCE code verifiers of pending email links in `shared_preferences` by
/// default, which is a plain, unencrypted file. These adapters put the same
/// values in the platform's secure store instead: the Android Keystore through
/// `flutter_secure_storage`, and the iOS Keychain.
///
/// **Failure policy:** nothing here ever throws into the app. A value that
/// cannot be read (Keystore unavailable, key invalidated, restored file) is
/// deleted and reported as missing, so the app starts **signed out** and the
/// student signs in again. A write that fails is logged **without the value**
/// and the student stays signed in for this run.

/// The minimal contract the adapters need from a secure store, so tests can
/// replace the platform plugin with an in-memory fake.
abstract interface class SecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// The real store: Android Keystore (RSA-OAEP key wrapping an AES-GCM key, the
/// plugin default) and the iOS Keychain.
///
/// On iOS the item is readable after the first unlock **on this device only**:
/// it is not synced to iCloud Keychain and not restored on another device.
class FlutterSecretStore implements SecretStore {
  const FlutterSecretStore([
    this._storage = const FlutterSecureStorage(
      aOptions: AndroidOptions(resetOnError: true),
      iOptions: IOSOptions(
        accessibility: KeychainAccessibility.first_unlock_this_device,
      ),
    ),
  ]);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// The key under which the session is kept.
const String sessionStorageKey = 'thanawia.auth.session';

/// Prefix of the PKCE code-verifier entries.
const String codeVerifierKeyPrefix = 'thanawia.auth.pkce.';

Future<String?> _safeRead(SecretStore store, String key) async {
  try {
    return await store.read(key);
  } catch (error) {
    // Do not print the error text: it could carry platform details, never a
    // value, but nothing here needs it.
    debugPrint(
      'Secure storage read failed (${error.runtimeType}); '
      'clearing the entry.',
    );
    await _safeDelete(store, key);
    return null;
  }
}

Future<void> _safeWrite(SecretStore store, String key, String value) async {
  try {
    await store.write(key, value);
  } catch (error) {
    debugPrint('Secure storage write failed (${error.runtimeType}).');
  }
}

Future<void> _safeDelete(SecretStore store, String key) async {
  try {
    await store.delete(key);
  } catch (error) {
    debugPrint('Secure storage delete failed (${error.runtimeType}).');
  }
}

/// Keeps the signed-in session in the secure store.
class SecureSessionStorage extends LocalStorage {
  SecureSessionStorage(this._store);

  final SecretStore _store;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() async =>
      (await _safeRead(_store, sessionStorageKey)) != null;

  @override
  Future<String?> accessToken() => _safeRead(_store, sessionStorageKey);

  @override
  Future<void> removePersistedSession() =>
      _safeDelete(_store, sessionStorageKey);

  @override
  Future<void> persistSession(String persistSessionString) =>
      _safeWrite(_store, sessionStorageKey, persistSessionString);
}

/// Keeps the PKCE code verifier (the secret that ties an email link to the
/// phone that asked for it) in the secure store.
class SecureCodeVerifierStorage extends GotrueAsyncStorage {
  const SecureCodeVerifierStorage(this._store);

  final SecretStore _store;

  String _key(String key) => '$codeVerifierKeyPrefix$key';

  @override
  Future<String?> getItem({required String key}) =>
      _safeRead(_store, _key(key));

  @override
  Future<void> setItem({required String key, required String value}) =>
      _safeWrite(_store, _key(key), value);

  @override
  Future<void> removeItem({required String key}) =>
      _safeDelete(_store, _key(key));
}

/// Removes the plain-text session that older builds of the app saved in
/// `shared_preferences` (keys `sb-<project>-auth-token` and its code
/// verifier). There is no migration: only test accounts exist, so the student
/// simply signs in again, and no refresh token stays behind in a readable file.
///
/// Returns how many entries were removed. Never throws.
Future<int> removeLegacyPlainSession() async {
  try {
    final preferences = await SharedPreferences.getInstance();
    final keys = preferences.getKeys().where(_isLegacySessionKey).toList();
    for (final key in keys) {
      await preferences.remove(key);
    }
    return keys.length;
  } catch (error) {
    debugPrint('Legacy session cleanup failed (${error.runtimeType}).');
    return 0;
  }
}

bool _isLegacySessionKey(String key) =>
    key.startsWith('sb-') && key.contains('-auth-token');
