import 'dart:ui' show CheckedState;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/section_state.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia/design_system/widgets/app_choice_sheet.dart';
import 'package:thanawia/design_system/widgets/app_listing_cards.dart';
import 'package:thanawia/design_system/widgets/app_loading.dart';
import 'package:thanawia/design_system/widgets/app_photo.dart';
import 'package:thanawia/design_system/widgets/app_price.dart';
import 'package:thanawia/design_system/widgets/app_section_view.dart';
import 'package:thanawia/design_system/widgets/app_selector.dart';

import '../helpers/app_fonts.dart';
import '../helpers/screen_size.dart';

Widget _app(Widget child) => MaterialApp(
  theme: AppTheme.light(),
  home: Scaffold(
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: child,
    ),
  ),
);

const _price200 = AppPriceValue(
  amount: 'EGP 200',
  unit: '/ session',
  semanticLabel: '200 Egyptian pounds per session',
);

AppTeacherGridCard _grid(
  String name, {
  String area = 'Shoubra, Cairo',
  AppPriceValue? price = _price200,
  bool fill = true,
  VoidCallback? onTap,
}) => AppTeacherGridCard(
  name: name,
  subject: 'Physics',
  areaLabel: area,
  price: price,
  demoLabel: 'Demo',
  semanticLabel: '$name, Physics. Demo listing.',
  fillHeight: fill,
  onTap: onTap ?? () {},
);

AppTeacherListCard _list({
  String? area = 'Shoubra, Cairo',
  String? mode = 'In-person & Online',
  String? online,
  AppPriceValue? price = _price200,
  VoidCallback? onTap,
}) => AppTeacherListCard(
  name: 'Ahmed Hossam',
  subject: 'Math',
  areaLabel: area,
  modeLabel: mode,
  onlineLabel: online,
  price: price,
  demoLabel: 'Demo',
  semanticLabel: 'Ahmed Hossam, Math. Demo listing.',
  onTap: onTap ?? () {},
);

void main() {
  setUpAll(loadBrandFonts);

  group('teacher grid card (Home)', () {
    testWidgets('cards in a row have equal heights and bottom-aligned prices', (
      tester,
    ) async {
      setPhoneScreen(tester, widthDp: 393);
      await tester.pumpWidget(
        _app(
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _grid('Omar Nabil')),
                const SizedBox(width: 16),
                Expanded(
                  child: _grid(
                    'Dr. Mohamed Abdelrahman Fouad Al-Sayed',
                    area: 'Shoubra El Kheima, Qalyubia · +2 more',
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final cards = find.byType(AppTeacherGridCard);
      expect(
        tester.getSize(cards.first).height,
        tester.getSize(cards.last).height,
      );
      final prices = find.text(priceAmountText('EGP 200'));
      expect(prices, findsNWidgets(2));
      expect(
        tester.getRect(prices.first).bottom,
        tester.getRect(prices.last).bottom,
        reason: 'prices line up at the bottom',
      );
    });

    testWidgets('on its own it is only as tall as its content', (tester) async {
      setPhoneScreen(tester, widthDp: 393);
      await tester.pumpWidget(_app(_grid('Omar Nabil', fill: false)));
      expect(tester.takeException(), isNull);
      // 4:3 photo at the full 361-dp width (≈ 271) plus the text block.
      final height = tester.getSize(find.byType(AppTeacherGridCard)).height;
      expect(height, greaterThan(361 * 3 / 4));
      expect(height, lessThan(500));
    });

    testWidgets(
      'the Demo badge sits on the photo, top-left with an 8-dp inset',
      (tester) async {
        setPhoneScreen(tester, widthDp: 393);
        await tester.pumpWidget(_app(_grid('Omar Nabil', fill: false)));
        final card = tester.getRect(find.byType(AppTeacherGridCard));
        final badge = tester.getRect(find.text('Demo'));
        expect(badge.left - card.left, greaterThanOrEqualTo(8));
        expect(badge.top - card.top, greaterThanOrEqualTo(8));
        expect(badge.top - card.top, lessThan(20));
      },
    );

    testWidgets('one tap target with one combined label', (tester) async {
      var taps = 0;
      setPhoneScreen(tester, widthDp: 393);
      await tester.pumpWidget(
        _app(_grid('Omar Nabil', fill: false, onTap: () => taps++)),
      );
      final card = find.bySemanticsLabel('Omar Nabil, Physics. Demo listing.');
      expect(card, findsOneWidget);
      await tester.tap(card);
      expect(taps, 1);
    });

    testWidgets('no price: nothing is invented', (tester) async {
      setPhoneScreen(tester, widthDp: 393);
      await tester.pumpWidget(
        _app(_grid('Omar Nabil', price: null, fill: false)),
      );
      expect(find.textContaining('EGP'), findsNothing);
    });
  });

  group('teacher list card (Explore)', () {
    testWidgets('photo beside the text, 112 dp, at 393 dp / 100%', (
      tester,
    ) async {
      setPhoneScreen(tester, widthDp: 393);
      await tester.pumpWidget(_app(_list()));
      final photo = tester.getRect(find.byType(AppPhotoPlaceholder));
      final name = tester.getRect(find.text('Ahmed Hossam'));
      expect(name.left, greaterThan(photo.right), reason: 'side by side');
      final photoBox = tester.getSize(
        find
            .ancestor(
              of: find.byType(AppPhotoPlaceholder),
              matching: find.byType(SizedBox),
            )
            .first,
      );
      expect(photoBox, const Size(112, 112));
    });

    testWidgets('photos shrink to 88 dp at 130% text', (tester) async {
      setPhoneScreen(tester, widthDp: 393, textScale: 1.3);
      await tester.pumpWidget(_app(_list()));
      final photoBox = tester.getSize(
        find
            .ancestor(
              of: find.byType(AppPhotoPlaceholder),
              matching: find.byType(SizedBox),
            )
            .first,
      );
      expect(photoBox, const Size(88, 88));
    });

    testWidgets('the photo moves above the text when the text column would be '
        'narrower than 160 dp × text scale (§7.8)', (tester) async {
      setPhoneScreen(tester, widthDp: 320, textScale: 2);
      await tester.pumpWidget(_app(_list()));
      expect(tester.takeException(), isNull);
      final photo = tester.getRect(find.byType(AppPhotoPlaceholder));
      final name = tester.getRect(find.text('Ahmed Hossam'));
      expect(name.top, greaterThanOrEqualTo(photo.bottom));
    });

    testWidgets(
      'only online classes match: one "Online" row, no area or mode',
      (tester) async {
        setPhoneScreen(tester, widthDp: 393);
        await tester.pumpWidget(
          _app(_list(area: null, mode: null, online: 'Online')),
        );
        expect(find.text('Online'), findsOneWidget);
        expect(find.byIcon(Icons.laptop_outlined), findsOneWidget);
        expect(find.byIcon(Icons.location_on_outlined), findsNothing);
        expect(find.text('In-person & Online'), findsNothing);
      },
    );

    testWidgets('the Demo badge sits inline after the name', (tester) async {
      setPhoneScreen(tester, widthDp: 393);
      await tester.pumpWidget(_app(_list()));
      final name = tester.getRect(find.text('Ahmed Hossam'));
      final badge = tester.getRect(find.text('Demo'));
      expect(badge.left, greaterThan(name.right));
      expect((badge.center.dy - name.center.dy).abs(), lessThan(12));
    });
  });

  group('teacher row card (Center profile)', () {
    testWidgets(
      'photo 88 × 64, chevron, price omitted when not verified (T-4)',
      (tester) async {
        setPhoneScreen(tester, widthDp: 393);
        await tester.pumpWidget(
          _app(
            Column(
              children: [
                AppTeacherRowCard(
                  name: 'Omar Nabil',
                  subject: 'Physics',
                  price: _price200,
                  demoLabel: 'Demo',
                  semanticLabel: 'Omar Nabil, Physics. Demo listing.',
                  onTap: () {},
                ),
                AppTeacherRowCard(
                  name: 'Ahmed Hossam',
                  subject: 'Math',
                  demoLabel: 'Demo',
                  semanticLabel: 'Ahmed Hossam, Math. Demo listing.',
                  onTap: () {},
                ),
              ],
            ),
          ),
        );
        expect(find.byIcon(Icons.chevron_right), findsNWidgets(2));
        expect(find.textContaining('EGP'), findsOneWidget);
        final photo = tester.getSize(
          find
              .ancestor(
                of: find.byType(AppPhotoPlaceholder).first,
                matching: find.byType(SizedBox),
              )
              .first,
        );
        expect(photo, const Size(88, 64));
      },
    );
  });

  testWidgets('row card at 320 dp / 200%: photo above, no chevron, the price '
      'is not split mid-number', (tester) async {
    setPhoneScreen(tester, widthDp: 320, textScale: 2);
    await tester.pumpWidget(
      _app(
        AppTeacherRowCard(
          name: 'Mariam Adel',
          subject: 'English',
          price: const AppPriceValue(
            amount: 'From EGP 200',
            unit: '/ session',
            semanticLabel: 'from 200 Egyptian pounds per session',
          ),
          demoLabel: 'Demo',
          semanticLabel: 'Mariam Adel, English. Demo listing.',
          onTap: () {},
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.chevron_right), findsNothing);
    // One line for the whole amount: its height is a single text line.
    final amount = find.textContaining('EGP');
    final lineHeight = tester.getSize(find.text('English')).height;
    expect(tester.getSize(amount).height, lessThan(lineHeight * 2.2));
    expect(tester.getSize(amount).width, lessThan(320.0));
  });

  group('center cards', () {
    testWidgets('cover card: 3:1 cover, branch line, Demo badge on the cover', (
      tester,
    ) async {
      setPhoneScreen(tester, widthDp: 393);
      await tester.pumpWidget(
        _app(
          AppCenterCoverCard(
            name: 'Horizon Learning Center',
            branchLine: 'Shoubra branch · 2 branches',
            demoLabel: 'Demo',
            semanticLabel: 'Horizon Learning Center. Demo listing.',
            onTap: () {},
          ),
        ),
      );
      expect(find.text('Shoubra branch · 2 branches'), findsOneWidget);
      final cover = tester.getSize(
        find.descendant(
          of: find.byType(AppCenterCoverCard),
          matching: find.byType(AspectRatio),
        ),
      );
      expect(cover.width / cover.height, closeTo(3, 0.01));
    });

    testWidgets('list card: area, branch count and subjects', (tester) async {
      setPhoneScreen(tester, widthDp: 393);
      await tester.pumpWidget(
        _app(
          AppCenterListCard(
            name: 'Horizon Learning Center',
            areaLabel: 'Shoubra, Cairo · +1 more',
            branchCountLabel: '2 branches',
            subjectsLine: 'Physics · Math · English',
            demoLabel: 'Demo',
            semanticLabel: 'Horizon Learning Center. Demo listing.',
            onTap: () {},
          ),
        ),
      );
      expect(find.text('Shoubra, Cairo · +1 more'), findsOneWidget);
      expect(find.text('2 branches'), findsOneWidget);
      expect(find.text('Physics · Math · English'), findsOneWidget);
    });
  });

  group('skeletons', () {
    testWidgets('are announced once and hidden from screen readers', (
      tester,
    ) async {
      setPhoneScreen(tester, widthDp: 393);
      await tester.pumpWidget(
        _app(
          const AppLoadingRegion(
            semanticLabel: 'Loading teachers',
            child: Column(
              children: [
                AppTeacherGridCardSkeleton(),
                AppListCardSkeleton(),
                AppCoverCardSkeleton(),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.bySemanticsLabel('Loading teachers'), findsOneWidget);
    });
  });

  group('branch / location selector', () {
    AppSelectorField selector({
      String label = 'Branch',
      String value = 'Shoubra branch',
      bool placeholder = false,
      VoidCallback? onTap,
    }) => AppSelectorField(
      label: label,
      value: value,
      isPlaceholder: placeholder,
      semanticLabel: '$label: $value. Double-tap to change.',
      onTap: onTap,
    );

    testWidgets('value beside the label with a chevron, 48 dp high', (
      tester,
    ) async {
      var taps = 0;
      setPhoneScreen(tester, widthDp: 393);
      await tester.pumpWidget(_app(selector(onTap: () => taps++)));
      final label = tester.getRect(find.text('Branch'));
      final value = tester.getRect(find.text('Shoubra branch'));
      expect(value.left, greaterThan(label.right));
      expect(find.byIcon(Icons.expand_more), findsOneWidget);
      expect(
        tester.getSize(find.byType(AppSelectorField)).height,
        greaterThanOrEqualTo(48),
      );
      await tester.tap(
        find.bySemanticsLabel('Branch: Shoubra branch. Double-tap to change.'),
      );
      expect(taps, 1);
    });

    testWidgets('the value moves below the label when less than 160 dp × text '
        'scale is left beside it (T-2)', (tester) async {
      setPhoneScreen(tester, widthDp: 320, textScale: 2);
      await tester.pumpWidget(
        _app(
          selector(
            label: 'Location',
            value: 'Shoubra branch · Horizon Learning Center',
            onTap: () {},
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final label = tester.getRect(find.text('Location'));
      final value = tester.getRect(
        find.text('Shoubra branch · Horizon Learning Center'),
      );
      expect(value.top, greaterThanOrEqualTo(label.bottom));
    });

    testWidgets('the value is never truncated', (tester) async {
      setPhoneScreen(tester, widthDp: 360);
      await tester.pumpWidget(
        _app(
          selector(
            value:
                'A very long branch name that needs several lines to be read '
                'in full',
            onTap: () {},
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final text = tester.widget<Text>(find.textContaining('A very long'));
      expect(text.overflow, isNull);
      expect(text.maxLines, isNull);
    });

    testWidgets('placeholder text for "no branch selected" (C-5)', (
      tester,
    ) async {
      setPhoneScreen(tester, widthDp: 393);
      await tester.pumpWidget(
        _app(
          selector(value: 'Choose a branch', placeholder: true, onTap: () {}),
        ),
      );
      expect(find.text('Choose a branch'), findsOneWidget);
    });

    testWidgets('with one branch it is static: no chevron, not tappable', (
      tester,
    ) async {
      setPhoneScreen(tester, widthDp: 393);
      await tester.pumpWidget(_app(selector()));
      expect(find.byIcon(Icons.expand_more), findsNothing);
      expect(find.byType(InkWell), findsNothing);
      expect(find.text('Shoubra branch'), findsOneWidget);
    });
  });

  group('choice sheet', () {
    Widget host(void Function(String?) onResult, {String? selected = 'a'}) =>
        _app(
          Builder(
            builder: (context) => TextButton(
              onPressed: () async => onResult(
                await showAppChoiceSheet<String>(
                  context: context,
                  title: 'Choose a branch',
                  closeLabel: 'Close branch options',
                  selected: selected,
                  options: const [
                    AppChoiceOption(
                      value: 'a',
                      label: 'Shoubra branch',
                      subtitle: 'Shoubra, Cairo',
                      icon: Icons.account_balance_outlined,
                    ),
                    AppChoiceOption(
                      value: 'b',
                      label: 'Ain Shams branch',
                      subtitle: 'Ain Shams, Cairo',
                      icon: Icons.account_balance_outlined,
                    ),
                  ],
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        );

    testWidgets('choosing a row closes the sheet and returns its value', (
      tester,
    ) async {
      setPhoneScreen(tester, widthDp: 393);
      String? result = 'unset';
      await tester.pumpWidget(host((value) => result = value));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('Choose a branch'), findsOneWidget);
      await tester.tap(find.text('Ain Shams branch'));
      await tester.pumpAndSettle();
      expect(result, 'b');
      expect(find.text('Choose a branch'), findsNothing);
    });

    testWidgets('the selected row shows a check and is announced as checked', (
      tester,
    ) async {
      setPhoneScreen(tester, widthDp: 393);
      await tester.pumpWidget(host((_) {}));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.check), findsOneWidget);
      final data = tester
          .getSemantics(find.bySemanticsLabel(RegExp('Shoubra branch')))
          .getSemanticsData();
      expect(data.flagsCollection.isChecked, CheckedState.isTrue);
    });

    testWidgets('with nothing selected no row is pre-checked (C-5)', (
      tester,
    ) async {
      setPhoneScreen(tester, widthDp: 393);
      await tester.pumpWidget(host((_) {}, selected: null));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.check), findsNothing);
    });

    testWidgets('close returns null so the current choice is kept', (
      tester,
    ) async {
      setPhoneScreen(tester, widthDp: 393);
      String? result = 'unset';
      await tester.pumpWidget(host((value) => result = value));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Close branch options'));
      await tester.pumpAndSettle();
      expect(result, isNull);
    });
  });

  group('AppSectionView', () {
    Widget view(SectionState<List<int>> state) => _app(
      AppSectionView<List<int>>(
        state: state,
        loading: (_) => const Text('loading'),
        empty: (_) => const Text('empty'),
        error: (_, failure) =>
            Text(failure is OfflineFailure ? 'offline' : 'error'),
        data: (_, value) => Text('data ${value.length}'),
      ),
    );

    testWidgets('shows the builder for each state', (tester) async {
      setPhoneScreen(tester, widthDp: 393);
      const cases = <(SectionState<List<int>>, String)>[
        (SectionLoading(), 'loading'),
        (SectionEmpty(), 'empty'),
        (SectionError(OfflineFailure()), 'offline'),
        (SectionError(UnexpectedFailure()), 'error'),
        (SectionData([1, 2]), 'data 2'),
      ];
      for (final (state, text) in cases) {
        await tester.pumpWidget(view(state));
        expect(find.text(text), findsOneWidget, reason: '$state');
      }
    });
  });
}
