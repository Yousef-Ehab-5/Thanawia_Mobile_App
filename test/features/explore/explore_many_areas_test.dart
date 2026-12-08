import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_listings_repository.dart';
import 'package:thanawia/data/demo/demo_profile_repository.dart';
import 'package:thanawia/data/models/area.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/design_system/widgets/app_chips.dart';
import 'package:thanawia/design_system/widgets/app_selector.dart';
import 'package:thanawia/features/explore/presentation/explore_notifier.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/app_harness.dart';
import '../../helpers/location_picker.dart';
import '../../helpers/mutable_areas_listings.dart';
import '../../helpers/screen_size.dart';

// Geography is managed data: the Explore filter opens the two-level location
// picker however many areas there are, and new areas reach it without an app
// update.

List<Area> _manyAreas() {
  const extra = [
    ('dokki', 'Dokki', 'Giza', 'الدقي', 'الجيزة'),
    ('maadi', 'Maadi', 'Cairo', 'المعادي', 'القاهرة'),
    ('nasr-city', 'Nasr City', 'Cairo', 'مدينة نصر', 'القاهرة'),
    ('heliopolis', 'Heliopolis', 'Cairo', 'مصر الجديدة', 'القاهرة'),
    ('haram', 'Haram', 'Giza', 'الهرم', 'الجيزة'),
    ('faisal', 'Faisal', 'Giza', 'فيصل', 'الجيزة'),
    ('zamalek', 'Zamalek', 'Cairo', 'الزمالك', 'القاهرة'),
    ('new-cairo', 'New Cairo', 'Cairo', 'القاهرة الجديدة', 'القاهرة'),
    ('old-cairo', 'Old Cairo', 'Cairo', null, null),
  ];
  return [
    ...bundledStudyCatalog.areas,
    for (var i = 0; i < extra.length; i++)
      Area(
        id: AreaId(extra[i].$1),
        name: extra[i].$2,
        nameAr: extra[i].$4,
        governorate: extra[i].$3,
        governorateAr: extra[i].$5,
        sortOrder: 10 + i,
      ),
  ];
}

Future<ProviderContainer> _open(WidgetTester tester, List<Area> areas) async {
  setPhoneScreen(tester, widthDp: 393, heightDp: 1000);
  final clock = FixedClock(DateTime.utc(2026, 11, 17, 12));
  final data = approvedDemoData();
  final List<Override> overrides = [
    ...demoOverrides(
      listings: DemoListingsRepository(
        clock: clock,
        data: data.copyWith(areas: areas),
      ),
      profile: DemoProfileRepository(
        initial: const StudentPreferences(
          areaId: DemoIds.shoubra,
          gradeId: DemoIds.secondary3,
        ),
      ),
      clock: clock,
    ),
    // The areas come from the database (here: the listings above).
    dynamicAreasProvider.overrideWithValue(true),
    areasRefreshProvider.overrideWithValue(null),
  ];
  final container = await startThanawia(tester, overrides: overrides);
  await tester.tap(find.bySemanticsLabel('Explore, tab, 2 of 4'));
  await tester.pumpAndSettle();
  return container;
}

void main() {
  setUpAll(loadBrandFonts);

  testWidgets('a few areas use the same picker, not a row of chips', (
    tester,
  ) async {
    await _open(tester, bundledStudyCatalog.areas);
    await tester.tap(find.byType(AppFilterButton));
    await tester.pumpAndSettle();
    expect(find.byType(AppSelectorField), findsOneWidget);
    expect(find.widgetWithText(AppChoiceChip, 'Shoubra'), findsNothing);
  });

  testWidgets('an Arabic search picks an area for the filter only', (
    tester,
  ) async {
    final container = await _open(tester, _manyAreas());
    await tester.tap(find.byType(AppFilterButton));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppChoiceChip, 'Shoubra'), findsNothing);
    expect(find.byType(AppSelectorField), findsOneWidget);

    await tester.tap(find.byType(AppSelectorField));
    await tester.pumpAndSettle();
    // Arabic finds Dokki (the way people type it, with a different alef).
    await tester.enterText(find.byType(TextField).last, 'الدقى');
    await tester.pumpAndSettle();
    expect(pickerRow('Dokki'), findsOneWidget);
    expect(pickerRow('Maadi'), findsNothing);
    await tester.tap(pickerRow('Dokki'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Show '));
    await tester.pumpAndSettle();
    expect(
      container.read(exploreNotifierProvider).filters.areaId,
      const AreaId('dokki'),
    );
    // A filter is not a change of residence.
    expect(
      (await container.read(studentPreferencesProvider.future)).areaId,
      DemoIds.shoubra,
    );
    expect(container.read(browsingAreaProvider), isNull);
  });

  testWidgets('a new area appears in the filter without a restart', (
    tester,
  ) async {
    setPhoneScreen(tester, widthDp: 393, heightDp: 1000);
    final clock = FixedClock(DateTime.utc(2026, 11, 17, 12));
    final listings = MutableAreasListings(
      DemoListingsRepository(clock: clock),
      bundledStudyCatalog.areas,
    );
    final container = await startThanawia(
      tester,
      overrides: [
        ...demoOverrides(
          listings: listings,
          profile: DemoProfileRepository(
            initial: const StudentPreferences(
              areaId: DemoIds.shoubra,
              gradeId: DemoIds.secondary3,
            ),
          ),
          clock: clock,
        ),
        dynamicAreasProvider.overrideWithValue(true),
        areasRefreshProvider.overrideWithValue(null),
      ],
    );
    await tester.tap(find.bySemanticsLabel('Explore, tab, 2 of 4'));
    await tester.pumpAndSettle();
    expect(
      container.read(exploreNotifierProvider).reference!.areas,
      hasLength(3),
    );

    // An administrator adds areas; the next read of the list brings them.
    listings.current = _manyAreas();
    container.invalidate(liveAreasProvider);
    await container.read(liveAreasProvider.future);
    await tester.pumpAndSettle();
    expect(
      container.read(exploreNotifierProvider).reference!.areas,
      hasLength(12),
    );
  });
}
