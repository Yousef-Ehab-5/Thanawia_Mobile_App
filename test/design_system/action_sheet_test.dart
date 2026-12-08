import 'dart:ui' show CheckedState, Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia/design_system/widgets/app_action_sheet.dart';
import 'package:thanawia/design_system/widgets/app_choice_sheet.dart';

import '../helpers/app_fonts.dart';
import '../helpers/screen_size.dart';

// The action sheet (design system amendment G0-16): rows that are buttons, for
// the contact sheet. The choice sheet next to it must be exactly as before.

class _Host extends StatefulWidget {
  const _Host({required this.open});

  final Future<Object?> Function(BuildContext context) open;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  Object? result = 'nothing yet';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              onPressed: () async {
                final value = await widget.open(context);
                if (mounted) setState(() => result = value);
              },
              child: const Text('open'),
            ),
            Text('result: $result'),
          ],
        ),
      ),
    );
  }
}

Widget _app(Future<Object?> Function(BuildContext context) open) => MaterialApp(
  theme: AppTheme.light(),
  home: _Host(open: open),
);

Future<Object?> _openActions(BuildContext context) =>
    showAppActionSheet<String>(
      context: context,
      title: 'Contact Someone',
      closeLabel: 'Close contact options',
      options: const [
        AppActionOption(
          value: 'call',
          label: 'Call',
          subtitle: '+12025550100',
          icon: Icons.call_outlined,
          semanticLabel: 'Call, plus 1 2 0 2',
        ),
        AppActionOption(
          value: 'chat',
          label: 'WhatsApp',
          subtitle: '+12025550101',
          semanticLabel: 'WhatsApp, plus 1 2 0 2',
        ),
      ],
    );

void main() {
  setUpAll(loadBrandFonts);

  group('showAppActionSheet', () {
    testWidgets('lists the rows with their lines beneath, under the title', (
      tester,
    ) async {
      setPhoneScreen(tester, widthDp: 393);
      await tester.pumpWidget(_app(_openActions));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Contact Someone'), findsOneWidget);
      expect(find.text('Call'), findsOneWidget);
      expect(find.text('+12025550100'), findsOneWidget);
      expect(find.text('WhatsApp'), findsOneWidget);
      expect(find.text('+12025550101'), findsOneWidget);
      expect(
        find.byIcon(Icons.check),
        findsNothing,
        reason: 'nothing is chosen',
      );
    });

    testWidgets('choosing a row closes the sheet and returns its value', (
      tester,
    ) async {
      setPhoneScreen(tester, widthDp: 393);
      await tester.pumpWidget(_app(_openActions));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('WhatsApp'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('result: chat'), findsOneWidget);
    });

    testWidgets('the close button returns nothing', (tester) async {
      setPhoneScreen(tester, widthDp: 393);
      await tester.pumpWidget(_app(_openActions));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Close contact options'));
      await tester.pumpAndSettle();
      expect(find.text('result: null'), findsOneWidget);
    });

    testWidgets('rows are buttons read with their own label, with no checked '
        'state and no radio group', (tester) async {
      final handle = tester.ensureSemantics();
      setPhoneScreen(tester, widthDp: 393);
      await tester.pumpWidget(_app(_openActions));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final flags = tester
          .getSemantics(find.bySemanticsLabel('Call, plus 1 2 0 2'))
          .getSemanticsData()
          .flagsCollection;
      expect(flags.isButton, isTrue);
      expect(flags.isEnabled, Tristate.isTrue);
      expect(flags.isChecked, CheckedState.none);
      expect(flags.isInMutuallyExclusiveGroup, isFalse);
      handle.dispose();
    });

    testWidgets('rows are at least 48 dp high and the sheet fits at 320 dp / '
        '200% text', (tester) async {
      setPhoneScreen(tester, widthDp: 320, textScale: 2);
      await tester.pumpWidget(_app(_openActions));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final label in ['Call', 'WhatsApp']) {
        final row = find.widgetWithText(AppSheetAction, label);
        expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
      }
    });
  });

  group('the choice sheet is unchanged', () {
    Future<Object?> openChoices(BuildContext context) =>
        showAppChoiceSheet<String>(
          context: context,
          title: 'Choose a branch',
          closeLabel: 'Close branch options',
          selected: 'a',
          options: const [
            AppChoiceOption(value: 'a', label: 'Shoubra branch'),
            AppChoiceOption(value: 'b', label: 'Ain Shams branch'),
          ],
        );

    testWidgets('its rows are still radio-like: one checked, a check mark, a '
        'mutually exclusive group', (tester) async {
      final handle = tester.ensureSemantics();
      setPhoneScreen(tester, widthDp: 393);
      await tester.pumpWidget(_app(openChoices));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.check), findsOneWidget);
      final checked = tester
          .getSemantics(find.bySemanticsLabel(RegExp('Shoubra branch')).last)
          .getSemanticsData()
          .flagsCollection;
      expect(checked.isChecked, CheckedState.isTrue);
      expect(checked.isInMutuallyExclusiveGroup, isTrue);
      final other = tester
          .getSemantics(find.bySemanticsLabel(RegExp('Ain Shams branch')).last)
          .getSemanticsData()
          .flagsCollection;
      expect(other.isChecked, CheckedState.isFalse);
      handle.dispose();
    });

    testWidgets('choosing still returns the value', (tester) async {
      setPhoneScreen(tester, widthDp: 393);
      await tester.pumpWidget(_app(openChoices));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ain Shams branch'));
      await tester.pumpAndSettle();
      expect(find.text('result: b'), findsOneWidget);
    });
  });
}
