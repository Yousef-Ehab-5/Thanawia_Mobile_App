import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/design_system/theme/app_text_styles.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia/design_system/widgets/app_listing_cards.dart';
import 'package:thanawia/design_system/widgets/app_price.dart';

import '../helpers/app_fonts.dart';
import '../helpers/screen_size.dart';

// Regression: at 320 dp and 200% text a price was shown as "From EGP 20" /
// "0 / session", splitting the number. The amount (with "From") must stay on
// one line when it fits, the unit may move to the next line, and a line may
// break only between words, never inside the number. Text is never shrunk
// or truncated.

Widget _app(Widget child) => MaterialApp(
  theme: AppTheme.light(),
  home: Scaffold(
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: child,
    ),
  ),
);

/// The lines of a paragraph, as the engine wrapped them: a painter with the
/// same text, scale and width breaks lines the same way.
List<String> _lines(WidgetTester tester, Finder finder) {
  final paragraph = tester.renderObject<RenderParagraph>(finder);
  final text = paragraph.text.toPlainText();
  final painter = TextPainter(
    text: paragraph.text,
    textDirection: paragraph.textDirection,
    textScaler: paragraph.textScaler,
  )..layout(maxWidth: paragraph.size.width);
  final lines = <String>[];
  var offset = 0;
  while (offset < text.length) {
    final range = painter.getLineBoundary(TextPosition(offset: offset));
    if (range.end <= offset) break;
    lines.add(text.substring(range.start, range.end));
    offset = range.end;
  }
  painter.dispose();
  return lines;
}

/// No line of any text containing "EGP" may end inside a number: the digits
/// of an amount are never separated across lines.
void _expectNumbersWhole(WidgetTester tester) {
  for (final finder in [
    find.textContaining('EGP'),
    find.textContaining('session'),
    find.textContaining('month'),
  ]) {
    for (var i = 0; i < finder.evaluate().length; i++) {
      final lines = _lines(tester, finder.at(i));
      for (var l = 0; l + 1 < lines.length; l++) {
        final endsInNumber = RegExp(r'[0-9,.]$').hasMatch(lines[l].trimRight());
        final startsInNumber = RegExp(
          r'^[0-9]',
        ).hasMatch(lines[l + 1].trimLeft());
        expect(
          endsInNumber && startsInNumber,
          isFalse,
          reason: 'a number is split across lines: $lines',
        );
      }
    }
  }
}

/// The Text showing [amount], whether it is in its glued form (number joined to
/// the currency) or, when there is no room, its word-breakable form.
Finder _amountFinder(String amount) => find.byWidgetPredicate(
  (widget) =>
      widget is Text &&
      widget.data != null &&
      widget.data!.replaceAll('\u00A0', ' ') == amount,
);

const _prices = <(String, String, String)>[
  ('EGP 200', '/ session', '200 Egyptian pounds per session'),
  ('From EGP 200', '/ session', 'from 200 Egyptian pounds per session'),
  ('EGP 1,250', '/ month', '1,250 Egyptian pounds per month'),
  ('From EGP 1,250', '/ month', 'from 1,250 Egyptian pounds per month'),
  ('EGP 1,250.50', '/ session', '1,250.50 Egyptian pounds per session'),
  ('EGP 900', '/ month', '900 Egyptian pounds per month'),
];

AppPriceValue _value((String, String, String) p) =>
    AppPriceValue(amount: p.$1, unit: p.$2, semanticLabel: p.$3);

void main() {
  setUpAll(loadBrandFonts);

  group('price text helpers', () {
    test('the number is glued to the currency, the unit is one piece', () {
      expect(priceAmountText('EGP 200'), 'EGP 200');
      expect(priceAmountText('From EGP 200'), 'From EGP 200');
      expect(priceAmountText('From EGP 1,250.50'), 'From EGP 1,250.50');
      expect(priceUnitText('/ session'), '/ session');
      expect(priceUnitText('/ month'), '/ month');
    });

    test('an amount without spaces is left alone', () {
      expect(priceAmountText('200'), '200');
    });
  });

  group('at 320 dp and 200% text', () {
    for (final price in _prices) {
      testWidgets('price tag "${price.$1} ${price.$2}"', (tester) async {
        setPhoneScreen(tester, widthDp: 320, textScale: 2);
        await tester.pumpWidget(
          _app(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppPriceTag(
                  amount: price.$1,
                  unit: price.$2,
                  semanticLabel: price.$3,
                ),
                AppPriceTag(
                  amount: price.$1,
                  unit: price.$2,
                  semanticLabel: price.$3,
                  showIcon: false,
                ),
                AppPriceBanner(
                  amount: price.$1,
                  unit: price.$2,
                  semanticLabel: 'Price: ${price.$3}',
                ),
              ],
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        _expectNumbersWhole(tester);
        // The amount, including "From", is one piece of text.
        expect(
          _amountFinder(price.$1),
          findsNWidgets(3),
          reason: 'never cut or rewritten',
        );
        // Accessibility labels are unchanged.
        expect(find.bySemanticsLabel(price.$3), findsNWidgets(2));
        expect(find.bySemanticsLabel('Price: ${price.$3}'), findsOneWidget);
      });
    }

    testWidgets('every teacher card variant, every price', (tester) async {
      setPhoneScreen(tester, widthDp: 320, textScale: 2);
      for (final price in _prices) {
        await tester.pumpWidget(
          _app(
            Column(
              children: [
                AppTeacherGridCard(
                  name: 'Omar Nabil',
                  subject: 'Physics',
                  areaLabel: 'Shoubra, Cairo',
                  price: _value(price),
                  demoLabel: 'Demo',
                  semanticLabel: 'Omar Nabil. Demo listing.',
                  onTap: () {},
                ),
                AppTeacherListCard(
                  name: 'Ahmed Hossam',
                  subject: 'Math',
                  areaLabel: 'Shoubra, Cairo · +1 more',
                  modeLabel: 'In-person & Online',
                  price: _value(price),
                  demoLabel: 'Demo',
                  semanticLabel: 'Ahmed Hossam. Demo listing.',
                  onTap: () {},
                ),
                AppTeacherListCard(
                  name: 'Omar Nabil',
                  subject: 'Physics',
                  onlineLabel: 'Online',
                  price: _value(price),
                  demoLabel: 'Demo',
                  semanticLabel: 'Omar Nabil, online. Demo listing.',
                  onTap: () {},
                ),
                AppTeacherRowCard(
                  name: 'Mariam Adel',
                  subject: 'English',
                  price: _value(price),
                  demoLabel: 'Demo',
                  semanticLabel: 'Mariam Adel. Demo listing.',
                  onTap: () {},
                ),
              ],
            ),
          ),
        );
        expect(
          tester.takeException(),
          isNull,
          reason: '${price.$1} ${price.$2}',
        );
        _expectNumbersWhole(tester);
        expect(
          _amountFinder(price.$1),
          findsNWidgets(4),
          reason: 'all four cards show the full amount: ${price.$1}',
        );
      }
    });

    testWidgets('the coin icon is dropped, not the number, when the amount '
        'cannot fit beside it', (tester) async {
      setPhoneScreen(tester, widthDp: 320, textScale: 2);
      const amount = 'From EGP 1,250';
      // Measure the amount at 200% text, then give the tag room for the
      // amount but not for the amount plus the 24-dp coin icon.
      final painter = TextPainter(
        text: TextSpan(
          text: priceAmountText(amount),
          style: AppTheme.light().extension<AppTextStyles>()!.price,
        ),
        textDirection: TextDirection.ltr,
        textScaler: const TextScaler.linear(2),
      )..layout();
      final room = painter.width + 8;
      painter.dispose();
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: room,
              child: const AppPriceTag(
                amount: amount,
                unit: '/ session',
                semanticLabel: 'from 1,250 Egyptian pounds per session',
              ),
            ),
          ),
        ),
      );
      expect(find.byIcon(Icons.toll_outlined), findsNothing);
      final text = _amountFinder(amount);
      expect(text, findsOneWidget);
      expect(
        _lines(tester, text),
        hasLength(1),
        reason: 'the whole amount, with "From", is on one line',
      );
    });

    testWidgets('with room for the icon, the icon stays', (tester) async {
      setPhoneScreen(tester, widthDp: 393);
      await tester.pumpWidget(
        _app(
          const AppPriceTag(
            amount: 'EGP 200',
            unit: '/ session',
            semanticLabel: '200 Egyptian pounds per session',
          ),
        ),
      );
      expect(find.byIcon(Icons.toll_outlined), findsOneWidget);
    });
  });

  group('forced narrow space', () {
    for (final width in [200.0, 160.0]) {
      testWidgets('a ${width.round()}-dp price keeps the number whole', (
        tester,
      ) async {
        setPhoneScreen(tester, widthDp: 320, textScale: 2);
        await tester.pumpWidget(
          _app(
            Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: width,
                child: const AppPriceTag(
                  amount: 'From EGP 1,250',
                  unit: '/ session',
                  semanticLabel: 'from 1,250 Egyptian pounds per session',
                ),
              ),
            ),
          ),
        );
        _expectNumbersWhole(tester);
        // Never shrunk or truncated: still the full text, at the big size.
        final text = tester.widget<Text>(_amountFinder('From EGP 1,250'));
        expect(text.overflow, isNull);
        expect(text.maxLines, isNull);
        expect(text.style!.fontSize, 16, reason: 'scaled by the system only');
      });
    }

    testWidgets('when even the glued amount is too wide, only words break: '
        '"From" above "EGP 1,250", never inside the number', (tester) async {
      setPhoneScreen(tester, widthDp: 320, textScale: 2);
      await tester.pumpWidget(
        _app(
          const Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: 160,
              child: AppPriceTag(
                amount: 'From EGP 1,250',
                unit: '/ session',
                semanticLabel: 'from 1,250 Egyptian pounds per session',
              ),
            ),
          ),
        ),
      );
      final lines = _lines(tester, find.byType(Text).first);
      final plain = lines.join().replaceAll('\u00A0', ' ');
      expect(plain, 'From EGP 1,250');
      expect(
        lines.any((line) => line.contains('1,250')),
        isTrue,
        reason: 'the number is whole on one line: $lines',
      );
    });
  });

  testWidgets('at normal size the price is on one line, unit beside amount', (
    tester,
  ) async {
    setPhoneScreen(tester, widthDp: 393);
    await tester.pumpWidget(
      _app(
        const AppPriceTag(
          amount: 'From EGP 200',
          unit: '/ session',
          semanticLabel: 'from 200 Egyptian pounds per session',
        ),
      ),
    );
    final amount = tester.getRect(_amountFinder('From EGP 200'));
    final unit = tester.getRect(find.text(priceUnitText('/ session')));
    expect(unit.left, greaterThan(amount.right));
    expect((unit.top - amount.top).abs(), lessThan(2));
  });
}
