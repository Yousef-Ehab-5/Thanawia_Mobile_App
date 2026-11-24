import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/data/demo/demo_booking_world.dart';

/// The demo registration, booking and Schedule simulation (plan §10).
///
/// It exists **only in debug and demo builds**: `bootstrap.dart` overrides it in
/// the demo branch, which release builds leave out entirely (DS-9), and the
/// Demo controls read it through this provider. In any other context it throws,
/// so nothing can use it by accident. The three repository providers are
/// overridden with Demo implementations over this same world.
final demoBookingWorldProvider = Provider<DemoBookingWorld>(
  (ref) => throw UnimplementedError(
    'demoBookingWorldProvider is available only in demo builds; override it '
    'in bootstrap.dart or in the test.',
  ),
);
