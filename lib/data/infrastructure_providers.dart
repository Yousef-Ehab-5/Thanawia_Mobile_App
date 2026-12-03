import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/app_environment.dart' show CatalogMode;
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/data/launch/external_launcher.dart';

// Placeholder providers for infrastructure created in `bootstrap.dart` (the
// composition root, ADR-001). Each throws until it is overridden there (or in
// a test), so nothing can silently use a default. Later phases add the
// Supabase client and device preferences here.

/// Whether the app runs on fictional demo data. Screens use it to show the
/// "Demo content" caption (design system §9). `false` unless the composition
/// root says otherwise, so production can never show the caption by accident.
final demoDataActiveProvider = Provider<bool>((ref) => false);

/// Whether the application shows the real catalog only (migration 38 hides the
/// fictional records) or the isolated fixtures configuration. Tests and the
/// fictional world run as fixtures; `bootstrap.dart` sets it from the build.
final catalogModeProvider = Provider<CatalogMode>(
  (ref) => CatalogMode.fixtures,
);

/// Whether the study-books feature (browse books by subject) exists in this
/// build. The books are a fictional prototype with no backend table, so a
/// production build turns the feature off entirely: no Home card, no Profile
/// row, no routes, and no books repository (bootstrap does not provide one).
final booksEnabledProvider = Provider<bool>((ref) => true);

/// Where registrations and bookings go: the labelled local simulation, or the
/// database functions (BOOKING_SOURCE=server). Chosen by the composition root.
enum BookingBackend { simulation, database }

/// The simulation unless `bootstrap.dart` connects the database functions.
final bookingBackendProvider = Provider<BookingBackend>(
  (ref) => BookingBackend.simulation,
);

/// The clock used for "today" (e.g. which schedule slots are current).
final clockProvider = Provider<Clock>(
  (ref) => throw UnimplementedError(
    'clockProvider must be overridden in bootstrap.dart or in the test.',
  ),
);

/// Hands a phone number to the dialer or WhatsApp (Contact, S07 §4.9, S08 §4.7).
/// It is infrastructure, not data: `bootstrap.dart` injects the real one in
/// every build (a demo listing's Contact button is disabled, so it is never
/// reached for demo data), and tests inject a fake that records instead of
/// opening anything.
final externalLauncherProvider = Provider<ExternalLauncher>(
  (ref) => throw UnimplementedError(
    'externalLauncherProvider must be overridden in bootstrap.dart or in the '
    'test.',
  ),
);
