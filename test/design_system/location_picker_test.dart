import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/location_choices.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia/design_system/widgets/app_location_picker.dart';
import 'package:thanawia/display/location_choices.dart';
import 'package:thanawia/l10n/generated/app_localizations_en.dart';

import '../helpers/app_fonts.dart';
import '../helpers/location_picker.dart';
import '../helpers/screen_size.dart';

// The two-level picker on made-up places: its states, Arabic search, the area
// that is no longer offered and the way back to the saved area.

const _places = [
  LocationPlace(
    key: 'n1',
    name: 'North One',
    nameAr: 'الأولى',
    groupKey: 'north',
    groupName: 'North',
    groupNameAr: 'الشمال',
    groupOrder: 1,
  ),
  LocationPlace(
    key: 's1',
    name: 'South One',
    groupKey: 'south',
    groupName: 'South',
    groupOrder: 2,
    note: 'No longer offered',
  ),
];

final _l10n = AppLocalizationsEn();

Future<List<String>> _show(
  WidgetTester tester, {
  List<LocationPlace> places = _places,
  LocationListStatus status = LocationListStatus.ready,
  String? selected,
  String? saved,
  bool offerSaved = false,
}) async {
  setPhoneScreen(tester, widthDp: 393, heightDp: 800);
  final events = <String>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: SingleChildScrollView(
          child: AppLocationPicker(
            view: LocationView(places: places, status: status),
            labels: locationPickerLabels(_l10n, offerSavedArea: offerSaved),
            selectedKey: selected,
            savedKey: saved,
            onSelected: events.add,
            onRetry: () => events.add('retry'),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return events;
}

void main() {
  setUpAll(loadBrandFonts);

  testWidgets('loading shows a spinner and nothing invented', (tester) async {
    await _show(tester, places: const [], status: LocationListStatus.loading);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  for (final (status, title) in [
    (LocationListStatus.offline, "You're offline"),
    (LocationListStatus.failed, 'Something went wrong'),
    (LocationListStatus.ready, 'No areas yet'),
  ]) {
    testWidgets('with no places, $status says so and retries', (tester) async {
      final events = await _show(tester, places: const [], status: status);
      expect(find.text(title), findsOneWidget);
      await tester.tap(find.text('Try again'));
      expect(events, ['retry']);
    });
  }

  testWidgets('a saved copy is shown with a notice and a retry', (
    tester,
  ) async {
    final events = await _show(tester, status: LocationListStatus.savedCopy);
    expect(
      find.text('Not connected. Showing the places saved on this device.'),
      findsOneWidget,
    );
    expect(find.text('North'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(events, ['retry']);
  });

  testWidgets('Arabic and English names find areas and governorates', (
    tester,
  ) async {
    final events = await _show(tester);
    final field = find.byType(TextField);
    // Typed without the hamza.
    await tester.enterText(field, 'الاولى');
    await tester.pump();
    expect(pickerRow('North One'), findsOneWidget);
    expect(pickerRow('South One'), findsNothing);
    await tester.enterText(field, 'الشمال');
    await tester.pump();
    expect(pickerRow('North One'), findsOneWidget);
    await tester.enterText(field, 'south');
    await tester.pump();
    await tester.tap(pickerRow('South One'));
    expect(events, ['s1']);
  });

  testWidgets('an area no longer offered says so and stays selected', (
    tester,
  ) async {
    await _show(tester, selected: 's1');
    expect(find.text('Selected: South One, South'), findsOneWidget);
    await openGovernorate(tester, 'South');
    expect(find.text('No longer offered'), findsOneWidget);
  });

  testWidgets('browsing offers the way back to the saved area', (tester) async {
    final events = await _show(
      tester,
      selected: 's1',
      saved: 'n1',
      offerSaved: true,
    );
    await tester.tap(find.text('Back to your saved area: North One, North'));
    expect(events, ['n1']);
  });
}
