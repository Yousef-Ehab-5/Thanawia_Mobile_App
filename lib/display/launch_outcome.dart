/// What happened when the student asked the phone to open one of its own
/// applications (a contact channel, or directions).
enum LaunchOutcome {
  /// The phone's own application was opened.
  opened,

  /// It could not be opened: the View shows the failure message.
  failed,

  /// Nothing was attempted: the action is not enabled, the chosen option is not
  /// one the screen offered, or another launch is in progress. This is the
  /// defence in depth behind a disabled button (demo listings never reach the
  /// launcher).
  ignored,
}
