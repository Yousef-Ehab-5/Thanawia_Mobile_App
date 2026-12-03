import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/app_environment.dart' show CatalogMode;
import 'package:thanawia/data/infrastructure_providers.dart';

/// The honest sentence each registration and booking screen shows about where
/// its records go (hard rule 2): the labelled local simulation sends nothing;
/// the development database keeps test records for fictional centers only.
/// Shown only while demo data is active; a production build shows none.
final class BookingNotices {
  const BookingNotices._({
    required this.teacherBanner,
    required this.reviewBanner,
    required this.requestedNote,
    required this.registrationBanner,
    required this.registrationCaption,
    required this.registrationSentNote,
    required this.scheduleBanner,
    required this.notificationsBanner,
    required this.staffTitle,
    required this.staffExplainer,
    required this.staffEntrySubtitle,
    required this.profileNote,
    required this.simulatedControls,
  });

  factory BookingNotices.of(
    BookingBackend backend, [
    CatalogMode mode = CatalogMode.fixtures,
  ]) => mode == CatalogMode.real
      ? real
      : switch (backend) {
          BookingBackend.simulation => simulation,
          BookingBackend.database => database,
        };

  /// The real catalog: records are real, so none of the "demo", "test" or
  /// "fictional" sentences apply. Only the notification feed explains itself
  /// (in-app only, no push); everything else shows no notice.
  static const BookingNotices real = BookingNotices._(
    teacherBanner: '',
    reviewBanner: '',
    requestedNote: '',
    registrationBanner: '',
    registrationCaption: '',
    registrationSentNote: '',
    scheduleBanner: '',
    notificationsBanner:
        'In the app only: these follow your registrations and bookings. No '
        'push notification is sent to your phone.',
    staffTitle: 'Center staff',
    staffExplainer: '',
    staffEntrySubtitle: '',
    profileNote: '',
    simulatedControls: false,
  );

  static const BookingNotices simulation = BookingNotices._(
    teacherBanner:
        'Demo: bookings here are simulated. Nothing is sent and no money is '
        'collected.',
    reviewBanner:
        'Demo: this simulates a booking. Nothing is sent and no money is '
        'collected.',
    requestedNote:
        'This is a demo: nothing was sent to a real center and you are not '
        'charged.',
    registrationBanner:
        'Demo: this simulates registration. Nothing is sent to a real center '
        'and no money is collected.',
    registrationCaption: 'Demo: nothing is sent to a real center.',
    registrationSentNote: 'This is a demo: nothing was sent to a real center.',
    scheduleBanner:
        'Demo: bookings, reminders and notifications are simulated. Nothing is '
        'sent to a center or your phone.',
    notificationsBanner:
        'Demo: these are in-app only. No push notification is sent to your '
        'phone.',
    staffTitle: 'Center staff (demo)',
    staffExplainer:
        'This simulates the center side so you can see every status. In the '
        'real app, staff use their own accounts and the student can never see '
        'this screen.',
    staffEntrySubtitle:
        'Confirm or decline registrations and bookings, move the demo clock',
    profileNote:
        'This is a prototype. Teachers, centers, books, prices and seats are '
        'fictional and nothing is sent to anyone.',
    simulatedControls: true,
  );

  static const BookingNotices database = BookingNotices._(
    teacherBanner:
        'Test: bookings go to the development database, for fictional centers '
        'only. No real center receives them and no money is collected.',
    reviewBanner:
        'Test booking on the development database, for a fictional center. No '
        'real center receives it and no money is collected.',
    requestedNote:
        'This is a test record on the development database: no real center '
        'received it and you are not charged.',
    registrationBanner:
        'Test registration on the development database, for a fictional '
        'center. No real center receives it and no money is collected.',
    registrationCaption: 'Test: no real center receives this.',
    registrationSentNote:
        'This is a test record on the development database: no real center '
        'received it.',
    scheduleBanner:
        'Test: these bookings are on the development database, for fictional '
        'centers. Reminders and notifications stay in the app; nothing is sent '
        'to your phone.',
    notificationsBanner:
        'In the app only: these follow your registrations and bookings on the '
        'development database. No push notification is sent to your phone.',
    staffTitle: 'Center staff (test)',
    staffExplainer:
        'You are a test operator of the fictional demo centers on the '
        'development database. Every decision goes through the same server '
        'checks a center\'s staff will use. Real centers stay closed.',
    staffEntrySubtitle:
        'Confirm or decline registrations and bookings for the fictional '
        'centers',
    profileNote:
        'This is a prototype. Teachers, centers, books, prices and seats are '
        'fictional. Registrations and bookings are test records on the '
        'development database; no real center receives them.',
    simulatedControls: false,
  );

  final String teacherBanner;
  final String reviewBanner;
  final String requestedNote;
  final String registrationBanner;
  final String registrationCaption;
  final String registrationSentNote;
  final String scheduleBanner;
  final String notificationsBanner;
  final String staffTitle;
  final String staffExplainer;
  final String staffEntrySubtitle;
  final String profileNote;

  /// The demo clock, data reset, fee and seat-quota controls exist only in
  /// the simulation; on the database those belong to the center's portal.
  final bool simulatedControls;
}

final bookingNoticesProvider = Provider<BookingNotices>(
  (ref) => BookingNotices.of(
    ref.watch(bookingBackendProvider),
    ref.watch(catalogModeProvider),
  ),
);
