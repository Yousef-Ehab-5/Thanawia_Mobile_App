import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/teacher_link.dart';

/// What only a student with a **confirmed** booking of a teacher's own class
/// receives (migration 46): where it meets, how to join, and how the teacher
/// asks to be paid. Thanawia processes no payment and records no attendance
/// for these classes.
final class ClassAccess {
  const ClassAccess({
    this.venueAddress,
    this.onlinePlatform,
    this.joinLink,
    this.paymentInstructions,
    this.linkWithheld = false,
  });

  final String? venueAddress;
  final String? onlinePlatform;

  /// Only a safe https address.
  final TeacherLink? joinLink;
  final String? paymentInstructions;

  /// There is a joining link, and it is not given while the class or its
  /// teacher is under review (migration 50).
  final bool linkWithheld;

  bool get isEmpty =>
      !linkWithheld &&
      venueAddress == null &&
      onlinePlatform == null &&
      joinLink == null &&
      paymentInstructions == null;

  /// The server's answer, or null when there is nothing for this booking.
  static ClassAccess? fromAnswer(Map<String, Object?> answer) {
    if (answer['outcome'] != 'access') return null;
    String? text(String key) {
      final value = answer[key];
      return value is String && value.trim().isNotEmpty ? value.trim() : null;
    }

    final url = text('join_url');
    final access = ClassAccess(
      venueAddress: text('venue_address'),
      onlinePlatform: text('online_platform'),
      joinLink: url == null
          ? null
          : TeacherLink.tryParse(TeacherLinkKind.other, url),
      paymentInstructions: text('payment_instructions'),
      linkWithheld: answer['link_withheld'] == true,
    );
    return access.isEmpty ? null : access;
  }
}

/// Reads [ClassAccess]. A failure reads as "nothing to show": the booking page
/// does not depend on it.
typedef ReadClassAccess = Future<ClassAccess?> Function(BookingId bookingId);

/// Nothing by default: the local simulation has no teacher-run classes. The
/// server build overrides it in `bootstrap.dart`.
final classAccessProvider = Provider<ReadClassAccess>(
  (ref) =>
      (_) async => null,
);
