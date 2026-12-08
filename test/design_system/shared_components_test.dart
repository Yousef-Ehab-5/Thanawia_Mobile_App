import 'dart:ui' show CheckedState, Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia/design_system/tokens/app_colors.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';
import 'package:thanawia/design_system/tokens/app_shadows.dart';
import 'package:thanawia/design_system/widgets/app_action_bar.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_chips.dart';
import 'package:thanawia/design_system/widgets/app_loading.dart';
import 'package:thanawia/design_system/widgets/app_pressable.dart';
import 'package:thanawia/design_system/widgets/app_price.dart';
import 'package:thanawia/design_system/widgets/app_rows.dart';
import 'package:thanawia/design_system/widgets/app_search_field.dart';
import 'package:thanawia/design_system/widgets/app_sheet.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_subject.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/design_system/widgets/app_text_field.dart';

import '../helpers/app_fonts.dart';
import '../helpers/screen_size.dart';

Widget _app(Widget child) => MaterialApp(
  theme: AppTheme.light(),
  home: Scaffold(
    body: Padding(padding: const EdgeInsets.all(16), child: child),
  ),
);

SemanticsData _semantics(WidgetTester tester, Finder finder) =>
    tester.getSemantics(finder).getSemanticsData();

/// The background color of the Material drawn by a Material button.
Color? _buttonFill(WidgetTester tester, Finder button) => tester
    .widget<Material>(
      find.descendant(of: button, matching: find.byType(Material)).first,
    )
    .color;

void main() {
  setUpAll(loadBrandFonts);

  group('buttons', () {
    testWidgets('destructive primary: filled error with readable text (D10)', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          AppPrimaryButton(
            label: 'Delete my account',
            destructive: true,
            onPressed: () {},
          ),
        ),
      );
      expect(_buttonFill(tester, find.byType(FilledButton)), AppColors.error);
      final label = tester.widget<Text>(find.text('Delete my account'));
      final color =
          label.style?.color ??
          DefaultTextStyle.of(
            tester.element(find.text('Delete my account')),
          ).style.color;
      expect(color, AppColors.surface);
    });

    testWidgets('primary: tap, pressed and disabled states', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(AppPrimaryButton(label: 'Log in', onPressed: () => taps++)),
      );
      final button = find.byType(FilledButton);
      expect(_buttonFill(tester, button), AppColors.primary);

      final gesture = await tester.startGesture(tester.getCenter(button));
      await tester.pump(const Duration(milliseconds: 100));
      expect(_buttonFill(tester, button), AppColors.primaryPressed);
      await gesture.up();
      await tester.pump();
      expect(taps, 1);

      await tester.pumpWidget(
        _app(const AppPrimaryButton(label: 'Log in', onPressed: null)),
      );
      expect(_buttonFill(tester, button), AppColors.disabledSurface);
      expect(
        _semantics(
          tester,
          find.bySemanticsLabel('Log in'),
        ).flagsCollection.isEnabled,
        Tristate.isFalse,
      );
    });

    testWidgets('loading keeps the width and label, shows a spinner and '
        'blocks taps', (tester) async {
      var taps = 0;
      Widget button({required bool loading}) => _app(
        Center(
          child: AppPrimaryButton(
            label: 'Contact teacher',
            loading: loading,
            onPressed: () => taps++,
          ),
        ),
      );
      await tester.pumpWidget(button(loading: false));
      final width = tester.getSize(find.byType(FilledButton)).width;

      await tester.pumpWidget(button(loading: true));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(tester.getSize(find.byType(FilledButton)).width, width);
      expect(find.bySemanticsLabel('Contact teacher'), findsOneWidget);
      expect(
        _buttonFill(tester, find.byType(FilledButton)),
        AppColors.primary,
        reason: 'keeps its color while loading',
      );
      await tester.tap(find.byType(FilledButton), warnIfMissed: false);
      expect(taps, 0);
    });

    testWidgets('secondary, tonal, link and icon buttons', (tester) async {
      final taps = <String>[];
      await tester.pumpWidget(
        _app(
          Column(
            children: [
              AppSecondaryButton(
                label: 'Directions',
                onPressed: () => taps.add('secondary'),
              ),
              AppTonalButton(
                label: 'Filter · 2',
                semanticLabel: 'Filter, 2 active',
                onPressed: () => taps.add('tonal'),
              ),
              AppTextLink(
                label: 'See all',
                semanticLabel: 'See all teachers',
                onPressed: () => taps.add('link'),
              ),
              AppIconButton(
                icon: Icons.arrow_back,
                semanticLabel: 'Back',
                onPressed: () => taps.add('icon'),
              ),
            ],
          ),
        ),
      );
      await tester.tap(find.text('Directions'));
      await tester.tap(find.bySemanticsLabel('Filter, 2 active'));
      await tester.tap(find.bySemanticsLabel('See all teachers'));
      await tester.tap(find.byTooltip('Back'));
      expect(taps, ['secondary', 'tonal', 'link', 'icon']);
    });

    testWidgets('show the focus ring only for keyboard focus', (tester) async {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        _app(
          AppFocusRing(
            child: FilledButton(
              focusNode: focus,
              onPressed: () {},
              child: const Text('Log in'),
            ),
          ),
        ),
      );
      final ring = find.byKey(const ValueKey('app-focus-ring'));

      // Focus changes are applied after the current frame, so each change
      // needs two pumps: one to apply it, one to draw the result.
      Future<void> settleFocus() async {
        await tester.pump();
        await tester.pump();
      }

      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTouch;
      focus.requestFocus();
      await settleFocus();
      expect(ring, findsNothing, reason: 'no ring for touch');

      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      focus.unfocus();
      await settleFocus();
      focus.requestFocus();
      await settleFocus();
      expect(ring, findsOneWidget, reason: 'ring for keyboard focus');

      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic;
    });
  });

  group('text fields', () {
    testWidgets('label, error and disabled states', (tester) async {
      await tester.pumpWidget(
        _app(
          const Column(
            children: [
              AppTextField(
                label: 'Email',
                hintText: 'name@example.com',
                errorText: 'Enter a valid email address.',
              ),
              AppTextField(label: 'Grade', enabled: false),
            ],
          ),
        ),
      );
      expect(find.text('Email'), findsOneWidget);
      expect(find.text('Enter a valid email address.'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);

      final fields = tester.widgetList<TextField>(find.byType(TextField));
      expect(fields.first.decoration!.error, isNotNull);
      expect(fields.last.enabled, isFalse);

      // The visible label is part of the field's screen-reader announcement.
      expect(
        _semantics(tester, find.byType(TextField).first).label,
        contains('Email'),
      );
    });

    testWidgets('password field shows and hides the text', (tester) async {
      await tester.pumpWidget(
        _app(
          const AppTextField(
            label: 'Password',
            obscurable: true,
            showPasswordLabel: 'Show password',
            hidePasswordLabel: 'Hide password',
          ),
        ),
      );
      bool obscured() =>
          tester.widget<TextField>(find.byType(TextField)).obscureText;
      expect(obscured(), isTrue);
      await tester.tap(find.byTooltip('Show password'));
      await tester.pump();
      expect(obscured(), isFalse);
      expect(find.byTooltip('Hide password'), findsOneWidget);
    });
  });

  group('search field (pill)', () {
    testWidgets('entry point is one labelled button', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          AppSearchField(
            hintText: 'Teacher, subject, or center',
            semanticLabel: 'Search teachers, subjects, or centers',
            onTap: () => taps++,
          ),
        ),
      );
      final node = find.bySemanticsLabel(
        'Search teachers, subjects, or centers',
      );
      expect(_semantics(tester, node).flagsCollection.isButton, isTrue);
      await tester.tap(node);
      expect(taps, 1);
      final ink = tester.widget<Ink>(
        find.descendant(
          of: find.byType(AppSearchField),
          matching: find.byType(Ink),
        ),
      );
      expect((ink.decoration! as BoxDecoration).borderRadius, AppRadii.fullAll);
    });

    testWidgets('live search shows a clear button that empties the field', (
      tester,
    ) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      final changes = <String>[];
      await tester.pumpWidget(
        _app(
          AppSearchField(
            hintText: 'Teacher, subject, or center',
            semanticLabel: 'Search teachers, subjects, or centers',
            controller: controller,
            clearLabel: 'Clear search',
            onChanged: changes.add,
          ),
        ),
      );
      expect(find.byTooltip('Clear search'), findsNothing);
      await tester.enterText(find.byType(TextField), 'Phys');
      await tester.pump();
      expect(find.byTooltip('Clear search'), findsOneWidget);

      await tester.tap(find.byTooltip('Clear search'));
      await tester.pump();
      expect(controller.text, isEmpty);
      expect(changes.last, '');
      final border =
          tester.widget<TextField>(find.byType(TextField)).decoration!.border!
              as OutlineInputBorder;
      expect(border.borderRadius, AppRadii.fullAll);
    });

    testWidgets('uses the short hint when the full one does not fit', (
      tester,
    ) async {
      Widget field() => _app(
        AppSearchField(
          hintText: 'Teacher, subject, or center',
          shortHintText: 'Search',
          semanticLabel: 'Search teachers, subjects, or centers',
          onTap: () {},
        ),
      );
      setPhoneScreen(tester, widthDp: 393);
      await tester.pumpWidget(field());
      expect(find.text('Teacher, subject, or center'), findsOneWidget);

      setPhoneScreen(tester, widthDp: 320, textScale: 2);
      await tester.pumpWidget(field());
      expect(find.text('Search'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Search teachers, subjects, or centers'),
        findsOneWidget,
      );
    });
  });

  group('chips and selectors (pills)', () {
    testWidgets('choice chip: selected, unselected and disabled', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          Wrap(
            children: [
              AppChoiceChip(label: 'Physics', selected: true, onTap: () {}),
              AppChoiceChip(
                label: 'Math',
                selected: false,
                onTap: () => taps++,
              ),
              const AppChoiceChip(
                label: 'Biology',
                selected: false,
                onTap: null,
              ),
            ],
          ),
        ),
      );
      final physics = _semantics(tester, find.bySemanticsLabel('Physics'));
      expect(physics.flagsCollection.isSelected, Tristate.isTrue);
      expect(
        find.byIcon(Icons.check),
        findsOneWidget,
        reason: 'not color alone',
      );

      final math = _semantics(tester, find.bySemanticsLabel('Math'));
      expect(math.flagsCollection.isSelected, Tristate.isFalse);
      await tester.tap(find.text('Math'));
      expect(taps, 1);

      final biology = _semantics(tester, find.bySemanticsLabel('Biology'));
      expect(biology.flagsCollection.isEnabled, Tristate.isFalse);

      for (final ink in tester.widgetList<Ink>(find.byType(Ink))) {
        expect(
          (ink.decoration! as BoxDecoration).borderRadius,
          AppRadii.fullAll,
        );
      }
      // 36-dp chip inside a 48-dp tap area.
      expect(tester.getSize(find.byType(Ink).first).height, 36);
      expect(
        tester.getSize(find.bySemanticsLabel('Physics')).height,
        greaterThanOrEqualTo(48),
      );
    });

    testWidgets('active filter chip removes its filter', (tester) async {
      var removed = false;
      await tester.pumpWidget(
        _app(
          AppActiveFilterChip(
            label: 'Physics',
            removeSemanticLabel: 'Remove filter: Physics',
            onRemove: () => removed = true,
          ),
        ),
      );
      await tester.tap(find.bySemanticsLabel('Remove filter: Physics'));
      expect(removed, isTrue);
    });

    testWidgets('filter button is a labelled pill matching the Sort control '
        '(G0-12)', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          Row(
            children: [
              AppFilterButton(
                label: 'Filter · 2',
                semanticLabel: 'Filter, 2 active',
                onTap: () => taps++,
              ),
              AppSortButton(
                label: 'Sort: Most relevant',
                semanticLabel: 'Sort: Most relevant. Change sort order',
                onTap: () {},
              ),
            ],
          ),
        ),
      );
      await tester.tap(find.bySemanticsLabel('Filter, 2 active'));
      expect(taps, 1);
      final inks = tester.widgetList<Ink>(find.byType(Ink)).toList();
      for (final ink in inks) {
        expect(
          (ink.decoration! as BoxDecoration).borderRadius,
          AppRadii.fullAll,
        );
      }
      expect(
        (inks.first.decoration! as BoxDecoration).color,
        AppColors.primarySoft,
      );
      expect(
        tester.getSize(find.byType(Ink).first).height,
        tester.getSize(find.byType(Ink).last).height,
        reason: 'Filter and Sort are the same height',
      );
    });

    testWidgets('sort control is a labelled pill', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          AppSortButton(
            label: 'Sort: Most relevant',
            semanticLabel: 'Sort: Most relevant. Change sort order',
            onTap: () => taps++,
          ),
        ),
      );
      await tester.tap(
        find.bySemanticsLabel('Sort: Most relevant. Change sort order'),
      );
      expect(taps, 1);
      final ink = tester.widget<Ink>(find.byType(Ink));
      expect((ink.decoration! as BoxDecoration).borderRadius, AppRadii.fullAll);
    });

    Widget segmented(ValueChanged<String> onChanged, String selected) =>
        AppSegmentedControl<String>(
          segments: const [
            AppSegment(value: 'teachers', label: 'Teachers'),
            AppSegment(value: 'centers', label: 'Centers'),
          ],
          selected: selected,
          onChanged: onChanged,
          semanticLabelBuilder: (label, position, count) =>
              '$label, tab, $position of $count',
        );
    Finder teachersTabFinder() =>
        find.bySemanticsLabel('Teachers, tab, 1 of 2');
    Finder centersTabFinder() => find.bySemanticsLabel('Centers, tab, 2 of 2');

    testWidgets('segmented control: tabs and selection, side by side', (
      tester,
    ) async {
      var selected = 'teachers';
      setPhoneScreen(tester, widthDp: 393);
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) => _app(
            segmented((value) => setState(() => selected = value), selected),
          ),
        ),
      );
      expect(
        _semantics(tester, teachersTabFinder()).flagsCollection.isSelected,
        Tristate.isTrue,
      );
      expect(
        tester.getRect(teachersTabFinder()).top,
        tester.getRect(centersTabFinder()).top,
      );
      expect(
        tester.getSize(teachersTabFinder()).height,
        greaterThanOrEqualTo(48),
      );

      await tester.tap(centersTabFinder());
      await tester.pump();
      expect(selected, 'centers');
      expect(
        _semantics(tester, centersTabFinder()).flagsCollection.isSelected,
        Tristate.isTrue,
      );
    });

    testWidgets('segmented control stacks instead of breaking words when a '
        'label does not fit (320 dp, 200%)', (tester) async {
      setPhoneScreen(tester, widthDp: 320, textScale: 2);
      await tester.pumpWidget(_app(segmented((_) {}, 'teachers')));
      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(centersTabFinder()).top,
        greaterThanOrEqualTo(tester.getRect(teachersTabFinder()).bottom),
      );
      // Each label stays on one line.
      final teachersText = tester.getSize(find.text('Teachers'));
      final centersText = tester.getSize(find.text('Centers'));
      expect(teachersText.height, centersText.height);
      expect(teachersText.height, lessThan(2 * 16 * 2));
      expect(
        tester.getSize(teachersTabFinder()).height,
        greaterThanOrEqualTo(48),
      );
    });

    testWidgets('subject tile uses the atom icon for Physics', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          AppSubjectTile(
            glyph: AppSubjectGlyph.physics,
            label: 'Physics',
            onTap: () => taps++,
          ),
        ),
      );
      expect(find.byType(AtomIcon), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Physics'));
      expect(taps, 1);
      expect(tester.getSize(find.byType(Ink)).height, greaterThanOrEqualTo(80));
    });
  });

  group('cards, rows, prices and badges', () {
    testWidgets('cards have the 1-dp border and the shared subtle shadow', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          AppCard(
            onTap: () => taps++,
            semanticLabel: 'Omar Nabil, Physics. Demo listing.',
            child: const Text('Omar Nabil'),
          ),
        ),
      );
      final decorated = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: find.byType(AppCard),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      expect(
        (decorated.decoration as BoxDecoration).boxShadow,
        AppShadows.subtle,
      );
      final material = tester.widget<Material>(
        find.descendant(
          of: find.byType(AppCard),
          matching: find.byType(Material),
        ),
      );
      final shape = material.shape! as RoundedRectangleBorder;
      expect(shape.side.color, AppColors.border);
      expect(shape.side.width, 1);
      expect(shape.borderRadius, AppRadii.mediumAll);

      final card = find.bySemanticsLabel('Omar Nabil, Physics. Demo listing.');
      expect(_semantics(tester, card).flagsCollection.isButton, isTrue);
      await tester.tap(card);
      expect(taps, 1);
    });

    testWidgets('prices keep the number with its currency', (tester) async {
      expect(priceAmountText('From EGP 1,250'), 'From EGP\u00A01,250');
      expect(priceAmountText('EGP 200'), 'EGP\u00A0200');
      expect(priceUnitText('/ session'), '/\u00A0session');
      await tester.pumpWidget(
        _app(
          const Column(
            children: [
              AppPriceTag(
                amount: 'EGP 200',
                unit: '/ session',
                semanticLabel: '200 Egyptian pounds per session',
              ),
              AppPriceBanner(
                amount: 'EGP 900',
                unit: '/ month',
                semanticLabel: 'Price: 900 Egyptian pounds per month',
              ),
            ],
          ),
        ),
      );
      expect(
        find.bySemanticsLabel('200 Egyptian pounds per session'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Price: 900 Egyptian pounds per month'),
        findsOneWidget,
      );
    });

    testWidgets('location card: chevron and label only when it opens '
        'something', (tester) async {
      await tester.pumpWidget(
        _app(
          Column(
            children: [
              AppLocationCard(
                icon: Icons.account_balance_outlined,
                title: 'Horizon Learning Center',
                details: const [
                  AppInfoRow(
                    icon: Icons.location_on_outlined,
                    text: 'Shoubra branch',
                  ),
                ],
                onTap: () {},
                semanticLabel: 'Open Horizon Learning Center, Shoubra branch',
              ),
              const AppLocationCard(
                icon: Icons.laptop_outlined,
                title: 'Online',
              ),
            ],
          ),
        ),
      );
      expect(find.byIcon(Icons.chevron_right), findsOneWidget);
      expect(
        find.bySemanticsLabel('Open Horizon Learning Center, Shoubra branch'),
        findsOneWidget,
      );
    });

    testWidgets('schedule rows and tiles', (tester) async {
      await tester.pumpWidget(
        _app(
          const Column(
            children: [
              AppScheduleList(
                rows: ['Sunday · 6:00–8:00 PM', 'Tuesday · 5:00–7:00 PM'],
              ),
              AppScheduleTile(
                title: 'Saturday · 2:00–4:00 PM',
                subtitle: 'Math · Ahmed Hossam',
              ),
            ],
          ),
        ),
      );
      expect(find.text('Sunday · 6:00–8:00 PM'), findsOneWidget);
      expect(find.byType(Divider), findsOneWidget);
      expect(find.text('Math · Ahmed Hossam'), findsOneWidget);
    });

    testWidgets('badges', (tester) async {
      await tester.pumpWidget(
        _app(
          const Wrap(
            children: [
              AppDemoBadge(label: 'Demo'),
              AppStatusBadge(label: 'In stock', tone: AppBadgeTone.success),
            ],
          ),
        ),
      );
      expect(find.text('Demo'), findsOneWidget);
      expect(find.text('In stock'), findsOneWidget);
    });
  });

  group('feedback', () {
    testWidgets('state views: full and compact, neutral and error', (
      tester,
    ) async {
      var retries = 0;
      await tester.pumpWidget(
        _app(
          SingleChildScrollView(
            child: Column(
              children: [
                AppStateView(
                  icon: Icons.error_outline,
                  tone: AppStateTone.error,
                  title: 'Something went wrong',
                  message: "We couldn't load this profile. Please try again.",
                  actionLabel: 'Try again',
                  onAction: () => retries++,
                ),
                const AppStateView(
                  compact: true,
                  icon: Icons.wifi_off,
                  title: "You're offline",
                  message: 'Check your connection and try again.',
                ),
              ],
            ),
          ),
        ),
      );
      final circles = find.descendant(
        of: find.byType(AppStateView),
        matching: find.byWidgetPredicate(
          (w) =>
              w is Container &&
              w.decoration is BoxDecoration &&
              (w.decoration! as BoxDecoration).shape == BoxShape.circle,
        ),
      );
      expect(tester.getSize(circles.first).width, 96);
      expect(tester.getSize(circles.last).width, 64);
      expect(
        (tester.widget<Container>(circles.first).decoration! as BoxDecoration)
            .color,
        AppColors.errorSoft,
      );
      expect(find.byType(AppCard), findsOneWidget, reason: 'compact = card');
      await tester.tap(find.text('Try again'));
      expect(retries, 1);
    });

    testWidgets('message banners: accent for semantic tones only', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const Column(
            children: [
              AppMessageBanner(message: "You're offline."),
              AppMessageBanner(
                message: "Couldn't refresh.",
                tone: AppBannerTone.error,
              ),
            ],
          ),
        ),
      );
      final accents = find.byWidgetPredicate(
        (w) => w is ColoredBox && w.color == AppColors.error,
      );
      expect(accents, findsOneWidget);
      expect(
        _semantics(
          tester,
          find.bySemanticsLabel("You're offline."),
        ).flagsCollection.isLiveRegion,
        isTrue,
      );
    });

    testWidgets('skeletons stay still with reduce motion and are hidden from '
        'screen readers', (tester) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: _app(
            const Column(
              children: [
                AppSkeleton(height: 112),
                AppLoadingIndicator(semanticLabel: 'Loading teachers'),
              ],
            ),
          ),
        ),
      );
      expect(tester.hasRunningAnimations, isTrue, reason: 'spinner only');
      final fade = tester.widget<FadeTransition>(
        find.descendant(
          of: find.byType(AppSkeleton),
          matching: find.byType(FadeTransition),
        ),
      );
      expect(fade.opacity.value, 1);
      expect(find.bySemanticsLabel('Loading teachers'), findsOneWidget);
    });
  });

  group('sheet and action bar', () {
    testWidgets('modal sheet: title, body, footer and close', (tester) async {
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showAppModalSheet<void>(
                context: context,
                title: 'Sort by',
                closeLabel: 'Close sort options',
                bodyBuilder: (_) => AppSheetOption(
                  label: 'Most relevant',
                  selected: true,
                  onTap: () {},
                ),
                footerBuilder: (_) => const Text('Footer'),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('Sort by'), findsOneWidget);
      expect(find.text('Footer'), findsOneWidget);
      expect(
        _semantics(
          tester,
          find.bySemanticsLabel('Most relevant'),
        ).flagsCollection.isChecked,
        CheckedState.isTrue,
      );
      await tester.tap(find.byTooltip('Close sort options'));
      await tester.pumpAndSettle();
      expect(find.text('Sort by'), findsNothing);
    });

    testWidgets('closing a sheet never hands the keyboard back to a text '
        'field (found on the emulator in sign-up)', (tester) async {
      final field = FocusNode();
      addTearDown(field.dispose);
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => Column(
              children: [
                TextField(focusNode: field),
                TextButton(
                  onPressed: () => showAppModalSheet<void>(
                    context: context,
                    title: 'Area',
                    closeLabel: 'Close',
                    bodyBuilder: (_) => const Text('Shoubra'),
                  ),
                  child: const Text('Choose area'),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.byType(TextField));
      await tester.pump();
      expect(field.hasFocus, isTrue);
      await tester.tap(find.text('Choose area'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(field.hasFocus, isFalse, reason: 'the keyboard would reopen');
    });

    // As on the teacher profile: a full-width sticky bar at the bottom.
    for (final (width, scale, sideBySide) in const [
      (393.0, 1.0, true),
      (360.0, 1.0, false),
      (393.0, 1.3, false),
    ]) {
      testWidgets('action bar at ${width.round()} dp, '
          '${(scale * 100).round()}% text: '
          '${sideBySide ? 'side by side' : 'stacked'}', (tester) async {
        setPhoneScreen(tester, widthDp: width, textScale: scale);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(
              body: SizedBox.expand(),
              bottomNavigationBar: AppActionBar(
                note: 'Demo listing: contact and directions are disabled.',
                primary: AppBarAction(
                  label: 'Contact teacher',
                  icon: Icons.sms_outlined,
                  onPressed: null,
                ),
                secondary: AppBarAction(
                  label: 'Directions',
                  icon: Icons.near_me_outlined,
                  onPressed: null,
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(
          find.text('Demo listing: contact and directions are disabled.'),
          findsOneWidget,
        );
        final primary = tester.getRect(find.byType(FilledButton));
        final secondary = tester.getRect(find.byType(OutlinedButton));
        expect(primary.top == secondary.top, sideBySide);
        // Labels never wrap inside a button: one line each.
        final lineHeight = tester.getSize(find.text('Directions')).height;
        expect(tester.getSize(find.text('Contact teacher')).height, lineHeight);
      });
    }

    testWidgets('action bar stacks when the labels would not fit side by '
        'side', (tester) async {
      setPhoneScreen(tester, widthDp: 393);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: SizedBox.expand(),
            bottomNavigationBar: AppActionBar(
              primary: AppBarAction(
                label: 'Contact Horizon Learning Center',
                icon: Icons.sms_outlined,
                onPressed: null,
              ),
              secondary: AppBarAction(
                label: 'Directions',
                icon: Icons.near_me_outlined,
                onPressed: null,
              ),
            ),
          ),
        ),
      );
      final primary = tester.getRect(find.byType(FilledButton));
      final secondary = tester.getRect(find.byType(OutlinedButton));
      expect(secondary.top, greaterThan(primary.bottom));
    });
  });

  testWidgets('pressable areas activate with the keyboard', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _app(
        AppChoiceChip(label: 'Physics', selected: false, onTap: () => taps++),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(taps, 1);
  });
}
