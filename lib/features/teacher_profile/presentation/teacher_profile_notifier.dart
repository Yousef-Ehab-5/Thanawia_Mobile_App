import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/listings/class_booking_states.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/listings/listings_repository.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/display/contact_sheet.dart';
import 'package:thanawia/display/directions.dart';
import 'package:thanawia/display/display_providers.dart';
import 'package:thanawia/display/launch_outcome.dart';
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
/// `ListingsRepository.teacherProfile` and the server's class booking states,
/// and rebuilds the venues when the student filters the classes. It never
/// formats anything itself: the display builder in `display/` does.
final teacherProfileProvider = NotifierProvider.autoDispose
    .family<TeacherProfileNotifier, TeacherProfileState, TeacherProfileRequest>(
      TeacherProfileNotifier.new,
    );

class TeacherProfileNotifier extends Notifier<TeacherProfileState> {
  TeacherProfileNotifier(this.request);

  final TeacherProfileRequest request;

  /// The repository's profile, kept so that a filter change can rebuild from
  /// it without asking again.
  TeacherProfile? _profile;
  Map<OfferingId, ClassBookingState> _bookingStates = const {};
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
    StudentPreferences preferences,
  ) => buildTeacherProfile(
    profile,
    formatters: ref.read(displayFormattersProvider),
    l10n: ref.read(appLocalizationsProvider),
    requested: request.location,
    areaId: preferences.areaId,
    classes: _classes(preferences),
    tab: _tab,
    bookingStates: _bookingStates,
  );

  /// Unknown when it cannot be read: the profile does not depend on it.
  Future<Map<OfferingId, ClassBookingState>> _states() async {
    try {
      return await ref.read(classBookingStatesProvider)(request.teacherId);
    } on Object {
      return const {};
    }
  }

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
    final states = result is Ok ? await _states() : _bookingStates;
    if (!_current(generation)) return;
    _lastPreferences = preferences;
    _bookingStates = states;
    switch (result) {
      case Ok(:final value):
        _profile = value;
        state = ProfileLoaded(_build(value, preferences));
      case Err(failure: NotFoundFailure()):
        state = const ProfileNotListed();
      case Err(:final failure):
        state = ProfileFailed(failure);
    }
  }

  /// Shows another kind of class: the venues, schedules, prices and actions
  /// are rebuilt from those classes only.
  void selectTab(ClassTab tab) {
    final profile = _profile;
    if (state is! ProfileLoaded || profile == null || tab == _tab) return;
    _tab = tab;
    state = ProfileLoaded(_build(profile, _lastPreferences));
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

  /// The actions on the page: the sticky bar's, and each venue's own.
  List<ProfileActions> _offered(TeacherProfileData data) => [
    data.actions,
    if (data.actionsPerVenue)
      for (final venue in data.venues) venue.actions,
  ];

  /// Hands the channel the student chose in the contact sheet to the phone's
  /// own application (S07 §4.9, addendum §2). Returns what happened so the View
  /// can show the failure message; it never throws.
  ///
  /// Nothing is attempted (and [LaunchOutcome.ignored] is returned) when no
  /// enabled Contact action on the page shows [option], or while another launch
  /// is still starting: a demo listing can never reach the launcher, whatever
  /// calls this.
  Future<LaunchOutcome> openContact(ContactOptionData option) async {
    final current = state;
    if (_launching || current is! ProfileLoaded) {
      return LaunchOutcome.ignored;
    }
    final actions = _offered(current.data)
        .where(
          (a) =>
              a.contact == ActionState.enabled &&
              (a.contactSheet?.options.contains(option) ?? false),
        )
        .firstOrNull;
    if (actions == null) return LaunchOutcome.ignored;
    _launching = true;
    try {
      return await launchContactOption(
        launcher: ref.read(externalLauncherProvider),
        enabled: true,
        sheet: actions.contactSheet,
        option: option,
      );
    } finally {
      _launching = false;
    }
  }

  /// Asks the phone's maps application for directions to [destination], a
  /// branch's verified address the screen offered (S07 §4.9, addendum §3).
  /// Returns what happened so the View can show the failure message; it never
  /// throws.
  ///
  /// Nothing is attempted (and [LaunchOutcome.ignored] is returned) when no
  /// enabled Directions action on the page offers [destination], or while
  /// another launch is still starting: a demo listing has no destination, so it
  /// can never reach the launcher.
  Future<LaunchOutcome> openDirections(String destination) async {
    final current = state;
    if (_launching || current is! ProfileLoaded) {
      return LaunchOutcome.ignored;
    }
    final offered = _offered(current.data).any(
      (a) =>
          a.directions == ActionState.enabled &&
          a.directionsDestination == destination,
    );
    if (!offered) return LaunchOutcome.ignored;
    _launching = true;
    try {
      return await launchDirections(
        launcher: ref.read(externalLauncherProvider),
        enabled: true,
        offered: destination,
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
  /// asked for again, with the same filter. Returns `false` if it failed, so
  /// the View can say "Couldn't refresh. Showing earlier results."
  Future<bool> refresh() async {
    final generation = _generation;
    final result = await ref
        .read(listingsRepositoryProvider)
        .teacherProfile(request.teacherId);
    final preferences = await _preferences();
    final states = result is Ok ? await _states() : _bookingStates;
    if (!_current(generation)) return true;
    _lastPreferences = preferences;
    _bookingStates = states;
    switch (result) {
      case Ok(:final value):
        _profile = value;
        state = ProfileLoaded(_build(value, preferences));
        return true;
      case Err(failure: NotFoundFailure()):
        state = const ProfileNotListed();
        return true;
      case Err():
        return false;
    }
  }
}
