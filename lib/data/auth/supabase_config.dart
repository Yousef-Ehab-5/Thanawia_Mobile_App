/// Where the real backend is, read from the build (never written in the code).
///
/// Run or build with the values in a git-ignored file:
/// `flutter run --dart-define-from-file=env/supabase.json`
/// where `env/supabase.json` is `{"SUPABASE_URL": "...", "SUPABASE_ANON_KEY":
/// "..."}`. Only the **publishable key** (the public one; older projects call it the
/// "anon" key) is ever used in the app: it is safe to ship because the
/// database's security rules decide what it can reach. The
/// service-role key must never appear here or in the app.
abstract final class SupabaseConfig {
  static const String url = String.fromEnvironment('SUPABASE_URL');
  static const String publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  /// Whether both values were given. Without them the app uses in-memory
  /// accounts (demo), which keep nothing after the app closes.
  static bool get isConfigured => url.isNotEmpty && publishableKey.isNotEmpty;

  /// The **public** Cloudflare Turnstile site key. Empty: no CAPTCHA (development).
  /// The Turnstile secret key is never in the app: it goes only in the Supabase
  /// dashboard (Authentication → Attack Protection).
  static const String turnstileSiteKey = String.fromEnvironment(
    'TURNSTILE_SITE_KEY',
  );
}
