import 'package:web/web.dart' as web;

/// Loads the page again, at the same address. Imported only by main.dart
/// (tests run on the VM).
void reloadPage() => web.window.location.reload();
