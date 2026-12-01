import 'package:thanawia/core/result.dart';

/// A read that failed, carried through an AsyncValue (offline is told apart
/// so the screen can say "You're offline" with Try again).
final class LoadFailure implements Exception {
  const LoadFailure(this.failure);

  final Failure failure;

  bool get offline => failure is OfflineFailure;

  @override
  String toString() => 'LoadFailure($failure)';
}

/// How the dashboards retry a failed read (`ProviderScope.retry`): only when
/// the network failed, at most 3 times (1, 2, 4 seconds). Any other failure
/// shows its error screen with "Try again" at once. Riverpod's default retries
/// every error about ten times, and the page showed loading for some 40
/// seconds before saying anything (found 1 Dec 2026).
Duration? dashboardRetry(int retryCount, Object error) {
  if (error is LoadFailure && error.offline && retryCount < 3) {
    return Duration(seconds: 1 << retryCount);
  }
  return null;
}
