import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_listings_repository.dart';
import 'package:thanawia/data/demo/demo_profile_repository.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/features/home/presentation/home_notifier.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/app_harness.dart';
import '../../helpers/mutable_areas_listings.dart';
import '../../helpers/screen_size.dart';

// First start with no copy of the areas on the device: the list of areas
// arrives from the database after Home first draws. Home must then name the
// student's area (found with a screenshot: it kept saying "Choose area").

void main() {
  setUpAll(loadBrandFonts);

  testWidgets('Home names the student\'s area once the areas arrive', (
    tester,
  ) async {
    setPhoneScreen(tester, widthDp: 393, heightDp: 852);
    final clock = FixedClock(DateTime.utc(2026, 11, 17, 12));
    final listings = MutableAreasListings(
      DemoListingsRepository(clock: clock, data: approvedDemoData()),
      bundledStudyCatalog.areas,
    )..holdAreas = Completer<void>();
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
    // Nothing known about the areas yet: no label, but not an error either.
    expect(container.read(homeNotifierProvider).areaLabel, isNull);

    listings.holdAreas!.complete();
    await tester.pumpAndSettle();
    expect(container.read(homeNotifierProvider).areaLabel, 'Shoubra, Cairo');
  });
}
