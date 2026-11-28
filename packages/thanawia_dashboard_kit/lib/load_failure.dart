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
