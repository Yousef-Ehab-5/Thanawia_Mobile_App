import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:thanawia/data/auth/supabase_auth_repository.dart';

/// Settings for the tests that talk to a real Supabase server.
///
/// They run only when a **local test stack** is running (`supabase start`, see
/// `supabase/README.md`) and these are given in the environment:
///
/// ```
/// SUPABASE_TEST_URL=http://127.0.0.1:54321
/// SUPABASE_TEST_PUBLISHABLE_KEY=<the local publishable/anon key `supabase start` prints>
/// SUPABASE_TEST_CONFIRM_EMAIL=on     # only when the stack runs with confirmations on
/// ```
///
/// **They never run against the hosted development project.** Only a server on
/// this computer is accepted, unless a separate test project is named
/// explicitly with `SUPABASE_TEST_ALLOW_HOST=<its exact host>`.
abstract final class SupabaseTestConfig {
  static String get url => Platform.environment['SUPABASE_TEST_URL'] ?? '';
  static String get key =>
      Platform.environment['SUPABASE_TEST_PUBLISHABLE_KEY'] ?? '';

  /// Whether the stack under test sends confirmation emails (Confirm email on).
  static bool get confirmEmail =>
      (Platform.environment['SUPABASE_TEST_CONFIRM_EMAIL'] ?? '') == 'on';

  /// The local mailbox (Mailpit, started with the stack).
  static String get mailboxUrl =>
      Platform.environment['SUPABASE_TEST_MAILBOX_URL'] ??
      'http://127.0.0.1:54324';

  /// Why the tests cannot run, or `null` when they can.
  static String? get problem {
    if (url.isEmpty || key.isEmpty) {
      return 'No local Supabase stack configured (SUPABASE_TEST_URL and '
          'SUPABASE_TEST_PUBLISHABLE_KEY). See supabase/README.md.';
    }
    final host = Uri.tryParse(url)?.host ?? '';
    final local = host == '127.0.0.1' || host == 'localhost';
    final allowed = Platform.environment['SUPABASE_TEST_ALLOW_HOST'] == host;
    if (!local && !allowed) {
      return 'Refusing to run against "$host": only a local stack is accepted '
          '(set SUPABASE_TEST_ALLOW_HOST to a separate test project).';
    }
    return null;
  }

  static bool get unavailable => problem != null;
}

/// PKCE verifiers kept in memory (the tests are not an app with a disk).
class MemoryVerifierStorage extends GotrueAsyncStorage {
  final Map<String, String> _values = {};

  @override
  Future<String?> getItem({required String key}) async => _values[key];

  @override
  Future<void> removeItem({required String key}) async => _values.remove(key);

  @override
  Future<void> setItem({required String key, required String value}) async =>
      _values[key] = value;
}

/// A new phone talking to the test stack: its own client and repository, so its
/// session is separate from the others'.
SupabaseAuthRepository newTestPhone() {
  final client = SupabaseClient(
    SupabaseTestConfig.url,
    SupabaseTestConfig.key,
    authOptions: AuthClientOptions(pkceAsyncStorage: MemoryVerifierStorage()),
  );
  return SupabaseAuthRepository(client);
}

var _serial = 0;

/// A value that was never used before on this stack.
String uniqueTag() => '${DateTime.now().microsecondsSinceEpoch}-${_serial++}';
