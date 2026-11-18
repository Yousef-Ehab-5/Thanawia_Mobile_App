import 'package:thanawia/core/collection_equality.dart';
import 'package:thanawia/core/result.dart';

/// The state of one section of a screen (S04 §9): each section loads, and can
/// be empty or fail, on its own, so one failed section never blanks a page.
///
/// States have value equality (lists are compared element by element), so a
/// ViewModel only notifies when a section really changed.
sealed class SectionState<T> {
  const SectionState();

  /// Builds a state from a repository result. [isEmpty] decides when a
  /// successful value counts as empty; by default an empty list does.
  static SectionState<T> fromResult<T>(
    Result<T> result, {
    bool Function(T value)? isEmpty,
  }) {
    switch (result) {
      case Ok(:final value):
        final empty = isEmpty != null
            ? isEmpty(value)
            : (value is Iterable && value.isEmpty);
        return empty ? SectionEmpty<T>() : SectionData<T>(value);
      case Err(:final failure):
        return SectionError<T>(failure);
    }
  }
}

/// First load, nothing to show yet: skeletons.
final class SectionLoading<T> extends SectionState<T> {
  const SectionLoading();

  @override
  bool operator ==(Object other) => other is SectionLoading<T>;

  @override
  int get hashCode => (SectionLoading<T>).hashCode;
}

/// Loaded, but there is nothing to list.
final class SectionEmpty<T> extends SectionState<T> {
  const SectionEmpty();

  @override
  bool operator ==(Object other) => other is SectionEmpty<T>;

  @override
  int get hashCode => (SectionEmpty<T>).hashCode;
}

/// The request failed. [failure] tells offline from other errors.
final class SectionError<T> extends SectionState<T> {
  const SectionError(this.failure);

  final Failure failure;

  /// True when the device has no connection and nothing is saved.
  bool get isOffline => failure is OfflineFailure;

  @override
  bool operator ==(Object other) =>
      other is SectionError<T> && other.failure == failure;

  @override
  int get hashCode => Object.hash(SectionError<T>, failure);
}

/// Loaded with content to show.
final class SectionData<T> extends SectionState<T> {
  const SectionData(this.value);

  final T value;

  @override
  bool operator ==(Object other) {
    if (other is! SectionData<T>) return false;
    final a = value;
    final b = other.value;
    if (a is List && b is List) return listsEqual<Object?>(a, b);
    return a == b;
  }

  @override
  int get hashCode {
    final v = value;
    return Object.hash(SectionData<T>, v is List ? Object.hashAll(v) : v);
  }
}

/// Whether a screen shows live results or results saved on the device
/// (S04 §6.7). Demo builds are always [online]. Nothing is saved on the device
/// yet, so [offlineWithCache] cannot happen until caching exists; screens must
/// not claim saved results before then.
enum OfflineStatus { online, offlineWithCache, offlineNoCache }
