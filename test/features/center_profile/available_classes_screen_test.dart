import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_profile_repository.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/design_system/widgets/app_action_bar.dart';
import 'package:thanawia/design_system/widgets/app_listing_cards.dart';
import 'package:thanawia/design_system/widgets/app_offering_card.dart';
import 'package:thanawia/design_system/widgets/app_rows.dart';
import 'package:thanawia/design_system/widgets/app_selector.dart';
import 'package:thanawia/features/teacher_profile/presentation/teacher_profile_screen.dart';
import 'package:thanawia/routing/app_router.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/app_harness.dart';
import '../../helpers/profile_fixtures.dart';
import '../../helpers/screen_size.dart';

// "Available classes" and the opening-information row on the Center profile
// (F8, approved 19 Nov 2026, built in Step 5.5): one card per offering, three
// shown, the Teachers and Weekly schedule sections unchanged beside it, and every
// branch-specific value replaced together when the branch changes. Opening
// information is verified with test fixtures only (F8-7).

const _shoubra = StudentPreferences(
  areaId: DemoIds.shoubra,
  gradeId: DemoIds.secondary3,
);

const _openingText = 'Open Saturday to Thursday, 4:00–9:00 PM';

class _CustomCenters extends ConfigurableListings {
  _CustomCenters(this.centers) : super(demoListings());

  final Map<CenterId, CenterProfile> centers;

  @override
  Future<Result<CenterProfile>> centerProfile(CenterId id) async {
    final profile = centers[id];
    return profile == null ? super.centerProfile(id) : Ok(profile);
  }
}

Future<ProviderContainer> _open(
  WidgetTester tester, {
  CenterId center = DemoIds.horizon,
  String? branch,
  double width = 393,
  double height = 1400,
  double textScale = 1,
  ConfigurableListings? listings,
}) async {
  setPhoneScreen(
    tester,
    widthDp: width,
    heightDp: height,
    textScale: textScale,
  );
  final container = await startThanawia(
    tester,
    overrides: demoOverrides(
      listings: listings ?? ConfigurableListings(demoListings()),
      profile: DemoProfileRepository(initial: _shoubra),
    ),
  );
  unawaited(
    container
        .read(appRouterProvider)
        .push(RoutePaths.center(center.value, branch: branch)),
  );
  await tester.pumpAndSettle();
  return container;
}

String _uri(ProviderContainer container) =>
    container.read(appRouterProvider).state.uri.toString();

Finder get _cards => find.byType(AppOfferingCard);
Finder get _rows => find.byType(AppTeacherRowCard);
Finder get _tiles => find.byType(AppScheduleTile);
Finder _link(String label) => find.widgetWithText(TextButton, label);

Future<void> _switchTo(WidgetTester tester, String branchName) async {
  await tester.ensureVisible(find.byType(AppSelectorField));
  await tester.pumpAndSettle();
  await tester.tap(find.byType(AppSelectorField));
  await tester.pumpAndSettle();
  await tester.tap(find.text(branchName).last);
  await tester.pumpAndSettle();
}

Future<void> _tapLink(WidgetTester tester, String label) async {
  await tester.ensureVisible(_link(label));
  await tester.pumpAndSettle();
  await tester.tap(_link(label));
  await tester.pumpAndSettle();
}

List<String> _captureAnnouncements(WidgetTester tester) {
  final messages = <String>[];
  tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<dynamic>(
    SystemChannels.accessibility,
    (message) async {
      if (message is Map && message['type'] == 'announce') {
        final data = message['data'];
        if (data is Map) messages.add(data['message'] as String);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger
        .setMockDecodedMessageHandler<dynamic>(
          SystemChannels.accessibility,
          null,
        ),
  );
  return messages;
}

/// A real center with two verified branches, "With hours" (opening text) and
/// "No hours" (none).
CenterProfile _twoBranches({
  bool verifiedWithHours = true,
  bool offerings = true,
}) => centerProfileFixture(
  branches: [
    branchProfileFixture(
      branch: branchFixture(
        id: 'with',
        name: 'With hours',
        openingInformation: _openingText,
        verification: verifiedWithHours ? verifiedNov10 : null,
      ),
      teachers: offerings
          ? [
              branchTeacherFixture(
                offerings: [
                  offeringFixture(id: 'o1', price: priceFixture(300)),
                ],
              ),
            ]
          : const [],
    ),
    branchProfileFixture(
      branch: branchFixture(
        id: 'without',
        name: 'No hours',
        sortOrder: 2,
        verification: verifiedNov10,
      ),
      teachers: [
        branchTeacherFixture(
          offerings: [
            offeringFixture(
              id: 'o2',
              price: priceFixture(150),
              slots: [slotFixture()],
            ),
          ],
        ),
      ],
    ),
  ],
);

const _fixtureCenter = CenterId('c');

void main() {
  setUpAll(loadBrandFonts);

  group('the section (F8 §4)', () {
    testWidgets('sits between Teachers and Weekly schedule, with its heading', (
      tester,
    ) async {
      await _open(tester);
      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(find.text('Available classes'), findsOneWidget);
      expect(
        top('Teachers at this branch'),
        lessThan(top('Available classes')),
      );
      expect(top('Available classes'), lessThan(top('Weekly schedule')));
    });

    testWidgets('three cards and "See all (4)"; it expands in place', (
      tester,
    ) async {
      await _open(tester);
      expect(_cards, findsNWidgets(3));
      expect(_link('See all (4)'), findsOneWidget);
      expect(find.text('Math'), findsNothing, reason: 'the fourth is folded');

      await _tapLink(tester, 'See all (4)');
      expect(_cards, findsNWidgets(4));
      expect(_link('Show fewer'), findsNWidgets(1));
      expect(
        find.descendant(of: _cards, matching: find.text('Ahmed Hossam')),
        findsOneWidget,
      );

      await _tapLink(tester, 'Show fewer');
      expect(_cards, findsNWidgets(3));
    });

    testWidgets('a card has the teacher, subject, grades, group, slots, price '
        'and date of its own offering', (tester) async {
      await _open(tester);
      Finder inCard(int index, Finder f) =>
          find.descendant(of: _cards.at(index), matching: f);

      // Omar: no group line.
      expect(inCard(0, find.text('Omar Nabil')), findsOneWidget);
      expect(inCard(0, find.text('Demo')), findsOneWidget);
      expect(inCard(0, find.text('Physics')), findsOneWidget);
      expect(inCard(0, find.text('Secondary 2 & 3')), findsOneWidget);
      expect(inCard(0, find.text('Sunday · 6:00–8:00 PM')), findsOneWidget);
      expect(inCard(0, find.text('Tuesday · 5:00–7:00 PM')), findsOneWidget);
      expect(
        inCard(0, find.text('Schedule and price last verified 10 Nov 2026')),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.groups_outlined), findsNWidgets(2));

      // Mariam's two groups.
      expect(inCard(1, find.text('Regular group')), findsOneWidget);
      expect(inCard(1, find.text('Monday · 5:00–7:00 PM')), findsOneWidget);
      expect(inCard(2, find.text('Revision group')), findsOneWidget);
      expect(inCard(2, find.text('Secondary 3')), findsOneWidget);
      expect(inCard(2, find.text('Wednesday · 6:00–8:00 PM')), findsOneWidget);
      expect(inCard(2, find.text('Monday · 5:00–7:00 PM')), findsNothing);
    });

    testWidgets('a card opens the teacher on this branch, and back returns '
        'to the same branch', (tester) async {
      final container = await _open(tester);
      await tester.tap(_cards.first);
      await tester.pumpAndSettle();
      expect(find.byType(TeacherProfileScreen), findsOneWidget);
      expect(
        _uri(container),
        '/teachers/${DemoIds.omar.value}'
        '?location=${DemoIds.horizonShoubra.value}',
      );
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Shoubra branch'), findsWidgets);
      expect(_cards, findsNWidgets(3));
    });

    testWidgets('every card is one tap target of at least 48 dp', (
      tester,
    ) async {
      await _open(tester);
      for (var i = 0; i < 3; i++) {
        expect(tester.getSize(_cards.at(i)).height, greaterThanOrEqualTo(48));
      }
    });
  });

  group('switching branches replaces everything (F8 §6, FR-1)', () {
    testWidgets('Ain Shams: one card, no "See all", announced', (tester) async {
      final announcements = _captureAnnouncements(tester);
      await _open(tester);
      await _switchTo(tester, 'Ain Shams branch');
      expect(_cards, findsOneWidget);
      expect(_link('See all (4)'), findsNothing);
      expect(
        find.descendant(
          of: _cards,
          matching: find.text('Saturday · 2:00–4:00 PM'),
        ),
        findsOneWidget,
      );
      expect(find.text('Omar Nabil'), findsNothing);
      expect(find.text('Revision group'), findsNothing);
      expect(announcements, [
        'Showing classes, teachers and schedule for Ain Shams branch',
      ]);
    });

    testWidgets('and back: the list is folded again, nothing remains', (
      tester,
    ) async {
      await _open(tester);
      await _tapLink(tester, 'See all (4)');
      expect(_cards, findsNWidgets(4));
      await _switchTo(tester, 'Ain Shams branch');
      await _switchTo(tester, 'Shoubra branch');
      expect(_cards, findsNWidgets(3));
      expect(_link('See all (4)'), findsOneWidget);
      expect(
        find.descendant(of: _cards, matching: find.text('Ahmed Hossam')),
        findsNothing,
      );
    });

    testWidgets('opening on Ain Shams shows its class only', (tester) async {
      await _open(tester, branch: DemoIds.horizonAinShams.value);
      expect(_cards, findsOneWidget);
      expect(find.text('Available classes'), findsOneWidget);
    });
  });

  group('Teachers and Weekly schedule are unchanged (F8-6, §5)', () {
    testWidgets('a teacher row shows only name, subject and price', (
      tester,
    ) async {
      await _open(tester);
      expect(_rows, findsNWidgets(2));
      for (final grade in ['Secondary 2 & 3', 'Secondary 3', 'Secondary 1–3']) {
        expect(
          find.descendant(of: _rows, matching: find.text(grade)),
          findsNothing,
        );
      }
      expect(
        find.descendant(of: _rows, matching: find.text('Regular group')),
        findsNothing,
      );
      expect(find.byIcon(Icons.school_outlined), findsNWidgets(3));
      expect(
        find.descendant(
          of: _rows,
          matching: find.byIcon(Icons.school_outlined),
        ),
        findsNothing,
      );
    });

    testWidgets('a schedule tile shows only day, time, subject and teacher', (
      tester,
    ) async {
      await _open(tester);
      expect(_tiles, findsNWidgets(5));
      for (final text in ['EGP', 'Secondary', 'verified']) {
        expect(
          find.descendant(of: _tiles, matching: find.textContaining(text)),
          findsNothing,
          reason: text,
        );
      }
    });

    testWidgets('three headings, each its own section', (tester) async {
      await _open(tester);
      for (final heading in [
        'Teachers at this branch',
        'Available classes',
        'Weekly schedule',
      ]) {
        expect(find.text(heading), findsOneWidget, reason: heading);
      }
    });
  });

  group('the empty state (F8 §4.5)', () {
    testWidgets('no offering at the branch', (tester) async {
      await _open(
        tester,
        center: _fixtureCenter,
        listings: _CustomCenters({
          _fixtureCenter: _twoBranches(offerings: false),
        }),
      );
      expect(find.text('Available classes'), findsOneWidget);
      expect(find.text('No classes listed at this branch yet'), findsOneWidget);
      expect(
        find.text("We're adding verified classes for this branch."),
        findsOneWidget,
      );
      expect(_cards, findsNothing);
      expect(_link('See all (0)'), findsNothing);
    });

    testWidgets('a branch that is gone shows none of the new content (C-5)', (
      tester,
    ) async {
      await _open(tester, branch: 'removed-branch');
      expect(find.textContaining('no longer available'), findsOneWidget);
      expect(find.text('Available classes'), findsNothing);
      expect(_cards, findsNothing);
      expect(find.text(_openingText), findsNothing);
    });
  });

  group('opening information, with fixtures only (F8-7, §3)', () {
    Future<void> openFixture(
      WidgetTester tester, {
      bool verified = true,
      String? branch,
      double width = 393,
      double textScale = 1,
    }) => _open(
      tester,
      center: _fixtureCenter,
      branch: branch,
      width: width,
      textScale: textScale,
      listings: _CustomCenters({
        _fixtureCenter: _twoBranches(verifiedWithHours: verified),
      }),
    );

    testWidgets('a verified branch shows it, exactly as recorded, under the '
        'address', (tester) async {
      await openFixture(tester, branch: 'with');
      expect(find.text(_openingText), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('12 Example St')).dy,
        lessThan(tester.getTopLeft(find.text(_openingText)).dy),
      );
      expect(
        tester.getTopLeft(find.text(_openingText)).dy,
        lessThan(tester.getTopLeft(find.text('Teachers at this branch')).dy),
      );
    });

    testWidgets('it is spoken as "Opening information: …"', (tester) async {
      final handle = tester.ensureSemantics();
      await openFixture(tester, branch: 'with');
      expect(
        find.bySemanticsLabel('Opening information: $_openingText'),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('an unverified branch hides it completely', (tester) async {
      await openFixture(tester, verified: false, branch: 'with');
      expect(find.text(_openingText), findsNothing);
      expect(find.byIcon(Icons.schedule_outlined), findsNothing);
    });

    testWidgets('switching to a branch without it removes the row, and back '
        'brings it', (tester) async {
      await openFixture(tester, branch: 'with');
      expect(find.text(_openingText), findsOneWidget);
      await _switchTo(tester, 'No hours');
      expect(find.text(_openingText), findsNothing);
      expect(find.byIcon(Icons.schedule_outlined), findsNothing);
      expect(_cards, findsOneWidget);
      await _switchTo(tester, 'With hours');
      expect(find.text(_openingText), findsOneWidget);
    });

    for (final (width, scale) in [(393.0, 1.0), (360.0, 1.3), (320.0, 2.0)]) {
      testWidgets(
        'it wraps and never overflows at $width dp, ${scale * 100}%',
        (tester) async {
          await openFixture(
            tester,
            branch: 'with',
            width: width,
            textScale: scale,
          );
          expect(tester.takeException(), isNull);
          final text = tester.widget<Text>(find.text(_openingText));
          expect(text.overflow, isNot(TextOverflow.ellipsis));
          expect(text.maxLines, isNull);
        },
      );
    }

    testWidgets('the running demo shows no opening-information row on either '
        'branch (F8-7)', (tester) async {
      await _open(tester);
      expect(find.byIcon(Icons.schedule_outlined), findsNothing);
      await _switchTo(tester, 'Ain Shams branch');
      expect(find.byIcon(Icons.schedule_outlined), findsNothing);
    });
  });

  group('card states (T-4)', () {
    testWidgets('an unverified price says "Price not available"', (
      tester,
    ) async {
      await _open(
        tester,
        center: _fixtureCenter,
        listings: _CustomCenters({
          _fixtureCenter: centerProfileFixture(
            branches: [
              branchProfileFixture(
                branch: branchFixture(verification: verifiedNov10),
                teachers: [
                  branchTeacherFixture(offerings: [offeringFixture(id: 'o')]),
                ],
              ),
            ],
          ),
        }),
      );
      expect(
        find.descendant(of: _cards, matching: find.text('Price not available')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _cards,
          matching: find.text('Last verified 10 Nov 2026'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('no current slot says "Schedule not available" and shows no '
        'price or date', (tester) async {
      await _open(
        tester,
        center: _fixtureCenter,
        listings: _CustomCenters({
          _fixtureCenter: centerProfileFixture(
            branches: [
              branchProfileFixture(
                branch: branchFixture(verification: verifiedNov10),
                teachers: [
                  branchTeacherFixture(
                    offerings: [
                      offeringFixture(
                        id: 'o',
                        price: priceFixture(200),
                        slots: [],
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        }),
      );
      expect(
        find.descendant(
          of: _cards,
          matching: find.text('Schedule not available'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('EGP'), findsNothing);
      expect(
        find.descendant(of: _cards, matching: find.textContaining('verified')),
        findsNothing,
      );
    });
  });

  group('accessibility (F8 §8)', () {
    testWidgets('each card is one screen-reader item with the full sentence', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _open(tester);
      expect(
        find.bySemanticsLabel(
          'Mariam Adel, English, Secondary 3, Revision group, '
          'Wednesday 6:00 to 8:00 PM, 250 Egyptian pounds per session, '
          'Schedule and price last verified 8 Nov 2026. Demo listing.',
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('"See all" and "Show fewer" have their own spoken labels', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _open(tester);
      expect(
        find.bySemanticsLabel('See all 4 classes at this branch'),
        findsOneWidget,
      );
      await _tapLink(tester, 'See all (4)');
      expect(find.bySemanticsLabel('Show fewer classes'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('the heading is a heading', (tester) async {
      final handle = tester.ensureSemantics();
      await _open(tester);
      final node = tester.getSemantics(find.text('Available classes'));
      expect(node.flagsCollection.isHeader, isTrue);
      handle.dispose();
    });
  });

  group('layout (F8 §5.1, criterion 9)', () {
    for (final (width, scale) in [
      (393.0, 1.0),
      (393.0, 1.3),
      (393.0, 2.0),
      (360.0, 1.0),
      (360.0, 1.3),
      (360.0, 2.0),
      (320.0, 1.0),
      (320.0, 1.3),
      (320.0, 2.0),
    ]) {
      testWidgets('both lists expanded at $width dp, ${scale * 100}% text', (
        tester,
      ) async {
        await _open(tester, width: width, textScale: scale, height: 800);
        await _tapLink(tester, 'See all (4)');
        await _tapLink(tester, 'See all (3)');
        expect(tester.takeException(), isNull);
        expect(_cards, findsNWidgets(4));
        expect(_rows, findsNWidgets(3));

        // Every section is reachable by scrolling, and nothing scrolls sideways.
        final list = find.byType(ListView).first;
        for (var i = 0; i < 12; i++) {
          await tester.drag(list, const Offset(0, -600));
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
        expect(find.text('Weekly schedule'), findsOneWidget);
        expect(find.byType(AppActionBar), findsOneWidget);

        // Nothing is truncated: names, groups and slots wrap.
        for (final text in tester.widgetList<Text>(
          find.descendant(of: _cards, matching: find.byType(Text)),
        )) {
          expect(text.overflow, isNot(TextOverflow.ellipsis));
          expect(text.maxLines, isNull);
        }
        // No card is wider than the screen.
        for (var i = 0; i < 4; i++) {
          expect(tester.getSize(_cards.at(i)).width, lessThanOrEqualTo(width));
        }
      });
    }

    testWidgets('at 320 dp and 200% the bar ends the content, below every '
        'section', (tester) async {
      await _open(tester, width: 320, textScale: 2, height: 800);
      await _tapLink(tester, 'See all (4)');
      final list = find.byType(ListView).first;
      for (var i = 0; i < 14; i++) {
        await tester.drag(list, const Offset(0, -700));
        await tester.pumpAndSettle();
      }
      final bar = tester.getRect(find.byType(AppActionBar));
      final schedule = tester.getRect(find.text('Weekly schedule'));
      expect(bar.top, greaterThan(schedule.bottom));
      expect(tester.takeException(), isNull);
    });
  });
}
