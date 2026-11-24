import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:thanawia/data/auth/auth_links.dart';
import 'package:thanawia/data/auth/supabase_auth_repository.dart';

void main() {
  group('isAuthCallbackUri', () {
    bool ok(String url) => isAuthCallbackUri(Uri.parse(url));

    test('accepts our link with a PKCE code', () {
      expect(ok('thanawia://auth-callback?code=abc123'), isTrue);
      expect(ok('thanawia://auth-callback/?code=abc123'), isTrue);
    });

    test('accepts our link carrying an error (expired, denied)', () {
      expect(
        ok(
          'thanawia://auth-callback?error=access_denied'
          '&error_code=otp_expired&error_description=Email+link+expired',
        ),
        isTrue,
      );
      expect(
        ok(
          'thanawia://auth-callback#error=access_denied&error_code=otp_expired',
        ),
        isTrue,
      );
    });

    test('accepts a code in the fragment', () {
      expect(ok('thanawia://auth-callback#code=abc'), isTrue);
    });

    test(
      'refuses the implicit-flow access_token (it would sign in blindly)',
      () {
        expect(
          ok(
            'thanawia://auth-callback#access_token=a&refresh_token=b'
            '&token_type=bearer&expires_in=3600&type=recovery',
          ),
          isFalse,
        );
      },
    );

    test('refuses our link without a code or an error', () {
      expect(ok('thanawia://auth-callback'), isFalse);
      expect(ok('thanawia://auth-callback?utm=1'), isFalse);
    });

    test('refuses other hosts, other schemes and look-alikes', () {
      expect(ok('thanawia://other?code=abc'), isFalse);
      expect(ok('thanawia://auth-callback.evil.test?code=abc'), isFalse);
      expect(ok('other://auth-callback?code=abc'), isFalse);
      expect(ok('https://auth-callback/?code=abc'), isFalse);
      expect(ok('https://example.test/auth/callback?code=abc'), isFalse);
    });

    test('a malformed fragment is not a crash', () {
      expect(ok('thanawia://auth-callback#%zz'), isFalse);
      expect(ok('thanawia://auth-callback?code=1#%zz'), isTrue);
    });

    test(
      'the redirect URL the emails use is the one the predicate accepts',
      () {
        expect(authRedirectUrl, 'thanawia://auth-callback');
        expect(ok('$authRedirectUrl?code=x'), isTrue);
      },
    );
  });

  group('isLinkFailure', () {
    test('a code that cannot be exchanged is a link failure', () {
      expect(
        isLinkFailure(const AuthPKCEGrantCodeExchangeError('no verifier')),
        isTrue,
      );
    });

    test('expired and denied links are link failures', () {
      expect(
        isLinkFailure(
          const AuthException(
            'Email link is invalid or has expired',
            statusCode: 'otp_expired',
            code: 'access_denied',
          ),
        ),
        isTrue,
      );
      expect(
        isLinkFailure(const AuthApiException('x', code: 'flow_state_expired')),
        isTrue,
      );
    });

    test('the plain error seen on a real device is a link failure', () {
      // Opening a link on a phone that did not ask for it (no verifier saved).
      expect(
        isLinkFailure(
          const AuthException(
            'Code verifier could not be found in local storage.',
          ),
        ),
        isTrue,
      );
      expect(
        isLinkFailure(
          const AuthException('Email link is invalid or has expired'),
        ),
        isTrue,
      );
      expect(
        isLinkFailure(
          const AuthException(
            'Error in URL with unspecified error_description',
          ),
        ),
        isTrue,
      );
    });

    test('network and refresh problems are not link failures', () {
      expect(
        isLinkFailure(AuthRetryableFetchException(message: 'offline')),
        isFalse,
      );
      expect(
        isLinkFailure(
          const AuthApiException('x', code: 'refresh_token_not_found'),
        ),
        isFalse,
      );
      expect(isLinkFailure(StateError('boom')), isFalse);
    });
  });
}
