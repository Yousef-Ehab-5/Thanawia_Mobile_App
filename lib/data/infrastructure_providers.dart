import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/clock.dart';

// Placeholder providers for infrastructure created in `bootstrap.dart` (the
// composition root, ADR-001). Each throws until it is overridden there (or in
// a test), so nothing can silently use a default. Later phases add the
// Supabase client and device preferences here.

/// Whether the app runs on fictional demo data. Screens use it to show the
/// "Demo content" caption (design system §9). `false` unless the composition
/// root says otherwise, so production can never show the caption by accident.
final demoDataActiveProvider = Provider<bool>((ref) => false);

/// The clock used for "today" (e.g. which schedule slots are current).
final clockProvider = Provider<Clock>(
  (ref) => throw UnimplementedError(
    'clockProvider must be overridden in bootstrap.dart or in the test.',
  ),
);
