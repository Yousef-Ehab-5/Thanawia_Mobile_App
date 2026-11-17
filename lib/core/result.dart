/// The outcome of an operation that can fail in an expected way, such as a
/// repository call (ADR-001). Repositories return a [Result] instead of throwing
/// across layers; callers handle both cases with a `switch`.
sealed class Result<T> {
  const Result();
}

/// The operation succeeded with [value].
final class Ok<T> extends Result<T> {
  const Ok(this.value);

  final T value;

  @override
  bool operator ==(Object other) => other is Ok<T> && other.value == value;

  @override
  int get hashCode => Object.hash(Ok, value);

  @override
  String toString() => 'Ok($value)';
}

/// The operation failed with [failure].
final class Err<T> extends Result<T> {
  const Err(this.failure);

  final Failure failure;

  @override
  bool operator ==(Object other) => other is Err<T> && other.failure == failure;

  @override
  int get hashCode => Object.hash(Err, failure);

  @override
  String toString() => 'Err($failure)';
}

/// Why an operation failed. Screens map each kind to a state (error, offline,
/// not found); the kinds are closed so every case must be handled.
sealed class Failure {
  const Failure();
}

/// The requested record does not exist or is no longer published.
final class NotFoundFailure extends Failure {
  const NotFoundFailure();

  @override
  bool operator ==(Object other) => other is NotFoundFailure;

  @override
  int get hashCode => (NotFoundFailure).hashCode;

  @override
  String toString() => 'NotFoundFailure()';
}

/// There is no network connection and nothing usable is saved on the device.
final class OfflineFailure extends Failure {
  const OfflineFailure();

  @override
  bool operator ==(Object other) => other is OfflineFailure;

  @override
  int get hashCode => (OfflineFailure).hashCode;

  @override
  String toString() => 'OfflineFailure()';
}

/// Anything else, e.g. a server error. [cause] is kept for logging only and is
/// never shown to the student.
final class UnexpectedFailure extends Failure {
  const UnexpectedFailure([this.cause]);

  final Object? cause;

  @override
  bool operator ==(Object other) =>
      other is UnexpectedFailure && other.cause == cause;

  @override
  int get hashCode => Object.hash(UnexpectedFailure, cause);

  @override
  String toString() => 'UnexpectedFailure($cause)';
}
