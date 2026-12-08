import 'package:thanawia/core/result.dart';

/// Hands a phone number or a destination to the phone's own applications
/// (Contact and Directions, S07 §4.9, S08 §4.7 and the Contact/Directions
/// addendum).
///
/// This is infrastructure, not data: it has a real implementation
/// (`UrlLauncherExternalLauncher`) and a fake for tests, and `bootstrap.dart`
/// chooses. Views never call it; a ViewModel's intent does, after checking that
/// the action is allowed.
///
/// **Privacy:** the number or address handed over is passed to the external
/// application, which handles it under its own terms. Implementations must not
/// log, store or send it anywhere else, and never pass any information about
/// the student.
///
/// Every method returns [Ok] when the hand-off started and an [Err] when it
/// could not: a number that is not valid, no application able to handle it, or
/// an error from the platform. Nothing is ever thrown to the caller.
abstract interface class ExternalLauncher {
  /// Opens the phone's dialer with [phoneNumber] (international format). The
  /// student still has to press Call: the app never places a call.
  Future<Result<void>> dial(String phoneNumber);

  /// Opens a WhatsApp chat with [phoneNumber] (international format) in the
  /// WhatsApp application, with **no prefilled message**. If the application is
  /// not available it is a failure: the app does not open a web page instead.
  Future<Result<void>> openWhatsApp(String phoneNumber);

  /// Asks the phone's maps application for **directions to** [destination]: the
  /// branch's verified address, exactly as recorded. This is a route request
  /// (the maps application plans it from the device's location under its own
  /// permissions), not a place search. The Thanawia app never reads the
  /// student's location and never invents or geocodes an address.
  ///
  /// Where no maps application can handle the request, the platform may open the
  /// maps web page in the browser instead; if nothing can handle it, it is a
  /// failure. A blank, over-long or control-character [destination] is never
  /// turned into a link.
  Future<Result<void>> openDirections(String destination);

  /// Opens a teacher's approved external [url] **outside the app**, in the
  /// browser or the site's own application. Only https is ever opened, and
  /// nothing about the student is added to it.
  Future<Result<void>> openLink(Uri url);
}
