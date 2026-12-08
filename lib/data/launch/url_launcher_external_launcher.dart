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

/// The longest destination handed over. Google limits a maps link to 2,048
/// characters; an address is far shorter, and a longer one is not an address.
const maxDestinationLength = 500;

/// Whether [destination] can be handed to a maps application: not blank, not
/// longer than [maxDestinationLength], and free of control characters (line
/// breaks, tabs, NUL). Used by the launcher before it builds any link.
bool isUsableDestination(String destination) =>
    destination.trim().isNotEmpty &&
    destination.length <= maxDestinationLength &&
    !_controlCharacters.hasMatch(destination);

final RegExp _controlCharacters = RegExp(r'[\u0000-\u001F\u007F]');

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
/// - **Directions:** the documented Google Maps URL for directions,
///   `https://www.google.com/maps/dir/?api=1&destination=<address>&dir_action=navigate`,
///   with [plugin.LaunchMode.externalApplication]. `destination` is the branch's
///   verified address exactly as recorded (percent-encoded, so it cannot add
///   parameters). Google documents `dir_action=navigate` as launching
///   "turn-by-turn navigation or route preview" and as ignored where navigation
///   is not available, and documents that on Android and iOS the link opens the
///   Google Maps application if it is installed and **otherwise the maps web
///   page in the browser**. That browser fallback is accepted for directions (it
///   still shows the destination); only a refusal is a failure. Apple Maps is
///   **not** used: its link format could not be verified, and iOS behavior is
///   untested.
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

  @override
  Future<Result<void>> openDirections(String destination) {
    if (!isUsableDestination(destination)) return _invalid();
    return _open(
      Uri.https('www.google.com', '/maps/dir/', {
        'api': '1',
        'destination': destination,
        'dir_action': 'navigate',
      }),
      plugin.LaunchMode.externalApplication,
    );
  }

  @override
  Future<Result<void>> openLink(Uri url) {
    if (url.scheme != 'https' || url.host.isEmpty || url.userInfo.isNotEmpty) {
      return _invalid();
    }
    return _open(url, plugin.LaunchMode.externalApplication);
  }

  Future<Result<void>> _invalid() async =>
      const Err(UnexpectedFailure('invalid input'));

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
