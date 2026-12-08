import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/display/display_formatters.dart';

// Which teaching location or branch a profile opens on, and the options its
// selector offers (S07 §4.5, S08 §4.4). Pure functions over read models, so the
// rules are tested without a screen.

/// Reads the `location` query of a teacher-profile link: a branch ID,
/// [RoutePaths.onlineLocation], or `null` when absent.
TeachingLocation? parseLocationQuery(String? value) {
  if (value == null || value.isEmpty) return null;
  if (value == RoutePaths.onlineLocation) return const OnlineLocation();
  if (value.startsWith(_groupPrefix)) {
    final rest = value.substring(_groupPrefix.length);
    final slash = rest.indexOf('/');
    if (slash >= 0 && slash < rest.length - 1) {
      final area = rest.substring(0, slash);
      return PrivateGroupLocation(
        rest.substring(slash + 1),
        area.isEmpty ? null : AreaId(area),
      );
    }
  }
  return BranchLocation(BranchId(value));
}

const String _groupPrefix = 'group:';

/// The `location` query value of a place: what [parseLocationQuery] reads.
String locationIdOf(TeachingLocation location) => switch (location) {
  BranchLocation(:final branchId) => branchId.value,
  PrivateGroupLocation(:final name, :final areaId) =>
    '$_groupPrefix${areaId?.value ?? ''}/$name',
  OnlineLocation() => RoutePaths.onlineLocation,
};

/// The location a teacher profile opens on (S07 §4.5):
/// 1. the one passed in by the screen that opened it;
/// 2. otherwise the first branch inside the student's area;
/// 3. otherwise the first location.
///
/// A location that was **asked for** but is not listed (a removed or unknown
/// branch, or Online when the teacher has no online classes) is **never**
/// replaced by another one, the same rule as the center profile (C-5):
/// [RequestedLocationUnavailable] makes the screen say so and show nothing
/// from another location until the student chooses.
LocationSelection pickLocation(
  List<TeachingLocationDetails> locations, {
  TeachingLocation? requested,
  AreaId? areaId,
}) {
  if (locations.isEmpty) return const NoListedLocations();
  if (requested != null) {
    for (final location in locations) {
      if (location.location == requested) return SelectedLocation(location);
    }
    return const RequestedLocationUnavailable();
  }
  if (areaId != null) {
    for (final location in locations) {
      if (location.area?.id == areaId) return SelectedLocation(location);
    }
  }
  return SelectedLocation(locations.first);
}

/// What the teacher profile opens on (S07 §4.5).
sealed class LocationSelection {
  const LocationSelection();
}

/// A location is selected: show its details.
final class SelectedLocation extends LocationSelection {
  const SelectedLocation(this.details);

  final TeachingLocationDetails details;
}

/// The location asked for is not listed (any more). **No location is selected
/// and none is chosen automatically**: the screen shows the notice and nothing
/// location-specific until the student picks one.
final class RequestedLocationUnavailable extends LocationSelection {
  const RequestedLocationUnavailable();
}

/// The teacher has no listed location at all.
final class NoListedLocations extends LocationSelection {
  const NoListedLocations();
}

/// What a center profile shows for its branch (S08 §4.4).
sealed class BranchSelection {
  const BranchSelection();
}

/// A branch is selected: show its details.
final class SelectedBranch extends BranchSelection {
  const SelectedBranch(this.branch);

  final BranchProfile branch;
}

/// The branch asked for is not listed any more. **No branch is selected and
/// none is chosen automatically** (C-5): the screen shows the generic notice
/// and nothing from another branch until the student chooses.
final class RequestedBranchUnavailable extends BranchSelection {
  const RequestedBranchUnavailable();
}

/// The center has no listed branch: "This center is no longer listed".
final class NoListedBranches extends BranchSelection {
  const NoListedBranches();
}

/// Picks the branch a center profile opens on (S08 §4.4):
/// 1. the one passed in (a teacher's location card, a card, a link);
/// 2. otherwise the branch inside the student's area;
/// 3. otherwise the first branch.
///
/// A requested branch that is not listed is **never** replaced by another
/// (C-5).
BranchSelection pickBranch(
  CenterProfile profile, {
  BranchId? requested,
  AreaId? areaId,
}) {
  if (profile.branches.isEmpty) return const NoListedBranches();
  if (requested != null) {
    for (final branch in profile.branches) {
      if (branch.info.branch.id == requested) return SelectedBranch(branch);
    }
    return const RequestedBranchUnavailable();
  }
  if (areaId != null) {
    for (final branch in profile.branches) {
      if (branch.info.area.id == areaId) return SelectedBranch(branch);
    }
  }
  return SelectedBranch(profile.branches.first);
}

/// One row of the location sheet (S07 §4.8).
final class LocationOption {
  const LocationOption({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.isOnline,
  });

  /// See [locationIdOf].
  final String id;

  /// The center's or private group's name, or "Online".
  final String title;

  /// The branch name, the group's area, or "Classes held online".
  final String subtitle;
  final bool isOnline;
}

/// The location sheet's rows, in the profile's order.
List<LocationOption> locationOptions(
  TeacherProfile profile,
  DisplayFormatters formatters,
) => [
  for (final location in profile.locations)
    switch ((location.location, location.branch)) {
      (_, final BranchInfo branch) => LocationOption(
        id: branch.branch.id.value,
        title: branch.center.name,
        subtitle: formatters.branchLabel(branch),
        isOnline: false,
      ),
      (final PrivateGroupLocation group, _) => LocationOption(
        id: locationIdOf(group),
        title: group.name,
        subtitle: location.area == null
            ? formatters.privateGroupLabel
            : formatters.areaLabel(location.area!),
        isOnline: false,
      ),
      _ => LocationOption(
        id: RoutePaths.onlineLocation,
        title: formatters.onlineLabel,
        subtitle: formatters.onlineSubtitle,
        isOnline: true,
      ),
    },
];

/// One row of the branch sheet (S08 §4.4).
final class BranchOption {
  const BranchOption({
    required this.id,
    required this.name,
    required this.areaLabel,
  });

  final BranchId id;
  final String name;

  /// "Shoubra, Cairo".
  final String areaLabel;
}

/// The branch sheet's rows, in the center's branch order.
List<BranchOption> branchOptions(
  CenterProfile profile,
  DisplayFormatters formatters,
) => [
  for (final branch in profile.branches)
    BranchOption(
      id: branch.info.branch.id,
      name: formatters.branchLabel(branch.info),
      areaLabel: formatters.areaLabel(branch.info.area),
    ),
];
