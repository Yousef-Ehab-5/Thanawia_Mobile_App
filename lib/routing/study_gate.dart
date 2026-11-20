import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/data/profile/study_rules.dart';

/// Whether the student's study details allow the app to open (S03 §3).
enum StudyGate {
  /// The saved details are still being read: nothing of the app is shown yet.
  loading,

  /// First run, or saved details that are incomplete or invalid: onboarding.
  needsOnboarding,

  /// Complete and valid details: the app opens.
  ready,
}

/// The gate the router consults. Derived from the saved details every time they
/// change, so saving in onboarding opens the app and nothing else has to be told.
/// A read failure counts as "needs onboarding": nothing is guessed (S03 §8).
final studyGateProvider = Provider<StudyGate>((ref) {
  final preferences = ref.watch(studentPreferencesProvider);
  return switch (preferences) {
    AsyncLoading() => StudyGate.loading,
    AsyncError() => StudyGate.needsOnboarding,
    AsyncData(:final value) =>
      checkStudy(ref.watch(studyCatalogProvider), value).complete
          ? StudyGate.ready
          : StudyGate.needsOnboarding,
  };
});
