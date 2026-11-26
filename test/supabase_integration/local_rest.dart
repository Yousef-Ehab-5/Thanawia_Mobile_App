import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestClient;

/// The LOCAL test database behind a local PostgREST (see
/// `supabase/local-postgres/README.md`): plain PostgreSQL 17 with stubbed
/// Supabase schemas, the real migrations, and test support. Not hosted Supabase.
///
/// Configured by the environment:
///   THANAWIA_TEST_REST_URL=http://127.0.0.1:3000
///   THANAWIA_TEST_JWT_SECRET=(the jwt-secret of the local postgrest.conf)
/// Only a server on this computer is accepted.
abstract final class LocalRest {
  static String get url => Platform.environment['THANAWIA_TEST_REST_URL'] ?? '';
  static String get secret =>
      Platform.environment['THANAWIA_TEST_JWT_SECRET'] ?? '';

  static String? get problem {
    if (url.isEmpty || secret.isEmpty) {
      return 'No local test REST API configured (THANAWIA_TEST_REST_URL and '
          'THANAWIA_TEST_JWT_SECRET). See supabase/local-postgres/README.md.';
    }
    final host = Uri.tryParse(url)?.host ?? '';
    if (host != '127.0.0.1' && host != 'localhost') {
      return 'Refusing to run against "$host": local test database only.';
    }
    return null;
  }

  /// A client acting as a signed-in person.
  static PostgrestClient asUser(String userId) =>
      _client({'sub': userId, 'role': 'authenticated'});

  /// A client acting as the service role (test support only).
  static PostgrestClient asService() => _client({'role': 'service_role'});

  static PostgrestClient _client(Map<String, Object?> claims) =>
      PostgrestClient(
        url,
        headers: {'Authorization': 'Bearer ${mintToken(secret, claims)}'},
      );
}

/// An HS256 token signed with the local secret (what Supabase Auth would issue).
String mintToken(String secret, Map<String, Object?> claims) {
  String b64(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');
  final header = b64(utf8.encode(jsonEncode({'alg': 'HS256', 'typ': 'JWT'})));
  final payload = b64(
    utf8.encode(
      jsonEncode({
        ...claims,
        'exp':
            DateTime.now()
                .add(const Duration(hours: 2))
                .millisecondsSinceEpoch ~/
            1000,
      }),
    ),
  );
  final signature = Hmac(
    sha256,
    utf8.encode(secret),
  ).convert(utf8.encode('$header.$payload'));
  return '$header.$payload.${b64(signature.bytes)}';
}
