@Tags(['supabase'])
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/auth/auth_links.dart';
import 'package:thanawia/data/auth/auth_repository.dart';

import '../data/auth/auth_repository_contract.dart';
import 'supabase_test_config.dart';

// The email flows end to end on the local test stack with Confirm email ON: the
// confirmation email and the reset email arrive in the local mailbox (Mailpit),
// the test follows the link the way the phone would, and hands the resulting
// app link to the sign-in service. Skipped when no local stack with
// confirmations is configured. NOT RUN YET: Docker is not installed on the
// development machine (checklist L1 to L3), so this file is written but its
// behaviour is unverified.
//
//   supabase start    (with enable_confirmations = true in supabase/config.toml)
//   SUPABASE_TEST_CONFIRM_EMAIL=on flutter test test/supabase_integration --tags supabase

String? get _skip =>
    SupabaseTestConfig.problem ??
    (SupabaseTestConfig.confirmEmail
        ? null
        : 'The stack must run with Confirm email on (SUPABASE_TEST_CONFIRM_EMAIL=on).');

/// The newest email sent to [address]: its text, or `null` if none yet.
Future<String?> _latestMail(String address) async {
  final http = HttpClient();
  try {
    final list = await http.getUrl(
      Uri.parse(
        '${SupabaseTestConfig.mailboxUrl}/api/v1/search?query=to:$address',
      ),
    );
    final listBody = await (await list.close()).transform(utf8.decoder).join();
    final messages = (jsonDecode(listBody) as Map)['messages'] as List? ?? [];
    if (messages.isEmpty) return null;
    final id = (messages.first as Map)['ID'];
    final one = await http.getUrl(
      Uri.parse('${SupabaseTestConfig.mailboxUrl}/api/v1/message/$id'),
    );
    final oneBody = await (await one.close()).transform(utf8.decoder).join();
    final message = jsonDecode(oneBody) as Map;
    return '${message['Text']}\n${message['HTML']}';
  } finally {
    http.close();
  }
}

Future<String> _waitForMail(String address) async {
  for (var i = 0; i < 40; i++) {
    final mail = await _latestMail(address);
    if (mail != null) return mail;
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
  throw TimeoutException('no email arrived for $address');
}

/// Follows the email's link on the server and returns the app link it redirects
/// to (`thanawia://auth-callback?code=...`), as the phone's browser would.
Future<Uri> _appLinkFrom(String mail) async {
  final match = RegExp(
    r'https?://[^\s"<>]+/auth/v1/verify\?[^\s"<>]+',
  ).firstMatch(mail);
  if (match == null) fail('no verification link in the email:\n$mail');
  final url = match.group(0)!.replaceAll('&amp;', '&');
  final http = HttpClient()..autoUncompress = true;
  try {
    final request = await http.getUrl(Uri.parse(url));
    request.followRedirects = false;
    final response = await request.close();
    final location = response.headers.value('location');
    await response.drain<void>();
    if (location == null) {
      fail('the link did not redirect (status ${response.statusCode})');
    }
    final link = Uri.parse(location);
    expect(isAuthCallbackUri(link), isTrue, reason: 'redirect was $location');
    return link;
  } finally {
    http.close();
  }
}

Future<void> _until(bool Function() test, String what) async {
  for (var i = 0; i < 60; i++) {
    if (test()) return;
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  fail('timed out waiting for $what');
}

void main() {
  test(
    'sign-up gives the neutral answer, the link confirms and signs in',
    () async {
      final tag = uniqueTag();
      final data = contractStudent(tag);
      final phone = newTestPhone();
      final events = <AuthLinkEvent>[];
      phone.linkEvents().listen(events.add);

      final result = await phone.signUp(data);
      expect((result as Ok<AuthOutcome>).value, isA<NeedsEmailConfirmation>());
      expect(phone.current, isNull);

      // Signing in before confirming is refused.
      final early = await phone.signIn(
        email: data.email,
        password: data.password,
      );
      expect(
        early,
        const Ok<AuthOutcome>(AuthRefused(AuthRefusal.emailNotConfirmed)),
      );

      // The same address again looks exactly like a new one.
      final again = await newTestPhone().signUp(data);
      expect((again as Ok<AuthOutcome>).value, isA<NeedsEmailConfirmation>());

      // The student opens the link on the phone that signed up.
      final link = await _appLinkFrom(await _waitForMail(data.email));
      await phone.debugClient.auth.getSessionFromUrl(link);
      await _until(() => phone.current != null, 'the profile after the link');
      expect(phone.current!.email, data.email.toLowerCase());
      expect(events, contains(AuthLinkEvent.emailConfirmed));
    },
    skip: _skip,
  );

  test('a link used a second time is a link failure, not a crash', () async {
    final data = contractStudent(uniqueTag());
    final phone = newTestPhone();
    await phone.signUp(data);
    final link = await _appLinkFrom(await _waitForMail(data.email));
    await phone.debugClient.auth.getSessionFromUrl(link);
    await _until(() => phone.current != null, 'the profile');
    await phone.signOut();
    await expectLater(
      phone.debugClient.auth.getSessionFromUrl(link),
      throwsA(anything),
    );
  }, skip: _skip);

  test(
    'a reset link holds the app in recovery until a new password is set',
    () async {
      final data = contractStudent(uniqueTag());
      final phone = newTestPhone();
      await phone.signUp(data);
      await phone.debugClient.auth.getSessionFromUrl(
        await _appLinkFrom(await _waitForMail(data.email)),
      );
      await _until(() => phone.current != null, 'the confirmed account');
      await phone.signOut();

      expect(await phone.sendPasswordReset(data.email), const Ok(true));
      final resetLink = await _appLinkFrom(await _waitForMail(data.email));
      await phone.debugClient.auth.getSessionFromUrl(resetLink);
      await _until(() => phone.inPasswordRecovery, 'the recovery state');

      expect(
        await phone.updatePassword('brandnew456'),
        const Ok<AuthRefusal?>(null),
      );
      expect(phone.inPasswordRecovery, isFalse);
      await phone.signOut();
      final fresh = await phone.signIn(
        email: data.email,
        password: 'brandnew456',
      );
      expect((fresh as Ok<AuthOutcome>).value, isA<SignedIn>());
    },
    skip: _skip,
  );
}
