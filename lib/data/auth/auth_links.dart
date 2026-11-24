/// The deep links that bring a student back into the app from an email
/// (authentication completion phase, S4 and S5).
///
/// **Development:** a custom scheme, `thanawia://auth-callback`. Another Android
/// app could register the same scheme, but sign-in uses PKCE: the one-time `code`
/// in the link is useless without the secret verifier saved on the student's own
/// phone, so a hijacker cannot turn it into a session.
///
/// **Before public release:** verified Android App Links and iOS Universal Links
/// on the Thanawia domain (step S10; the hosts go in [verifiedLinkHosts]).
const String authLinkScheme = 'thanawia';
const String authLinkHost = 'auth-callback';

/// The address given to the sign-in service as the place emails send the
/// student back to. It must also be listed under *Authentication → URL
/// Configuration → Redirect URLs* in the Supabase project.
const String authRedirectUrl = '$authLinkScheme://$authLinkHost';

/// Hosts of verified https links (empty until the domain exists, step S10).
const List<String> verifiedLinkHosts = <String>[];

/// Whether [uri] is a sign-in link that this app should hand to the sign-in
/// service: our scheme and host (or a verified https host), carrying a PKCE
/// `code` or an error. Every other link is left alone.
///
/// A link with an `access_token` (the older implicit flow) is **not** accepted:
/// it would sign the app in to whoever's account the link names.
bool isAuthCallbackUri(Uri uri) {
  final ours = uri.scheme == authLinkScheme && uri.host == authLinkHost;
  final verified =
      uri.scheme == 'https' &&
      verifiedLinkHosts.contains(uri.host) &&
      uri.path == '/auth/callback';
  if (!ours && !verified) return false;
  final fragment = _fragmentParameters(uri);
  bool has(String key) =>
      uri.queryParameters.containsKey(key) || fragment.containsKey(key);
  return has('code') ||
      has('error') ||
      has('error_code') ||
      has('error_description');
}

Map<String, String> _fragmentParameters(Uri uri) {
  if (uri.fragment.isEmpty) return const {};
  try {
    return Uri.splitQueryString(uri.fragment);
  } on FormatException {
    return const {};
  }
}
