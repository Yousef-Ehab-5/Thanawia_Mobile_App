/// Where a password reset link brings the browser back: this dashboard's own
/// address, with no query or fragment.
///
/// Built from the parts on purpose. `Uri.replace(query: '', fragment: '')`
/// leaves a trailing `?#`, which does not match an exact entry in Supabase's
/// list of allowed redirect addresses.
String passwordResetRedirect(Uri base) => Uri(
  scheme: base.scheme,
  host: base.host,
  port: base.hasPort ? base.port : null,
  path: base.path,
).toString();
