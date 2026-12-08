import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia/design_system/widgets/app_offering_card.dart';
import 'package:thanawia/design_system/widgets/app_price.dart';

import '../helpers/app_fonts.dart';
import '../helpers/screen_size.dart';

// The offering card (design system G0-17, F8 §4.2): it renders the display-ready
// values it is given, leaves out what is not given, and is one tap target.

Widget _app(Widget child) => MaterialApp(
  theme: AppTheme.light(),
  home: Scaffold(
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: child,
    ),
  ),
);

const _price = AppPriceValue(
  amount: 'EGP 250',
  unit: '/ session',
  semanticLabel: '250 Egyptian pounds per session',
);

AppOfferingCard _card({
  AppPriceValue? price = _price,
  String? priceUnavailable,
  List<String> rows = const ['Wednesday · 6:00–8:00 PM'],
  String? unavailableSchedule,
  String? group = 'Revision group',
  String? grades = 'Secondary 3',
  String? verified = 'Schedule and price last verified 8 Nov 2026',
  String? demo = 'Demo',
  VoidCallback? onTap,
}) => AppOfferingCard(
  teacherName: 'Mariam Adel',
  subject: 'English',
  gradesLabel: grades,
  groupLabel: group,
  scheduleRows: rows,
  scheduleUnavailableLabel: unavailableSchedule,
  price: price,
  priceUnavailableLabel: priceUnavailable,
  verifiedLabel: verified,
  demoLabel: demo,
  semanticLabel: 'Mariam Adel, English',
  onTap: onTap,
);

void main() {
  setUpAll(loadBrandFonts);

  testWidgets('shows every line it is given, in order', (tester) async {
    await tester.pumpWidget(_app(_card()));
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    final order = [
      top('Mariam Adel'),
      top('English'),
      top('Secondary 3'),
      top('Revision group'),
      top('Wednesday · 6:00–8:00 PM'),
      top('Schedule and price last verified 8 Nov 2026'),
    ];
    expect(order, [...order]..sort());
    expect(find.text('Demo'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
    expect(find.byType(AppPriceTag), findsOneWidget);
  });

  testWidgets('leaves out the lines it is not given', (tester) async {
    await tester.pumpWidget(
      _app(
        _card(
          group: null,
          grades: null,
          price: null,
          verified: null,
          demo: null,
        ),
      ),
    );
    expect(find.byIcon(Icons.groups_outlined), findsNothing);
    expect(find.byIcon(Icons.school_outlined), findsNothing);
    expect(find.byType(AppPriceTag), findsNothing);
    expect(find.byIcon(Icons.update), findsNothing);
    expect(find.text('Demo'), findsNothing);
  });

  testWidgets('"Price not available" replaces the price, never both', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(_card(price: null, priceUnavailable: 'Price not available')),
    );
    expect(find.text('Price not available'), findsOneWidget);
    expect(find.byType(AppPriceTag), findsNothing);
    expect(find.byIcon(Icons.toll_outlined), findsNothing, reason: 'no coin');
  });

  testWidgets('"Schedule not available" shows only when there is no slot', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        _card(
          rows: const [],
          unavailableSchedule: 'Schedule not available',
          price: null,
          verified: null,
        ),
      ),
    );
    expect(find.text('Schedule not available'), findsOneWidget);
    await tester.pumpWidget(
      _app(_card(unavailableSchedule: 'Schedule not available')),
    );
    expect(find.text('Schedule not available'), findsNothing);
  });

  testWidgets('one row per slot', (tester) async {
    await tester.pumpWidget(
      _app(
        _card(rows: const ['Sunday · 6:00–8:00 PM', 'Tuesday · 5:00–7:00 PM']),
      ),
    );
    expect(find.byIcon(Icons.calendar_today_outlined), findsNWidgets(2));
  });

  testWidgets('the whole card is one tap target with one spoken label', (
    tester,
  ) async {
    var taps = 0;
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(_card(onTap: () => taps++)));
    await tester.tap(find.text('English'));
    expect(taps, 1);
    expect(find.bySemanticsLabel('Mariam Adel, English'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('wraps at 320 dp and 200% text without truncating', (
    tester,
  ) async {
    setPhoneScreen(tester, widthDp: 320, textScale: 2);
    await tester.pumpWidget(
      _app(
        _card(
          rows: const [
            'Wednesday · 6:00–8:00 PM',
            'Saturday · 10:00 AM–12:00 PM',
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    for (final text in tester.widgetList<Text>(find.byType(Text))) {
      expect(text.overflow, isNot(TextOverflow.ellipsis));
    }
  });
}
