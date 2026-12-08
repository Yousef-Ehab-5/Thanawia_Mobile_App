import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/catalog/catalog_rows.dart';
import 'package:thanawia/data/demo/demo_profile_repository.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/routing/app_router.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/fake_external_launcher.dart';
import '../../helpers/independent_fixtures.dart';
import '../../helpers/screen_size.dart';

Future<ProviderContainer> _open(
  WidgetTester tester,
  CatalogRows rows, {
  double width = 393,
  double textScale = 1,
}) async {
  // Tall enough that the whole page is built: these tests check content.
  setPhoneScreen(tester, widthDp: width, heightDp: 2600, textScale: textScale);
  final container = await startThanawia(
    tester,
    overrides: demoOverrides(
      listings: independentListings(rows),
      profile: DemoProfileRepository(
        initial: const StudentPreferences(areaId: AreaId('north')),
      ),
    ),
  );
  unawaited(container.read(appRouterProvider).push(RoutePaths.teacher('t1')));
  await tester.pumpAndSettle();
  return container;
}

Future<void> _tab(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(ChoiceChip, label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the verified badge, About facts, links and platform', (
    tester,
  ) async {
    await _open(tester, independentRows());
    for (final text in [
      'Verified',
      'Hybrid',
      'Experience',
      'Teaching since school.',
      'بكالوريوس علوم',
      'Physics, Mathematics',
      'Official links',
      'www.sample.edu',
      'Online learning platform',
      'My platform',
      'Visit learning platform',
    ]) {
      expect(find.text(text), findsWidgets, reason: text);
    }
  });

  testWidgets('information that was not recorded is not shown', (tester) async {
    await _open(
      tester,
      independentRows(extras: false, verification: 'pending'),
    );
    for (final text in [
      'Verified',
      'About',
      'Experience',
      'Qualifications',
      'Official links',
      'Online learning platform',
    ]) {
      expect(find.text(text), findsNothing, reason: text);
    }
  });

  testWidgets('class tabs show one kind of class at a time', (tester) async {
    await _open(tester, independentRows());
    for (final label in [
      'All classes',
      'Educational centers',
      'Private groups',
      'Online',
    ]) {
      expect(find.widgetWithText(ChoiceChip, label), findsOneWidget);
    }
    // The student's area first: the center class.
    expect(find.text('Test Center'), findsOneWidget);

    await _tab(tester, 'Private groups');
    expect(find.text('Evening group'), findsOneWidget);
    expect(find.text('مراجعة الفيزياء'), findsOneWidget);
    expect(find.text('Held on Zoom'), findsOneWidget);
    expect(
      find.text('The address is shared after your booking is confirmed'),
      findsOneWidget,
    );
    expect(find.text('Test Center'), findsNothing);
    expect(find.textContaining('course', findRichText: true), findsWidgets);
    expect(find.text('Directions'), findsNothing);

    await _tab(tester, 'Online');
    expect(find.text('Test Center'), findsNothing);
    expect(find.textContaining('PM'), findsWidgets);
  });

  testWidgets('a link opens outside the app, only on a tap', (tester) async {
    final container = await _open(tester, independentRows());
    final launcher =
        container.read(externalLauncherProvider) as FakeExternalLauncher;
    expect(launcher.calls, isEmpty);
    await tester.tap(find.text('Visit learning platform'));
    await tester.pumpAndSettle();
    expect(launcher.calls, [(FakeLaunch.link, 'https://learn.sample.edu/p')]);

    launcher.result = const Err(UnexpectedFailure('none'));
    await tester.tap(find.text('www.sample.edu'));
    await tester.pumpAndSettle();
    expect(find.text("Couldn't open the link."), findsOneWidget);
  });

  testWidgets('a demo teacher has no outside links or badge', (tester) async {
    await _open(tester, independentRows(demo: true));
    expect(find.text('Verified'), findsNothing);
    expect(find.text('Official links'), findsNothing);
    expect(find.text('Visit learning platform'), findsNothing);
  });

  for (final width in [320.0, 360.0]) {
    testWidgets('no overflow at $width dp and 200% text', (tester) async {
      await _open(tester, independentRows(), width: width, textScale: 2);
      expect(tester.takeException(), isNull);
    });
  }
}
