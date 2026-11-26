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

  /// Where the catalog (teachers, centers, offerings) comes from:
  /// `auto` (default): the Supabase database when it is configured, the
  /// fictional demo data otherwise; `demo`: always the demo data.
  static const String catalogSource = String.fromEnvironment(
    'CATALOG_SOURCE',
    defaultValue: 'auto',
  );

  /// Development only: the address of a database REST API to read the catalog
  /// from instead of the Supabase project (for example a local PostgREST on the
  /// development computer, see `supabase/local-postgres/README.md`). Empty: not
  /// used. It carries no key; only public (published) rows are readable.
  static const String catalogRestUrl = String.fromEnvironment(
    'CATALOG_REST_URL',
  );

  /// Development only, with [catalogRestUrl]: the signed token the local REST
  /// API accepts for the development student (minted by
  /// `supabase/local-postgres/dev_token.py` with the LOCAL secret; worthless
  /// anywhere else). Ignored in release builds.
  static const String devRestToken = String.fromEnvironment('DEV_REST_TOKEN');

  /// Where registrations, bookings and the Schedule live: `demo` (default):
  /// the labelled local simulation; `server`: the database functions (the
  /// development project or the local test database). The server keeps real
  /// groups closed until a written center agreement exists.
  static const String bookingSource = String.fromEnvironment(
    'BOOKING_SOURCE',
    defaultValue: 'demo',
  );

  /// The **public** Cloudflare Turnstile site key. Empty: no CAPTCHA (development).
  /// The Turnstile secret key is never in the app: it goes only in the Supabase
  /// dashboard (Authentication → Attack Protection).
  static const String turnstileSiteKey = String.fromEnvironment(
    'TURNSTILE_SITE_KEY',
  );
}
