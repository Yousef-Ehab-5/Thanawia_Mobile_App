import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia_admin_dashboard/app.dart';
import 'package:thanawia_admin_dashboard/data/admin_account_repository.dart';
import 'package:thanawia_admin_dashboard/data/admin_repository.dart';
import 'package:thanawia_admin_dashboard/data/onboarding_repository.dart';
import 'package:thanawia_admin_dashboard/features/geography/geography_forms.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_sections.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_dashboard_kit/fonts.dart';
import 'package:thanawia_dashboard_kit/image_picking.dart';

import 'support/fakes.dart';

// Screenshots of the Geography section for the milestone report. They only run
// when THANAWIA_SHOTS is set; a normal test run skips them. They draw the real
// widgets with fixture data, not a hosted project, into test/shots/ (ignored by
// Git; copy them out for the report).
//
//   THANAWIA_SHOTS=1 flutter test test/shots_test.dart --update-goldens

final String? _shots = Platform.environment['THANAWIA_SHOTS'];

/// Real fonts, so the pictures show real text and icons (the test engine
/// otherwise draws every glyph as a box).
Future<void> _loadFonts() async {
  // The brand fonts: Lexend, with Readex Pro for the Arabic names.
  for (final (family, path) in [
    (ThanawiaFonts.latin, 'lexend/Lexend'),
    (ThanawiaFonts.arabic, 'readex_pro/ReadexPro'),
  ]) {
    final loader = FontLoader(family);
    for (final weight in ['Regular', 'Medium', 'SemiBold']) {
      loader.addFont(
        Future.value(
          ByteData.sublistView(
            File(
              '../../packages/thanawia_brand/assets/fonts/$path-$weight.ttf',
            ).readAsBytesSync(),
          ),
        ),
      );
    }
    await loader.load();
  }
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

Future<ProviderContainer> _start(WidgetTester tester, Size size) async {
  await tester.runAsync(_loadFonts);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      clockProvider.overrideWithValue(
        FixedClock(DateTime.utc(2026, 11, 28, 10)),
      ),
      adminAccountRepositoryProvider.overrideWithValue(
        FakeAccounts(id: 'account-1', factor: 'f1', aal2: true),
      ),
      adminRepositoryProvider.overrideWithValue(FakeAdminRepository()),
      imageFilePickerProvider.overrideWithValue(FakePicker()),
      onboardingRepositoryProvider.overrideWithValue(FakeOnboarding()),
      refreshIntervalProvider.overrideWithValue(null),
      attendancePollProvider.overrideWithValue(null),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const AdminDashboardApp(),
    ),
  );
  await tester.pumpAndSettle();
  container.read(adminSectionProvider.notifier).open(AdminSection.geography);
  await tester.pumpAndSettle();
  return container;
}

Future<void> _shot(WidgetTester tester, String name) async {
  await expectLater(
    find.byType(AdminDashboardApp),
    matchesGoldenFile('shots/$name.png'),
  );
}

void main() {
  testWidgets('Geography: governorates and areas', (tester) async {
    await _start(tester, const Size(1280, 900));
    await _shot(tester, 'admin_geography');
  }, skip: _shots == null);

  testWidgets('Geography: adding an area that already exists', (tester) async {
    await _start(tester, const Size(1280, 900));
    await tester.tap(find.text('Add area'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(geoNameFieldKey), 'Dokki');
    await tester.pumpAndSettle();
    await _shot(tester, 'admin_geography_duplicate');
  }, skip: _shots == null);
}
