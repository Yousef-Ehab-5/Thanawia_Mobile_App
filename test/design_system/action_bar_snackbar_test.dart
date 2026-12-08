import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia/design_system/widgets/app_action_bar.dart';
import 'package:thanawia/design_system/widgets/app_action_bar_placement.dart';

import '../helpers/app_fonts.dart';
import '../helpers/screen_size.dart';

// D-1: a message shown with showAppSnackBar floats above the action bar wherever
// the bar is (fixed, or at the end of the content), at any size, with a safe
// area and with the keyboard; it replaces the previous message, goes when the
// screen leaves, and a stale message is cleared when a screen with a bar opens.

/// A screen like the profiles: scrolling content and a bar, placed by
/// [AppActionBarPlacement], with an [ActionBarAnchor].
class _Host extends StatefulWidget {
  const _Host({required this.onReady, this.items = 40, this.tallBar = false});

  final void Function(_HostState host) onReady;
  final int items;

  /// A bar with a note and two stacked buttons, tall enough to end the content.
  final bool tallBar;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  final ActionBarAnchor anchor = ActionBarAnchor();
  int presses = 0;

  @override
  void initState() {
    super.initState();
    widget.onReady(this);
  }

  void show(String message) =>
      showAppSnackBar(ScaffoldMessenger.of(context), message, above: anchor);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppActionBarPlacement(
        anchor: anchor,
        bar: AppActionBar(
          note: widget.tallBar
              ? 'Demo listing: contact and directions are disabled.'
              : null,
          primary: AppBarAction(
            label: 'Save changes',
            onPressed: () => presses++,
          ),
          secondary: widget.tallBar
              ? AppBarAction(label: 'Directions', onPressed: () => presses++)
              : null,
        ),
        contentBuilder: (context, barAtEnd) => ListView(
          children: [
            for (var i = 0; i < widget.items; i++)
              SizedBox(height: 56, child: Text('Item $i')),
            ?barAtEnd,
          ],
        ),
      ),
    );
  }
}

Widget _app(Widget home) => MaterialApp(theme: AppTheme.light(), home: home);

Finder get _save => find.widgetWithText(FilledButton, 'Save changes');
Finder get _snack => find.byType(SnackBar);

/// The visible pill (the `SnackBar` widget itself also spans its margin).
Rect _pill(WidgetTester tester) => tester.getRect(
  find.descendant(of: _snack, matching: find.byType(Material)).first,
);

/// The snackbar does not touch the bar, and the bar's button can be pressed.
void _expectClear(WidgetTester tester) {
  final snack = _pill(tester);
  final bar = tester.getRect(find.byType(AppActionBar));
  expect(snack.overlaps(bar), isFalse, reason: 'snack $snack, bar $bar');
  expect(snack.bottom, lessThanOrEqualTo(bar.top + 0.5));
  expect(_save.hitTestable(), findsOneWidget);
}

const _sizes = <(double, double)>[(393, 1.0), (360, 1.3), (320, 2.0)];

void main() {
  setUpAll(loadBrandFonts);

  for (final (width, scale) in _sizes) {
    group('at $width dp / ${(scale * 100).round()}% text', () {
      testWidgets('a fixed bar: the message floats above it', (tester) async {
        setPhoneScreen(tester, widthDp: width, heightDp: 800, textScale: scale);
        late _HostState host;
        await tester.pumpWidget(_app(_Host(onReady: (h) => host = h)));
        await tester.pumpAndSettle();

        host.show('We could not save your choices. Try again.');
        await tester.pumpAndSettle();
        expect(_snack, findsOneWidget);
        _expectClear(tester);

        // Pressing the button at once works: the message is not in the way.
        await tester.tap(_save);
        expect(host.presses, 1);
      });

      testWidgets('a bar at the end of the content, in view: above it', (
        tester,
      ) async {
        setPhoneScreen(tester, widthDp: width, heightDp: 640, textScale: scale);
        late _HostState host;
        await tester.pumpWidget(
          _app(_Host(onReady: (h) => host = h, tallBar: true, items: 2)),
        );
        await tester.pumpAndSettle();
        // The content is short: the bar is at its end, inside the screen.
        host.show('Could not open maps. Try another option.');
        await tester.pumpAndSettle();
        final bar = tester.getRect(find.byType(AppActionBar));
        final snack = _pill(tester);
        expect(snack.overlaps(bar), isFalse, reason: 'snack $snack bar $bar');
        expect(_save.hitTestable(), findsOneWidget);
      });
    });
  }

  testWidgets('the bar moved to the end of the content and scrolled out of '
      'view: the message keeps its ordinary place', (tester) async {
    setPhoneScreen(tester, widthDp: 320, heightDp: 640, textScale: 2);
    late _HostState host;
    await tester.pumpWidget(
      _app(_Host(onReady: (h) => host = h, tallBar: true, items: 60)),
    );
    await tester.pumpAndSettle();
    // The bar is at the end of a long list: off screen.
    expect(find.byType(AppActionBar).hitTestable(), findsNothing);
    host.show('Message');
    await tester.pumpAndSettle();
    final snack = _pill(tester);
    expect(snack.bottom, lessThanOrEqualTo(640));
    expect(snack.height, greaterThan(0));
  });

  testWidgets('the bar at the end of the content, scrolled into view: above '
      'it, and it can still be pressed', (tester) async {
    setPhoneScreen(tester, widthDp: 320, heightDp: 640, textScale: 2);
    late _HostState host;
    await tester.pumpWidget(
      _app(_Host(onReady: (h) => host = h, tallBar: true, items: 12)),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -4000));
    await tester.pumpAndSettle();
    host.show('Could not open maps. Try another option.');
    await tester.pumpAndSettle();
    final bar = tester.getRect(find.byType(AppActionBar));
    final snack = _pill(tester);
    expect(snack.overlaps(bar), isFalse, reason: 'snack $snack bar $bar');
    expect(_save.hitTestable(), findsOneWidget);
  });

  testWidgets('with a bottom safe area the message clears the bar and its '
      'padding', (tester) async {
    setPhoneScreen(tester, widthDp: 393, heightDp: 800);
    tester.view.padding = const FakeViewPadding(bottom: 102);
    tester.view.viewPadding = const FakeViewPadding(bottom: 102);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    late _HostState host;
    await tester.pumpWidget(_app(_Host(onReady: (h) => host = h)));
    await tester.pumpAndSettle();
    host.show('Message');
    await tester.pumpAndSettle();
    _expectClear(tester);
  });

  testWidgets('with the keyboard open the message still clears the bar', (
    tester,
  ) async {
    setPhoneScreen(tester, widthDp: 393, heightDp: 800);
    tester.view.viewInsets = const FakeViewPadding(bottom: 900);
    addTearDown(tester.view.resetViewInsets);
    late _HostState host;
    await tester.pumpWidget(_app(_Host(onReady: (h) => host = h)));
    await tester.pumpAndSettle();
    host.show('Message');
    await tester.pumpAndSettle();
    _expectClear(tester);
    // Both sit above the keyboard.
    expect(_pill(tester).bottom, lessThanOrEqualTo(800 - 300 + 1));
  });

  testWidgets('a new message replaces the previous one (nothing stacks)', (
    tester,
  ) async {
    setPhoneScreen(tester, widthDp: 393, heightDp: 800);
    late _HostState host;
    await tester.pumpWidget(_app(_Host(onReady: (h) => host = h)));
    await tester.pumpAndSettle();
    host.show('First');
    await tester.pumpAndSettle();
    host.show('Second');
    host.show('Third');
    await tester.pumpAndSettle();
    expect(_snack, findsOneWidget);
    expect(find.text('Third'), findsOneWidget);
    expect(find.text('First'), findsNothing);
    expect(find.text('Second'), findsNothing);
    _expectClear(tester);
  });

  testWidgets('the message goes when the screen with the bar leaves', (
    tester,
  ) async {
    setPhoneScreen(tester, widthDp: 393, heightDp: 800);
    late _HostState host;
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        theme: AppTheme.light(),
        home: const Scaffold(body: Text('Previous screen')),
      ),
    );
    unawaited(
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => _Host(onReady: (h) => host = h),
        ),
      ),
    );
    await tester.pumpAndSettle();
    host.show('About the bar');
    await tester.pumpAndSettle();
    expect(_snack, findsOneWidget);

    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('Previous screen'), findsOneWidget);
    expect(find.text('About the bar'), findsNothing);
    expect(_snack, findsNothing);
  });

  testWidgets('a message without an anchor stays: it belongs to the next '
      'screen', (tester) async {
    setPhoneScreen(tester, widthDp: 393, heightDp: 800);
    final navigator = GlobalKey<NavigatorState>();
    late BuildContext previous;
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        theme: AppTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (context) {
              previous = context;
              return const Text('Previous screen');
            },
          ),
        ),
      ),
    );
    final messenger = ScaffoldMessenger.of(previous);
    unawaited(
      navigator.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => _Host(onReady: (_) {})),
      ),
    );
    await tester.pumpAndSettle();
    showAppSnackBar(messenger, 'Study preferences updated');
    await tester.pump();
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('Study preferences updated'), findsOneWidget);
  });

  testWidgets('a stale message is cleared when a screen with a bar opens', (
    tester,
  ) async {
    setPhoneScreen(tester, widthDp: 393, heightDp: 800);
    final navigator = GlobalKey<NavigatorState>();
    late BuildContext previous;
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        theme: AppTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (context) {
              previous = context;
              return const Text('Previous screen');
            },
          ),
        ),
      ),
    );
    showAppSnackBar(
      ScaffoldMessenger.of(previous),
      'Study preferences updated',
    );
    await tester.pump();
    expect(find.text('Study preferences updated'), findsOneWidget);

    unawaited(
      navigator.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => _Host(onReady: (_) {})),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Study preferences updated'), findsNothing);
    expect(_save.hitTestable(), findsOneWidget);
  });

  testWidgets('screen readers still hear it (live region)', (tester) async {
    setPhoneScreen(tester, widthDp: 393, heightDp: 800);
    final handle = tester.ensureSemantics();
    late _HostState host;
    await tester.pumpWidget(_app(_Host(onReady: (h) => host = h)));
    await tester.pumpAndSettle();
    host.show('We could not save your choices. Try again.');
    await tester.pumpAndSettle();
    final node = tester.getSemantics(
      find.text('We could not save your choices. Try again.'),
    );
    expect(node.label, contains('We could not save your choices'));
    expect(node.flagsCollection.isLiveRegion, isTrue);
    handle.dispose();
  });
}
