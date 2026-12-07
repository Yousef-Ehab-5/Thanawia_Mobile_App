import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/design_system/widgets/app_location_picker.dart';
import 'package:thanawia/design_system/widgets/app_sheet.dart';

/// Finds inside the open location picker.
Finder inPicker(Finder matching) =>
    find.descendant(of: find.byType(AppLocationPicker), matching: matching);

/// The row of an area (or "All areas") in the open picker.
Finder pickerRow(String name) =>
    inPicker(find.widgetWithText(AppSheetOption, name));

/// Opens the governorate named [name] in the open picker.
Future<void> openGovernorate(WidgetTester tester, String name) async {
  final row = inPicker(find.text(name));
  await tester.ensureVisible(row.first);
  await tester.pumpAndSettle();
  await tester.tap(row.first);
  await tester.pumpAndSettle();
}

/// Chooses in the open two-level picker: "Ain Shams, Cairo" walks to the
/// governorate and then the area; "All areas" is on the first level. Pumps
/// once only when [settle] is false (to catch the message that follows).
Future<void> chooseInPicker(
  WidgetTester tester,
  String label, {
  bool settle = true,
}) async {
  final parts = label.split(', ');
  if (parts.length > 1) await openGovernorate(tester, parts.last);
  final row = pickerRow(parts.first);
  await tester.ensureVisible(row);
  await tester.pumpAndSettle();
  await tester.tap(row);
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}
