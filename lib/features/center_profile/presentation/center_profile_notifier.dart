import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/booking/staff_repository.dart'
    show dataRevisionProvider;
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/listings/listings_repository.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/display/center_profile_data.dart';
import 'package:thanawia/display/contact_sheet.dart';
import 'package:thanawia/display/directions.dart';
import 'package:thanawia/display/display_providers.dart';
import 'package:thanawia/display/launch_outcome.dart';
import 'package:thanawia/display/teacher_profile_data.dart' show ActionState;

/// How many teachers the profile shows before "See all ({n})" (S08 C-1).
const int centerTeachersCollapsed = 2;

/// How many class cards "Available classes" shows before "See all ({n})".
const int centerClassesCollapsed = 3;

/// What the screen that opened the profile asked for (S08 §6): the center, and
/// optionally the branch to open on.
final class CenterProfileRequest with ValueEquality {
  const CenterProfileRequest(this.centerId, [this.branchId]);

  final CenterId centerId;
  final BranchId? branchId;

  @override
  List<Object?> get props => [centerId, branchId];
}

/// The states of the page (S08 §7).
sealed class CenterProfileState {
  const CenterProfileState();
}

/// First load: skeletons, back and the title.
final class CenterProfileLoading extends CenterProfileState {
  const CenterProfileLoading();

  @override
  bool operator ==(Object other) => other is CenterProfileLoading;

  @override
  int get hashCode => (CenterProfileLoading).hashCode;
}

/// The request failed. Nothing is saved on the device, so offline always means
/// "nothing saved": the page never claims saved details.
final class CenterProfileFailed extends CenterProfileState {
  const CenterProfileFailed(this.failure);

  final Failure failure;

  bool get isOffline => failure is OfflineFailure;

  @override
  bool operator ==(Object other) =>
      other is CenterProfileFailed && other.failure == failure;

  @override
  int get hashCode => Object.hash(CenterProfileFailed, failure);
}

/// The center is not listed (any more), or has no published branch left.
final class CenterNotListed extends CenterProfileState {
  const CenterNotListed();

  @override
  bool operator ==(Object other) => other is CenterNotListed;

  @override
  int get hashCode => (CenterNotListed).hashCode;
}

/// Loaded: everything is display-ready in [data]. [teachersExpanded] and
/// [classesExpanded] are the "See all" states of the Teachers and Available
/// classes lists; both collapse again when the branch changes.
final class CenterProfileLoaded extends CenterProfileState {
  const CenterProfileLoaded(
    this.data, {
    this.teachersExpanded = false,
    this.classesExpanded = false,
  });

  final CenterProfileData data;
  final bool teachersExpanded;
  final bool classesExpanded;

  @override
  bool operator ==(Object other) =>
      other is CenterProfileLoaded &&
      other.data == data &&
      other.teachersExpanded == teachersExpanded &&
      other.classesExpanded == classesExpanded;

  @override
  int get hashCode =>
      Object.hash(CenterProfileLoaded, data, teachersExpanded, classesExpanded);
}

/// The center profile's ViewModel (ADR-001, S08 §10): loads the profile from
/// `ListingsRepository.centerProfile`, opens it on the right branch, and
/// rebuilds everything that depends on the branch in one step when the student
/// chooses another (FR-1). It never formats anything itself.
///
/// A requested branch that is not published is never replaced by another (C-5):
/// the profile shows the notice and nothing branch-specific until the student
/// chooses.
final centerProfileProvider = NotifierProvider.autoDispose
    .family<CenterProfileNotifier, CenterProfileState, CenterProfileRequest>(
      CenterProfileNotifier.new,
    );

class CenterProfileNotifier extends Notifier<CenterProfileState> {
  CenterProfileNotifier(this.request);

  final CenterProfileRequest request;

  /// The repository's profile, kept so that a branch change can rebuild from
  /// it without asking again.
  CenterProfile? _profile;
  int _generation = 0;

  /// A contact launch is starting: a second tap is ignored.
  bool _launching = false;

  @override
  CenterProfileState build() {
    scheduleMicrotask(_load);
    return const CenterProfileLoading();
  }

  bool _current(int generation) => ref.mounted && generation == _generation;

  Future<StudentPreferences> _preferences() async {
    try {
      return discoveryPreferences(
        await ref.read(studentPreferencesProvider.future),
        ref.read(browsingAreaProvider),
      );
    } on Object {
      return const StudentPreferences();
    }
  }

  /// The built profile, or `null` when no branch is published.
  CenterProfileData? _build(
    CenterProfile profile,
    StudentPreferences preferences, {
    BranchId? requested,
  }) => buildCenterProfile(
    profile,
    formatters: ref.read(displayFormattersProvider),
    l10n: ref.read(appLocalizationsProvider),
    requested: requested,
    areaId: preferences.areaId,
  );

  Future<void> _load() async {
    final generation = ++_generation;
    final result = await ref
        .read(listingsRepositoryProvider)
        .centerProfile(request.centerId);
    final preferences = await _preferences();
    if (!_current(generation)) return;
    switch (result) {
      case Ok(:final value):
        _profile = value;
        final data = _build(value, preferences, requested: request.branchId);
        state = data == null
            ? const CenterNotListed()
            : CenterProfileLoaded(data);
      case Err(failure: NotFoundFailure()):
        state = const CenterNotListed();
      case Err(:final failure):
        state = CenterProfileFailed(failure);
    }
  }

  /// Chooses another branch (S08 §4.4). The area, address, teachers, prices,
  /// schedule, verification date and actions are all rebuilt from that one
  /// branch, and the teacher list collapses again. Returns what is now shown,
  /// so the View can announce it.
  SelectedBranchData? selectBranch(BranchId branchId) {
    final current = state;
    final profile = _profile;
    if (current is! CenterProfileLoaded || profile == null) return null;
    if (current.data.selected?.branchId == branchId) return null;
    final selected = selectBranchData(
      profile,
      branchId,
      ref.read(displayFormattersProvider),
      ref.read(appLocalizationsProvider),
    );
    if (selected == null) return null;
    state = CenterProfileLoaded(current.data.withSelected(selected));
    return selected;
  }

  /// "See all ({n})" and "Show fewer": expands or collapses the teacher list in
  /// place (C-1).
  void toggleTeachers() {
    final current = state;
    if (current is! CenterProfileLoaded) return;
    final teachers = current.data.selected?.teachers.length ?? 0;
    if (teachers <= centerTeachersCollapsed) return;
    state = CenterProfileLoaded(
      current.data,
      teachersExpanded: !current.teachersExpanded,
      classesExpanded: current.classesExpanded,
    );
  }

  /// "See all ({n})" and "Show fewer" of Available classes: expands or collapses
  /// the list in place (F8 §4.1).
  void toggleClasses() {
    final current = state;
    if (current is! CenterProfileLoaded) return;
    final classes = current.data.selected?.classes.length ?? 0;
    if (classes <= centerClassesCollapsed) return;
    state = CenterProfileLoaded(
      current.data,
      teachersExpanded: current.teachersExpanded,
      classesExpanded: !current.classesExpanded,
    );
  }

  /// Hands the channel the student chose in the contact sheet to the phone's
  /// own application (S07 §4.9, addendum §2). Returns what happened so the View
  /// can show the failure message; it never throws.
  ///
  /// Nothing is attempted (and [LaunchOutcome.ignored] is returned) when
  /// the Contact action is not enabled, when [option] is not one of the shown
  /// verified channels, or while another launch is still starting: a demo
  /// listing can never reach the launcher, whatever calls this.
  Future<LaunchOutcome> openContact(ContactOptionData option) async {
    final current = state;
    if (_launching || current is! CenterProfileLoaded) {
      return LaunchOutcome.ignored;
    }
    final actions = current.data.actions;
    _launching = true;
    try {
      return await launchContactOption(
        launcher: ref.read(externalLauncherProvider),
        enabled: actions.contact == ActionState.enabled,
        sheet: actions.contactSheet,
        option: option,
      );
    } finally {
      _launching = false;
    }
  }

  /// Asks the phone's maps application for directions to [destination], the
  /// branch's verified address the screen offered (S07 §4.9, addendum §3).
  /// Returns what happened so the View can show the failure message; it never
  /// throws.
  ///
  /// Nothing is attempted (and [LaunchOutcome.ignored] is returned) when the
  /// Directions action is not enabled, when [destination] is not the offered
  /// one, or while another launch is still starting: a demo listing has no
  /// destination, so it can never reach the launcher.
  Future<LaunchOutcome> openDirections(String destination) async {
    final current = state;
    if (_launching || current is! CenterProfileLoaded) {
      return LaunchOutcome.ignored;
    }
    final actions = current.data.actions;
    _launching = true;
    try {
      return await launchDirections(
        launcher: ref.read(externalLauncherProvider),
        enabled: actions.directions == ActionState.enabled,
        offered: actions.directionsDestination,
        destination: destination,
      );
    } finally {
      _launching = false;
    }
  }

  /// "Try again" on the full-page error.
  Future<void> retry() {
    state = const CenterProfileLoading();
    return _load();
  }

  /// Pull to refresh (S08 §6). The page stays as it is while the profile is
  /// asked for again, on the branch the student is looking at. If no branch is
  /// selected because the requested one is not published, ask for that one
  /// again: never fall back to another. Returns `false` if it failed, so the
  /// View can say "Couldn't refresh. Showing earlier results."
  Future<bool> refresh() async {
    final generation = _generation;
    final current = state;
    final shown = current is CenterProfileLoaded
        ? (current.data.selected?.branchId ?? request.branchId)
        : request.branchId;
    final expanded = current is CenterProfileLoaded && current.teachersExpanded;
    final classesExpanded =
        current is CenterProfileLoaded && current.classesExpanded;
    // Start both reads before any wait (the notifier may be disposed while the
    // database answers), and reload the registration card and classes too.
    final profile = ref
        .read(listingsRepositoryProvider)
        .centerProfile(request.centerId);
    final preferencesRead = _preferences();
    ref.read(dataRevisionProvider.notifier).changed();
    final result = await profile;
    final preferences = await preferencesRead;
    if (!_current(generation)) return true;
    switch (result) {
      case Ok(:final value):
        _profile = value;
        final data = _build(value, preferences, requested: shown);
        state = data == null
            ? const CenterNotListed()
            : CenterProfileLoaded(
                data,
                teachersExpanded: expanded,
                classesExpanded: classesExpanded,
              );
        return true;
      case Err(failure: NotFoundFailure()):
        state = const CenterNotListed();
        return true;
      case Err():
        return false;
    }
  }
}
