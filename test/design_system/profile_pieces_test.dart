import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia/design_system/widgets/app_action_bar.dart';
import 'package:thanawia/design_system/widgets/app_action_bar_placement.dart';
import 'package:thanawia/design_system/widgets/app_detail_bar.dart';
import 'package:thanawia/design_system/widgets/app_rows.dart';

import '../helpers/app_fonts.dart';
import '../helpers/screen_size.dart';

// The pieces both profiles share: the detail bar (with or without a title), the
// action bar's placement (T-3) and the verification line.

Widget _app(Widget body) => MaterialApp(
  theme: AppTheme.light(),
  home: Scaffold(body: SafeArea(child: body)),
);

void main() {
  setUpAll(loadInterFont);

  group('AppDetailBar', () {
    testWidgets('with no title it is the back button only, 56 dp tall', (
      tester,
    ) async {
      setPhoneScreen(tester, widthDp: 393);
      var backs = 0;
      await tester.pumpWidget(
        _app(AppDetailBar(backLabel: 'Back', onBack: () => backs++)),
      );
      expect(tester.getSize(find.byType(AppDetailBar)).height, 56);
      expect(find.byTooltip('Back'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      expect(backs, 1);
    });

    testWidgets('with a title it sits beside the back button', (tester) async {
      setPhoneScreen(tester, widthDp: 393);
      await tester.pumpWidget(
        _app(
          AppDetailBar(
            backLabel: 'Back',
            onBack: () {},
            title: 'Center profile',
          ),
        ),
      );
      expect(find.text('Center profile'), findsOneWidget);
      expect(tester.getSize(find.byType(AppDetailBar)).height, 56);
      expect(
        tester.getRect(find.text('Center profile')).left,
        greaterThanOrEqualTo(tester.getRect(find.byTooltip('Back')).right),
      );
    });

    for (final scale in [1.3, 2.0]) {
      testWidgets('the title wraps at ${(scale * 100).round()}% text and the '
          'bar grows', (tester) async {
        setPhoneScreen(tester, widthDp: 320, textScale: scale);
        await tester.pumpWidget(
          _app(
            AppDetailBar(
              backLabel: 'Back',
              onBack: () {},
              title: 'Center profile',
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        final bar = tester.getSize(find.byType(AppDetailBar));
        expect(bar.height, greaterThanOrEqualTo(56));
        final text = tester.widget<Text>(find.text('Center profile'));
        expect(text.overflow, isNot(TextOverflow.ellipsis));
        expect(text.maxLines, isNull);
      });
    }

    testWidgets('a trailing action sits at the end', (tester) async {
      setPhoneScreen(tester, widthDp: 393);
      await tester.pumpWidget(
        _app(
          AppDetailBar(
            backLabel: 'Back',
            onBack: () {},
            title: 'Center profile',
            trailing: const Icon(Icons.bookmark_border),
          ),
        ),
      );
      expect(
        tester.getRect(find.byIcon(Icons.bookmark_border)).right,
        greaterThan(300),
      );
    });
  });

  group('AppActionBarPlacement', () {
    const bar = AppActionBar(
      primary: AppBarAction(label: 'Contact', onPressed: null),
      note: 'A note that is rather long so that the bar grows with the text',
    );

    Widget host() => _app(
      AppActionBarPlacement(
        bar: bar,
        contentBuilder: (context, barAtEnd) => ListView(
          children: [
            const SizedBox(height: 2000, child: Text('content')),
            ?barAtEnd,
          ],
        ),
      ),
    );

    testWidgets('a small bar is fixed at the bottom', (tester) async {
      setPhoneScreen(tester, widthDp: 393, heightDp: 800);
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(ListView),
          matching: find.byType(AppActionBar),
        ),
        findsNothing,
      );
      expect(find.byType(AppActionBar), findsOneWidget);
      expect(tester.getRect(find.byType(AppActionBar)).bottom, 800);
    });

    testWidgets(
      'a bar over 35% of the screen moves to the end of the content',
      (tester) async {
        setPhoneScreen(tester, widthDp: 320, heightDp: 400, textScale: 2);
        await tester.pumpWidget(host());
        await tester.pumpAndSettle();
        // Not built yet: it ends the content, far below the first screen.
        expect(find.byType(AppActionBar), findsNothing);
        await tester.fling(find.byType(ListView), const Offset(0, -5000), 9000);
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(ListView),
            matching: find.byType(AppActionBar),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('with no bar there is only content', (tester) async {
      setPhoneScreen(tester, widthDp: 393, heightDp: 800);
      await tester.pumpWidget(
        _app(
          AppActionBarPlacement(
            bar: null,
            contentBuilder: (context, barAtEnd) {
              expect(barAtEnd, isNull);
              return const Text('content');
            },
          ),
        ),
      );
      expect(find.text('content'), findsOneWidget);
      expect(find.byType(AppActionBar), findsNothing);
    });
  });

  group('AppActionBar with only a note', () {
    testWidgets('shows the note and no buttons', (tester) async {
      setPhoneScreen(tester, widthDp: 393);
      await tester.pumpWidget(
        _app(const AppActionBar(note: 'Nobody to contact yet.')),
      );
      expect(find.text('Nobody to contact yet.'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
    });

    test('needs an action or a note', () {
      expect(AppActionBar.new, throwsAssertionError);
    });
  });

  testWidgets('AppVerifiedLine wraps and is never truncated', (tester) async {
    setPhoneScreen(tester, widthDp: 320, textScale: 2);
    await tester.pumpWidget(
      _app(
        const AppVerifiedLine(
          label: 'Branch information last verified 9 Nov 2026',
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(
      tester.widget<Text>(find.textContaining('last verified')).overflow,
      isNot(TextOverflow.ellipsis),
    );
  });
}
