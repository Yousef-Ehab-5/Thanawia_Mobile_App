import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/launch/external_launcher.dart';

/// What a [FakeExternalLauncher] was asked to do.
enum FakeLaunch { dial, whatsApp, directions, link }

/// An [ExternalLauncher] that records instead of opening anything, so a test can
/// check exactly what would have been handed to the phone (and, for demo
/// listings, that nothing was).
class FakeExternalLauncher implements ExternalLauncher {
  /// Every request, in order.
  final List<(FakeLaunch, String)> calls = [];

  /// What the next requests return. An [Err] simulates "no application can
  /// handle it" or a platform error.
  Result<void> result = const Ok(null);

  /// While set, requests wait for it (to test a launch that is still starting).
  Future<void>? hold;

  @override
  Future<Result<void>> dial(String phoneNumber) =>
      _record(FakeLaunch.dial, phoneNumber);

  @override
  Future<Result<void>> openWhatsApp(String phoneNumber) =>
      _record(FakeLaunch.whatsApp, phoneNumber);

  @override
  Future<Result<void>> openDirections(String destination) =>
      _record(FakeLaunch.directions, destination);

  @override
  Future<Result<void>> openLink(Uri url) =>
      _record(FakeLaunch.link, url.toString());

  Future<Result<void>> _record(FakeLaunch kind, String number) async {
    calls.add((kind, number));
    await hold;
    return result;
  }
}

/// The fake the test app was started with (`demoOverrides` installs one).
FakeExternalLauncher launcherOf(ProviderContainer container) =>
    container.read(externalLauncherProvider) as FakeExternalLauncher;
