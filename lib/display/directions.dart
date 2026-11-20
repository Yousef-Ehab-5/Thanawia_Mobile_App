import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/launch/external_launcher.dart';
import 'package:thanawia/data/models/branch.dart';
import 'package:thanawia/display/launch_outcome.dart';

/// The destination a branch's Directions button asks the maps application for,
/// or `null` when the branch cannot offer Directions (PRD FR-7, addendum §3).
///
/// It is the branch's **address exactly as recorded**, and only when the branch
/// also has a **verification record** for its own information: an address nobody
/// has verified is never sent to a maps application, and the button is then not
/// offered at all. Nothing is invented, completed or geocoded here, and no
/// coordinates are used until verified ones exist in the data (Phase 7).
String? directionsDestination(Branch branch) {
  final address = branch.address;
  if (address == null || address.trim().isEmpty) return null;
  if (branch.verification == null) return null;
  return address;
}

/// Asks the maps application for directions to [destination], but only if the
/// Directions action is [enabled] and [destination] is the one the screen
/// offered ([offered]). Never throws. Like [launchContactOption], this is the
/// defence in depth behind the disabled button: a demo listing never has a
/// destination, so nothing can be launched for it.
Future<LaunchOutcome> launchDirections({
  required ExternalLauncher launcher,
  required bool enabled,
  required String? offered,
  required String destination,
}) async {
  if (!enabled || offered == null || offered != destination) {
    return LaunchOutcome.ignored;
  }
  return switch (await launcher.openDirections(destination)) {
    Ok() => LaunchOutcome.opened,
    Err() => LaunchOutcome.failed,
  };
}
