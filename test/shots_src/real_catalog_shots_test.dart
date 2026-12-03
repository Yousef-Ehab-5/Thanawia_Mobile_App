import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
import 'package:thanawia/features/account/presentation/profile_screen.dart';
import 'package:thanawia/features/home/presentation/home_screen.dart';

import '../helpers/app_fonts.dart';
import '../helpers/app_harness.dart';
import '../helpers/screen_size.dart';

// Screenshots of the student app with many areas, for the milestone report. They
// only run with THANAWIA_SHOTS set and write to test/shots_src/out/ (ignored by
// Git). They draw the real widgets over the demo repositories, not a hosted
// project.
//
//   THANAWIA_SHOTS=1 flutter test test/shots_src/real_catalog_shots_test.dart --update-goldens

final String? _shots = Platform.environment['THANAWIA_SHOTS'];

Future<void> _icons() async {
  final icons = FontLoader('MaterialIcons')
    ..addFont(
      Future.value(
        ByteData.sublistView(
          File(
            'C:/Developement/flutter/bin/cache/artifacts/material_fonts/'
            'materialicons-regular.otf',
          ).readAsBytesSync(),
        ),
      ),
    );
  await icons.load();
}

/// Segoe UI stands in for Inter where Arabic must be readable in the picture.
Future<void> _arabicCapableFont() async {
  final text = FontLoader('Inter');
  for (final f in ['segoeui', 'seguisb', 'segoeuib']) {
    text.addFont(
      Future.value(
        ByteData.sublistView(File('C:/Windows/Fonts/$f.ttf').readAsBytesSync()),
      ),
    );
  }
  await text.load();
}

List<Area> _areas() {
  const rows = [
    ('dokki', 'Dokki', 'Giza', 'الدقي', 'الجيزة'),
    ('maadi', 'Maadi', 'Cairo', 'المعادي', 'القاهرة'),
    ('nasr-city', 'Nasr City', 'Cairo', 'مدينة نصر', 'القاهرة'),
    ('heliopolis', 'Heliopolis', 'Cairo', 'مصر الجديدة', 'القاهرة'),
    ('haram', 'Haram', 'Giza', 'الهرم', 'الجيزة'),
    ('faisal', 'Faisal', 'Giza', 'فيصل', 'الجيزة'),
    ('zamalek', 'Zamalek', 'Cairo', 'الزمالك', 'القاهرة'),
    ('new-cairo', 'New Cairo', 'Cairo', 'القاهرة الجديدة', 'القاهرة'),
  ];
  return [
    ...bundledStudyCatalog.areas,
    for (var i = 0; i < rows.length; i++)
      Area(
        id: AreaId(rows[i].$1),
        name: rows[i].$2,
        nameAr: rows[i].$4,
        governorate: rows[i].$3,
        governorateAr: rows[i].$5,
        sortOrder: 10 + i,
      ),
  ];
}

Future<ProviderContainer> _start(WidgetTester tester) async {
  await tester.runAsync(_icons);
  setPhoneScreen(tester, widthDp: 393, heightDp: 852);
  final clock = FixedClock(DateTime.utc(2026, 11, 17, 12));
  final data = approvedDemoData();
  return startThanawia(
    tester,
    overrides: [
      ...demoOverrides(
        listings: DemoListingsRepository(
          clock: clock,
          data: data.copyWith(areas: _areas()),
        ),
        profile: DemoProfileRepository(
          initial: const StudentPreferences(
            areaId: DemoIds.shoubra,
            gradeId: DemoIds.secondary3,
          ),
        ),
        clock: clock,
        demoContent: false,
      ),
      dynamicAreasProvider.overrideWithValue(true),
      areasRefreshProvider.overrideWithValue(null),
    ],
  );
}

Future<void> _shot(WidgetTester tester, String name) => expectLater(
  find.byType(MaterialApp).first,
  matchesGoldenFile('out/$name.png'),
);

void main() {
  setUpAll(loadInterFont);

  testWidgets('Home: the area picker with search', (tester) async {
    await _start(tester);
    await tester.tap(find.byType(HomeScreen));
    await tester.pumpAndSettle();
    await _shot(tester, 'student_home');
    final areaPill = find.textContaining('Shoubra').first;
    await tester.tap(areaPill);
    await tester.pumpAndSettle();
    await _shot(tester, 'student_area_picker');
  }, skip: _shots == null);

  testWidgets('Explore: the area filter becomes a searchable choice', (
    tester,
  ) async {
    await _start(tester);
    await tester.tap(find.bySemanticsLabel('Explore, tab, 2 of 4'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(AppFilterButton));
    await tester.pumpAndSettle();
    await _shot(tester, 'student_explore_filters');
    await tester.runAsync(_arabicCapableFont);
    await tester.tap(find.byType(AppSelectorField));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'الدقي');
    await tester.pumpAndSettle();
    await _shot(tester, 'student_explore_area_search_arabic');
  }, skip: _shots == null);

  testWidgets(
    'Profile in the real catalog: no prototype tools, no demo label',
    (tester) async {
      await _start(tester);
      await tester.tap(find.bySemanticsLabel('Profile, tab, 4 of 4'));
      await tester.pumpAndSettle();
      expect(find.byType(ProfileScreen), findsOneWidget);
      await _shot(tester, 'student_profile');
    },
    skip: _shots == null,
  );
}
