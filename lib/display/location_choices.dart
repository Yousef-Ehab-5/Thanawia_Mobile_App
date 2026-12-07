import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/location_choices.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/models/area.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/display/display_providers.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

/// What the location picker shows when [current] is the area in use. Every
/// picker in the app (sign-up, onboarding and Study preferences, Home, the
/// Explore filter) is built from this, so they offer the same places.
final locationViewProvider = Provider.autoDispose.family<LocationView, AreaId?>(
  (ref, current) {
    final catalog = ref.watch(studyCatalogProvider);
    final l10n = ref.watch(appLocalizationsProvider);
    final places = locationPlaces(catalog.selectableAreas(current), l10n);
    var status = LocationListStatus.ready;
    if (ref.watch(dynamicAreasProvider)) {
      final live = ref.watch(liveAreasProvider);
      if (live.hasError) {
        final error = live.error;
        status = places.isNotEmpty
            ? LocationListStatus.savedCopy
            : error is AreasUnavailable && error.failure is OfflineFailure
            ? LocationListStatus.offline
            : LocationListStatus.failed;
      } else if (!live.hasValue && places.isEmpty) {
        status = LocationListStatus.loading;
      }
    }
    return LocationView(places: places, status: status);
  },
);

/// The areas as picker values, in their given order. An area that is no longer
/// offered (only ever the one already in use) is marked.
List<LocationPlace> locationPlaces(List<Area> areas, AppLocalizations l10n) => [
  for (final a in areas)
    LocationPlace(
      key: a.id.value,
      name: a.name,
      nameAr: a.nameAr,
      groupKey: a.governorateId ?? a.governorate,
      groupName: a.governorate,
      groupNameAr: a.governorateAr,
      groupOrder: a.governorateOrder,
      note: a.active ? null : l10n.areaNoLongerOffered,
    ),
];

/// The picker's words. [allAreas] adds the "All areas" choice (a filter);
/// [offerSavedArea] adds the way back to the saved area (browsing on Home).
LocationPickerLabels locationPickerLabels(
  AppLocalizations l10n, {
  bool allAreas = false,
  bool offerSavedArea = false,
}) => LocationPickerLabels(
  searchHint: l10n.searchAreasHint,
  clearSearch: l10n.clearSearch,
  noMatch: l10n.noAreaMatches,
  governorates: l10n.locationGovernorates,
  areas: l10n.locationAreas,
  back: l10n.locationAllGovernorates,
  selected: l10n.locationSelected,
  areaCount: l10n.locationAreaCount,
  loading: l10n.locationLoading,
  emptyTitle: l10n.locationEmptyTitle,
  emptyMessage: l10n.locationEmptyBody,
  offlineTitle: l10n.offlineTitle,
  offlineMessage: l10n.areasUnavailable,
  failedTitle: l10n.errorTitle,
  failedMessage: l10n.areasUnavailable,
  savedCopy: l10n.locationSavedCopy,
  retry: l10n.tryAgain,
  savedArea: offerSavedArea ? l10n.locationSavedArea : null,
  allAreas: allAreas ? l10n.allAreas : null,
);
