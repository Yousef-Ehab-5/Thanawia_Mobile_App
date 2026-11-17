import 'package:thanawia/data/models/verification.dart';

/// How a student can reach a teacher, center or branch (PRD F9).
enum ContactChannelKind { call, whatsApp }

/// One verified way to contact a listing.
///
/// Only verified channels exist in the model (PRD FR-6), so an unverified phone
/// number can never be shown.
///
/// **Demo records** use [ContactChannel.demo]: it records that a channel kind
/// exists (so demo screens lay out like production, with the action disabled)
/// but carries **no phone number** (design system §9, DS-1…DS-9). Teachers,
/// centers and branches reject demo channels on real listings and real channels
/// on demo listings.
final class ContactChannel {
  /// A real, verified channel. [phoneNumber] is in international format,
  /// e.g. "+20…" (a plus sign and 8–15 digits).
  ContactChannel({
    required this.kind,
    required String this.phoneNumber,
    required Verification this.verification,
  }) {
    if (!_internationalNumber.hasMatch(phoneNumber!)) {
      throw ArgumentError.value(
        phoneNumber,
        'phoneNumber',
        'must be in international format, e.g. +20…',
      );
    }
  }

  /// A demo channel: no phone number and no verification.
  const ContactChannel.demo(this.kind)
    : phoneNumber = null,
      verification = null;

  static final RegExp _internationalNumber = RegExp(r'^\+[1-9]\d{7,14}$');

  final ContactChannelKind kind;

  /// `null` only for demo channels.
  final String? phoneNumber;

  /// `null` only for demo channels.
  final Verification? verification;

  bool get isDemo => phoneNumber == null;

  @override
  bool operator ==(Object other) =>
      other is ContactChannel &&
      other.kind == kind &&
      other.phoneNumber == phoneNumber &&
      other.verification == verification;

  @override
  int get hashCode => Object.hash(kind, phoneNumber, verification);

  @override
  String toString() =>
      isDemo ? 'ContactChannel.demo($kind)' : 'ContactChannel($kind)';
}

/// Validates the channels of a listing: one channel per kind, and demo listings
/// have only demo channels while real listings have only real ones.
List<ContactChannel> requireContactChannels(
  Iterable<ContactChannel> channels, {
  required bool isDemo,
}) {
  final list = List<ContactChannel>.unmodifiable(channels);
  if (list.map((c) => c.kind).toSet().length != list.length) {
    throw ArgumentError.value(
      channels,
      'contactChannels',
      'must have at most one channel per kind',
    );
  }
  for (final channel in list) {
    if (channel.isDemo != isDemo) {
      throw ArgumentError.value(
        channels,
        'contactChannels',
        isDemo
            ? 'demo listings must not contain phone numbers'
            : 'real listings need verified phone numbers',
      );
    }
  }
  return list;
}
