import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/listings/listings_repository.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/display/contact_sheet.dart';
import 'package:thanawia/display/directions.dart';
import 'package:thanawia/display/display_providers.dart';
import 'package:thanawia/display/launch_outcome.dart';
import 'package:thanawia/display/selection.dart';
import 'package:thanawia/display/teacher_profile_data.dart';

/// What the screen that opened the profile asked for (S07 §6): the teacher, and
/// optionally the location to open on (a branch or Online).
final class TeacherProfileRequest with ValueEquality {
  const TeacherProfileRequest(this.teacherId, [this.location]);

  final TeacherId teacherId;
  final TeachingLocation? location;

  @override
  List<Object?> get props => [teacherId, location];
}

/// The states of the page (S07 §7).
sealed class TeacherProfileState {
  const TeacherProfileState();
}

/// First load: skeletons, back only.
final class ProfileLoading extends TeacherProfileState {
  const ProfileLoading();

  @override
  bool operator ==(Object other) => other is ProfileLoading;

  @override
  int get hashCode => (ProfileLoading).hashCode;
}

/// The request failed. Nothing is saved on the device, so offline always means
/// "nothing saved" (S07 §7): the page never claims saved details.
final class ProfileFailed extends TeacherProfileState {
  const ProfileFailed(this.failure);

  final Failure failure;

  bool get isOffline => failure is OfflineFailure;

  @override
  bool operator ==(Object other) =>
      other is ProfileFailed && other.failure == failure;

  @override
  int get hashCode => Object.hash(ProfileFailed, failure);
}

/// The teacher is not listed (any more).
final class ProfileNotListed extends TeacherProfileState {
  const ProfileNotListed();

  @override
  bool operator ==(Object other) => other is ProfileNotListed;

  @override
  int get hashCode => (ProfileNotListed).hashCode;
}

/// Loaded: everything is display-ready in [data].
final class ProfileLoaded extends TeacherProfileState {
  const ProfileLoaded(this.data);

  final TeacherProfileData data;

  @override
  bool operator ==(Object other) =>
      other is ProfileLoaded && other.data == data;

  @override
  int get hashCode => Object.hash(ProfileLoaded, data);
}

/// The teacher profile's ViewModel (ADR-001, S07 §10): loads the profile from
/// `ListingsRepository.teacherProfile`, opens it on the right location, and
/// rebuilds everything that depends on the location in one step when the
/// student chooses another (FR-1). It never formats anything itself: the
/// display builder in `display/` does.
final teacherProfileProvider = NotifierProvider.autoDispose
    .family<TeacherProfileNotifier, TeacherProfileState, TeacherProfileRequest>(
      TeacherProfileNotifier.new,
    );

class TeacherProfileNotifier extends Notifier<TeacherProfileState> {
  TeacherProfileNotifier(this.request);

  final TeacherProfileRequest request;

  /// The repository's profile, kept so that a location change can rebuild
  /// from it without asking again.
  TeacherProfile? _profile;
  int _generation = 0;

  /// The classes the student is looking at.
  ClassTab _tab = ClassTab.all;

  /// A contact launch is starting: a second tap is ignored.
  bool _launching = false;

  @override
  TeacherProfileState build() {
    scheduleMicrotask(_load);
    return const ProfileLoading();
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

  TeacherProfileData _build(
    TeacherProfile profile,
    StudentPreferences preferences, {
    TeachingLocation? requested,
  }) => buildTeacherProfile(
    profile,
    formatters: ref.read(displayFormattersProvider),
    l10n: ref.read(appLocalizationsProvider),
    requested: requested,
    areaId: preferences.areaId,
    classes: _classes(preferences),
    tab: _tab,
  );

  /// Names classifications and compares them with the student's studies.
  ClassDescriber _classes(StudentPreferences preferences) => ClassDescriber(
    catalog: ref.read(studyCatalogProvider),
    profile: studyProfileOf(preferences),
  );

  StudentPreferences _lastPreferences = const StudentPreferences();

  Future<void> _load() async {
    final generation = ++_generation;
    final result = await ref
        .read(listingsRepositoryProvider)
        .teacherProfile(request.teacherId);
    final preferences = await _preferences();
    if (!_current(generation)) return;
    _lastPreferences = preferences;
    switch (result) {
      case Ok(:final value):
        _profile = value;
        state = ProfileLoaded(
          _build(value, preferences, requested: request.location),
        );
      case Err(failure: NotFoundFailure()):
        state = const ProfileNotListed();
      case Err(:final failure):
        state = ProfileFailed(failure);
    }
  }

  /// Chooses another teaching location (S07 §4.8). The card, schedule, prices,
  /// verification line and actions are all rebuilt from that one location.
  /// Returns what is now shown, so the View can announce it.
  SelectedLocationData? selectLocation(String locationId) {
    final current = state;
    final profile = _profile;
    if (current is! ProfileLoaded || profile == null) return null;
    if (current.data.selected?.locationId == locationId) return null;
    final selected = selectLocationData(
      classesFor(profile, _tab),
      locationId,
      ref.read(displayFormattersProvider),
      ref.read(appLocalizationsProvider),
      classes: _classes(_lastPreferences),
    );
    if (selected == null) return null;
    state = ProfileLoaded(current.data.withSelected(selected));
    return selected;
  }

  /// Shows another kind of class: the places, schedule, prices and actions are
  /// rebuilt from those classes only. The place being looked at is kept when
  /// it has classes of that kind.
  void selectTab(ClassTab tab) {
    final current = state;
    final profile = _profile;
    if (current is! ProfileLoaded || profile == null || tab == _tab) return;
    _tab = tab;
    final shown = current.data.selected?.locationId;
    final keep = classesFor(
      profile,
      tab,
    ).locations.any((l) => locationIdOf(l.location) == shown);
    state = ProfileLoaded(
      _build(
        profile,
        _lastPreferences,
        requested: keep ? parseLocationQuery(shown) : null,
      ),
    );
  }

  /// Opens an approved external link that the page offers; anything else is
  /// ignored. Returns what happened so the View can say when it failed.
  Future<LaunchOutcome> openLink(ProfileLink link) async {
    final current = state;
    if (_launching || current is! ProfileLoaded) return LaunchOutcome.ignored;
    final data = current.data;
    if (link != data.platform && !data.links.contains(link)) {
      return LaunchOutcome.ignored;
    }
    _launching = true;
    try {
      final result = await ref
          .read(externalLauncherProvider)
          .openLink(link.url);
      return result is Ok ? LaunchOutcome.opened : LaunchOutcome.failed;
    } finally {
      _launching = false;
    }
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
    if (_launching || current is! ProfileLoaded) {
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
    if (_launching || current is! ProfileLoaded) {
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
    state = const ProfileLoading();
    return _load();
  }

  /// Pull to refresh (S07 §6). The page stays as it is while the profile is
  /// asked for again, on the location the student is looking at. Returns
  /// `false` if it failed, so the View can say "Couldn't refresh. Showing
  /// earlier results."
  Future<bool> refresh() async {
    final generation = _generation;
    final current = state;
    // The location being looked at. If none is selected because the one asked
    // for is not listed, ask for it again: never fall back to another one.
    final shown = current is ProfileLoaded && current.data.selected != null
        ? parseLocationQuery(current.data.selected!.locationId)
        : request.location;
    final result = await ref
        .read(listingsRepositoryProvider)
        .teacherProfile(request.teacherId);
    final preferences = await _preferences();
    if (!_current(generation)) return true;
    switch (result) {
      case Ok(:final value):
        _profile = value;
        state = ProfileLoaded(_build(value, preferences, requested: shown));
        return true;
      case Err(failure: NotFoundFailure()):
        state = const ProfileNotListed();
        return true;
      case Err():
        return false;
    }
  }
}
