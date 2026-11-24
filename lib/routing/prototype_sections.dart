import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the prototype's registration, booking and books sections are built
/// into the profile pages and Home. The app runs with them; tests of the
/// approved Gate 1 screens (S04, S07, S08) turn them off so those tests keep
/// checking exactly the layouts that were approved.
final prototypeSectionsProvider = Provider<bool>((ref) => true);
