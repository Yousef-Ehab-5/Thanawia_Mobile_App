import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/launch/external_launcher.dart';
import 'package:thanawia/data/models/contact_channel.dart';
import 'package:url_launcher/url_launcher.dart' as plugin;

/// The function that asks the platform to open [url]. The plugin's `launchUrl`
/// in the app; a recording function in tests.
typedef LaunchUrl =
    Future<bool> Function(Uri url, {required plugin.LaunchMode mode});

Future<bool> _pluginLaunch(Uri url, {required plugin.LaunchMode mode}) =>
    plugin.launchUrl(url, mode: mode);

/// [ExternalLauncher] on the `url_launcher` plugin.
///
/// - **Only `launchUrl` is used, never `canLaunchUrl`**: the plugin documents
///   that `canLaunchUrl` can return false although launching works, and it would
///   need Android package-visibility and iOS scheme entries. A refusal from
///   `launchUrl` is the failure.
/// - **Call:** `tel:` with [plugin.LaunchMode.externalApplication]. The platform
///   shows the dialer (or its own call confirmation); the app places no call and
///   asks for no call permission.
/// - **WhatsApp:** `https://wa.me/<digits>` (no query, so no message) with
///   [plugin.LaunchMode.externalNonBrowserApplication], so that a phone without
///   the WhatsApp application reports a failure instead of opening a web page.
///   The plugin documents that mode for Android 11 (API 30) and later; on
///   earlier versions the platform may substitute another mode. How iOS treats
///   it has **not been verified**.
/// - **Failures:** `false`, a thrown error of any kind and an invalid number are
///   all the same [Err]. Nothing is logged, and no error carries the number.
class UrlLauncherExternalLauncher implements ExternalLauncher {
  const UrlLauncherExternalLauncher({this.launch = _pluginLaunch});

  /// Asks the platform to open a link; replaced in tests.
  final LaunchUrl launch;

  @override
  Future<Result<void>> dial(String phoneNumber) {
    if (!isInternationalPhoneNumber(phoneNumber)) return _invalid();
    return _open(
      Uri(scheme: 'tel', path: phoneNumber),
      plugin.LaunchMode.externalApplication,
    );
  }

  @override
  Future<Result<void>> openWhatsApp(String phoneNumber) {
    if (!isInternationalPhoneNumber(phoneNumber)) return _invalid();
    // wa.me takes the number without the plus sign.
    return _open(
      Uri.https('wa.me', '/${phoneNumber.substring(1)}'),
      plugin.LaunchMode.externalNonBrowserApplication,
    );
  }

  Future<Result<void>> _invalid() async =>
      const Err(UnexpectedFailure('invalid phone number'));

  Future<Result<void>> _open(Uri url, plugin.LaunchMode mode) async {
    try {
      return await launch(url, mode: mode)
          ? const Ok(null)
          : const Err(UnexpectedFailure('not handled'));
    } on Object {
      // The platform's error text can contain the number: it is dropped.
      return const Err(UnexpectedFailure('launch error'));
    }
  }
}
