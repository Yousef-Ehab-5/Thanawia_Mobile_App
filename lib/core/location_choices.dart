/// The values the two-level location picker shows: governorates, the areas in
/// them, and the state of the list. All names come from the database (managed
/// in the Admin Dashboard); nothing here knows any place.
library;

/// One area, with the governorate it belongs to.
final class LocationPlace {
  const LocationPlace({
    required this.key,
    required this.name,
    required this.groupKey,
    required this.groupName,
    this.nameAr,
    this.groupNameAr,
    this.groupOrder,
    this.note,
  });

  /// The area's ID, as stored with students and branches.
  final String key;
  final String name;
  final String? nameAr;

  /// The governorate's ID (or its name when the source carries no ID).
  final String groupKey;
  final String groupName;
  final String? groupNameAr;

  /// The governorate's configured position; `null` when unknown.
  final int? groupOrder;

  /// Set for an area that stays selected but is no longer offered.
  final String? note;
}

/// A governorate and its areas, both in the configured order.
final class LocationGroup {
  const LocationGroup({
    required this.key,
    required this.name,
    required this.nameAr,
    required this.places,
  });

  final String key;
  final String name;
  final String? nameAr;
  final List<LocationPlace> places;
}

/// What is known about the list of places.
enum LocationListStatus {
  /// The first read is still running and nothing is saved on the device.
  loading,

  /// The list is what the database says.
  ready,

  /// The read failed; the list is the copy saved on the device.
  savedCopy,

  /// No connection and nothing saved.
  offline,

  /// The read failed for another reason and nothing is saved.
  failed,
}

/// The places and their state. [places] are in the configured area order.
final class LocationView {
  const LocationView({required this.places, required this.status});

  final List<LocationPlace> places;
  final LocationListStatus status;

  /// The governorates that hold at least one of [places], by their configured
  /// order, then by name.
  List<LocationGroup> get groups {
    final byKey = <String, List<LocationPlace>>{};
    for (final place in places) {
      byKey.putIfAbsent(place.groupKey, () => []).add(place);
    }
    final groups = [
      for (final entry in byKey.entries)
        LocationGroup(
          key: entry.key,
          name: entry.value.first.groupName,
          nameAr: entry.value.first.groupNameAr,
          places: entry.value,
        ),
    ];
    const last = 1 << 30;
    int order(LocationGroup g) => g.places.first.groupOrder ?? last;
    groups.sort((a, b) {
      final byOrder = order(a).compareTo(order(b));
      if (byOrder != 0) return byOrder;
      // Without a configured order the areas' own order decides.
      if (order(a) == last) return 0;
      return a.name.compareTo(b.name);
    });
    return groups;
  }
}

/// The picker's words, from the app's localizations.
final class LocationPickerLabels {
  const LocationPickerLabels({
    required this.searchHint,
    required this.clearSearch,
    required this.noMatch,
    required this.governorates,
    required this.areas,
    required this.back,
    required this.selected,
    required this.areaCount,
    required this.loading,
    required this.emptyTitle,
    required this.emptyMessage,
    required this.offlineTitle,
    required this.offlineMessage,
    required this.failedTitle,
    required this.failedMessage,
    required this.savedCopy,
    required this.retry,
    this.savedArea,
    this.allAreas,
  });

  final String searchHint;
  final String clearSearch;
  final String noMatch;

  /// Heading of the governorate list.
  final String governorates;

  /// Heading of the area results while searching.
  final String areas;

  /// "All governorates", the way back from a governorate's areas.
  final String back;

  /// "Selected: Shoubra, Cairo".
  final String Function(String place) selected;

  /// "3 areas".
  final String Function(int count) areaCount;

  final String loading;
  final String emptyTitle;
  final String emptyMessage;
  final String offlineTitle;
  final String offlineMessage;
  final String failedTitle;
  final String failedMessage;
  final String savedCopy;
  final String retry;

  /// "Back to your saved area", shown while another area is being browsed.
  final String Function(String place)? savedArea;

  /// A choice above the governorates meaning no area filter; `null` when the
  /// workflow needs one area.
  final String? allAreas;
}
