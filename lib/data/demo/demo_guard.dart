/// True in release builds. A compile-time constant (the same value as
/// Flutter's `kReleaseMode`), so code guarded by it is removed from builds
/// where it can't run.
const bool isReleaseBuild = bool.fromEnvironment('dart.vm.product');

/// Thrown when demo data would be loaded in a release build (DS-9).
final class DemoDataNotAllowedError extends Error {
  @override
  String toString() =>
      'DemoDataNotAllowedError: demo data can never be used in release builds '
      '(design system DS-9, PRD FR-13).';
}

/// Throws [DemoDataNotAllowedError] in release builds. Every demo data source
/// calls this before loading anything, as a second line of defence behind
/// `bootstrap.dart`, which never selects demo data in release builds.
void ensureDemoDataAllowed({bool releaseBuild = isReleaseBuild}) {
  if (releaseBuild) {
    throw DemoDataNotAllowedError();
  }
}
