import 'package:thanawia/data/models/verification.dart';

/// Whether [value] is a phone number in international format: a plus sign, then
/// 8 to 15 digits, the first not 0 (for example "+201000000000").
///
/// One rule for the model and for the launcher: a number that fails it is never
/// stored and never turned into a link.
bool isInternationalPhoneNumber(String value) =>
    _internationalNumber.hasMatch(value);

final RegExp _internationalNumber = RegExp(r'^\+[1-9]\d{7,14}$');

/// How a student can reach a teacher, center or branch (PRD F9).
enum ContactChannelKind { call, whatsApp }

/// One verified way to contact a real listing.
///
/// Only verified channels exist in the model (PRD FR-6), so an unverified phone
/// number can never be shown.
///
/// **Demo listings have no contact channels at all** (owner decision, Step 6
/// review): nothing in demo data may suggest that a real, verified contact
/// exists. Demo screens still show the contact and directions buttons, disabled,
/// based on the listing's `isDemo` flag alone (design system §9, DS-1…DS-8).
final class ContactChannel {
  /// [phoneNumber] is in international format, e.g. "+20…" (a plus sign and
  /// 8–15 digits).
  ContactChannel({
    required this.kind,
    required this.phoneNumber,
    required this.verification,
  }) {
    if (!isInternationalPhoneNumber(phoneNumber)) {
      throw ArgumentError.value(
        phoneNumber,
        'phoneNumber',
        'must be in international format, e.g. +20…',
      );
    }
  }

  final ContactChannelKind kind;
  final String phoneNumber;
  final Verification verification;

  @override
  bool operator ==(Object other) =>
      other is ContactChannel &&
      other.kind == kind &&
      other.phoneNumber == phoneNumber &&
      other.verification == verification;

  @override
  int get hashCode => Object.hash(kind, phoneNumber, verification);

  @override
  String toString() => 'ContactChannel($kind)';
}

/// Validates the channels of a listing: at most one channel per kind, and
/// none at all on demo listings.
List<ContactChannel> requireContactChannels(
  Iterable<ContactChannel> channels, {
  required bool isDemo,
}) {
  final list = List<ContactChannel>.unmodifiable(channels);
  if (isDemo && list.isNotEmpty) {
    throw ArgumentError.value(
      channels,
      'contactChannels',
      'demo listings must not have contact channels',
    );
  }
  if (list.map((c) => c.kind).toSet().length != list.length) {
    throw ArgumentError.value(
      channels,
      'contactChannels',
      'must have at most one channel per kind',
    );
  }
  return list;
}
