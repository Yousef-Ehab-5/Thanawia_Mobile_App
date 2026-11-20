import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/launch/external_launcher.dart';
import 'package:thanawia/data/models/contact_channel.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

/// One row of the contact sheet: a verified channel of the recipient (S07
/// §4.9, S08 §4.7 and the Contact/Directions addendum §2).
final class ContactOptionData with ValueEquality {
  const ContactOptionData({
    required this.kind,
    required this.label,
    required this.number,
    required this.semanticLabel,
    required this.failureMessage,
  });

  final ContactChannelKind kind;

  /// "Call" or "WhatsApp".
  final String label;

  /// The verified number **exactly as stored** (international format), shown
  /// beneath the label with no regrouping, and the only value ever handed to
  /// the launcher.
  final String number;

  /// "Call, plus 2 0 1 …": the number is read digit by digit.
  final String semanticLabel;

  /// "Couldn't open phone. Try another option."
  final String failureMessage;

  @override
  List<Object?> get props => [
    kind,
    label,
    number,
    semanticLabel,
    failureMessage,
  ];
}

/// The contact sheet: who the student is contacting, and how.
final class ContactSheetData with ValueEquality {
  const ContactSheetData({
    required this.title,
    required this.closeLabel,
    required this.options,
  });

  /// Always names the actual recipient: "Contact Omar Nabil" (the teacher
  /// directly), "Contact Horizon Learning Center" (a center), or "Contact
  /// Horizon Learning Center · Shoubra branch" (the selected branch). A
  /// center's number is never presented as the teacher's own.
  final String title;
  final String closeLabel;

  /// Verified channels only, **Call first, then WhatsApp**; never empty.
  final List<ContactOptionData> options;

  @override
  List<Object?> get props => [title, closeLabel, options];
}

/// Builds the sheet for the given verified [channels], or `null` when there is
/// none: no channel, no sheet (the screen then shows its "not available" note).
///
/// The sheet opens even for a single channel (addendum A-1, so the title always
/// names the recipient).
ContactSheetData? buildContactSheet({
  required String title,
  required Iterable<ContactChannel> channels,
  required AppLocalizations l10n,
}) {
  final ordered = channels.toList()
    ..sort((a, b) => a.kind.index.compareTo(b.kind.index));
  if (ordered.isEmpty) return null;
  return ContactSheetData(
    title: title,
    closeLabel: l10n.closeContactOptions,
    options: [for (final channel in ordered) _option(channel, l10n)],
  );
}

ContactOptionData _option(ContactChannel channel, AppLocalizations l10n) {
  final (label, app) = switch (channel.kind) {
    ContactChannelKind.call => (l10n.contactCall, l10n.appNamePhone),
    ContactChannelKind.whatsApp => (l10n.contactWhatsApp, l10n.appNameWhatsApp),
  };
  final digits = channel.phoneNumber.substring(1).split('').join(' ');
  return ContactOptionData(
    kind: channel.kind,
    label: label,
    number: channel.phoneNumber,
    semanticLabel: l10n.contactOptionA11y(
      label,
      l10n.contactNumberSpoken(digits),
    ),
    failureMessage: l10n.couldntOpenApp(app),
  );
}

/// What happened when the student chose a row.
enum ContactLaunchOutcome {
  /// The phone's own application was opened.
  opened,

  /// It could not be opened: the View shows the option's failure message.
  failed,

  /// Nothing was attempted: the action is not enabled, the option is not one
  /// of the sheet's verified channels, or another launch is in progress. This
  /// is the defence in depth behind the disabled button (demo listings never
  /// reach the launcher).
  ignored,
}

/// Launches [option] from [sheet] through [launcher], but only if the Contact
/// action is [enabled] and [option] is one of the sheet's own rows. Never
/// throws; never places a call or sends a message (the dialer is only opened,
/// the chat is only opened with no text).
Future<ContactLaunchOutcome> launchContactOption({
  required ExternalLauncher launcher,
  required bool enabled,
  required ContactSheetData? sheet,
  required ContactOptionData option,
}) async {
  if (!enabled || sheet == null || !sheet.options.contains(option)) {
    return ContactLaunchOutcome.ignored;
  }
  final result = switch (option.kind) {
    ContactChannelKind.call => await launcher.dial(option.number),
    ContactChannelKind.whatsApp => await launcher.openWhatsApp(option.number),
  };
  return switch (result) {
    Ok() => ContactLaunchOutcome.opened,
    Err() => ContactLaunchOutcome.failed,
  };
}
