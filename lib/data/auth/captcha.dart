/// CAPTCHA seam (authentication completion phase, S8).
///
/// The hosted project can require a Cloudflare Turnstile token on sign-up,
/// sign-in and password reset (Authentication → Attack Protection). The app
/// side is this interface: a [CaptchaProvider] produces a one-time token that is
/// sent with the request, and the server checks it with the Turnstile **secret**
/// key, which lives only in the Supabase dashboard (never here, never in the app).
///
/// Today the provider is [NoCaptcha] (no token), which is correct while CAPTCHA
/// is off, as in development. The Turnstile widget (a WebView that shows the
/// check and returns the token) plugs in here when the site key exists
/// (`TURNSTILE_SITE_KEY`, public) and the Cloudflare account has been created
/// by the owner; nothing else in the app changes.
enum CaptchaAction { signUp, signIn, passwordReset }

abstract interface class CaptchaProvider {
  /// Whether a check is required before sending requests.
  bool get enabled;

  /// Shows the check and returns the token, or `null` if the student did not
  /// complete it.
  Future<String?> solve(CaptchaAction action);
}

/// No CAPTCHA: development, tests, and builds without a Turnstile site key.
final class NoCaptcha implements CaptchaProvider {
  const NoCaptcha();

  @override
  bool get enabled => false;

  @override
  Future<String?> solve(CaptchaAction action) async => null;
}
