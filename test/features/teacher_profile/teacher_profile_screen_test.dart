import 'dart:async';
import 'dart:ui' show CheckedState, ImageByteFormat, Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_profile_repository.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/models/branch.dart';
import 'package:thanawia/data/models/contact_channel.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/design_system/widgets/app_action_bar.dart';
import 'package:thanawia/design_system/widgets/app_action_sheet.dart';
import 'package:thanawia/design_system/widgets/app_bottom_navigation.dart';
import 'package:thanawia/design_system/widgets/app_detail_bar.dart';
import 'package:thanawia/design_system/widgets/app_loading.dart';
import 'package:thanawia/design_system/widgets/app_selector.dart';
import 'package:thanawia/features/center_profile/presentation/center_profile_screen.dart';
import 'package:thanawia/features/explore/presentation/explore_screen.dart';
import 'package:thanawia/features/home/presentation/home_screen.dart';
import 'package:thanawia/features/teacher_profile/presentation/teacher_profile_screen.dart';
import 'package:thanawia/routing/app_router.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/app_harness.dart';
import '../../helpers/fake_external_launcher.dart';
import '../../helpers/profile_fixtures.dart';
import '../../helpers/screen_size.dart';

// The teacher profile against the approved spec S07: content, location
// switching (FR-1), demo safety, every state, navigation, the action bar's
// placement (T-3) and layout at the approved sizes.

const _shoubra = StudentPreferences(
  areaId: DemoIds.shoubra,
  gradeId: DemoIds.secondary3,
);

/// Serves hand-built profiles for the cases the demo data cannot hold.
class _CustomProfiles extends ConfigurableListings {
  _CustomProfiles(this.profiles) : super(demoListings());

  final Map<TeacherId, TeacherProfile> profiles;

  @override
  Future<Result<TeacherProfile>> teacherProfile(TeacherId id) async {
    final profile = profiles[id];
    return profile == null ? super.teacherProfile(id) : Ok(profile);
  }
}

/// Starts the app and opens a teacher profile above the tabs.
Future<(ProviderContainer, ConfigurableListings)> openProfile(
  WidgetTester tester, {
  TeacherId teacher = DemoIds.omar,
  String? location,
  double width = 393,
  double height = 800,
  double textScale = 1,
  StudentPreferences preferences = _shoubra,
  ConfigurableListings? listings,
  Future<void>? hold,
  bool settle = true,
}) async {
  setPhoneScreen(
    tester,
    widthDp: width,
    heightDp: height,
    textScale: textScale,
  );
  final repository = listings ?? ConfigurableListings(demoListings());
  repository.hold ??= hold;
  final List<Override> overrides = demoOverrides(
    listings: repository,
    profile: DemoProfileRepository(initial: preferences),
  );
  final container = await startThanawia(
    tester,
    overrides: overrides,
    settle: settle,
  );
  unawaited(
    container
        .read(appRouterProvider)
        .push(RoutePaths.teacher(teacher.value, location: location)),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 50));
  }
  return (container, repository);
}

String _uri(ProviderContainer container) =>
    container.read(appRouterProvider).state.uri.toString();

Finder get _selector => find.byType(AppSelectorField);
Finder get _bar => find.byType(AppActionBar);
Finder get _contact => find.widgetWithText(FilledButton, 'Contact teacher');
Finder get _directions => find.widgetWithText(OutlinedButton, 'Directions');

/// The text of a price part, whether glued with non-breaking spaces or not.
Finder _text(String value) => find.byWidgetPredicate(
  (widget) =>
      widget is Text &&
      widget.data != null &&
      widget.data!.replaceAll(' ', ' ') == value,
);

/// Whether the action bar is fixed to the bottom (not part of the scrolling
/// content).
bool _barIsSticky(WidgetTester tester) =>
    _bar.evaluate().isNotEmpty &&
    find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(AppActionBar),
        )
        .evaluate()
        .isEmpty;

Future<void> _openSelector(WidgetTester tester) async {
  await tester.ensureVisible(_selector);
  await tester.pumpAndSettle();
  await tester.tap(_selector);
  await tester.pumpAndSettle();
}

Future<void> _choose(WidgetTester tester, String optionLabel) async {
  await tester.tap(find.text(optionLabel).last);
  await tester.pumpAndSettle();
}

Future<void> _scrollToEnd(WidgetTester tester) async {
  await tester.fling(find.byType(ListView).first, const Offset(0, -6000), 8000);
  await tester.pumpAndSettle();
}

/// Collects what is announced to screen readers.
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

void main() {
  setUpAll(loadBrandFonts);

  group('content (S07 §3, §4)', () {
    testWidgets(
      'Omar: photo, name, subtitle, about, location, schedule, price',
      (tester) async {
        await openProfile(tester);
        expect(find.byType(TeacherProfileScreen), findsOneWidget);
        expect(find.text('Omar Nabil'), findsOneWidget);
        expect(find.text('Demo'), findsOneWidget);
        expect(
          find.textContaining('Physics • Secondary 2 & 3'),
          findsOneWidget,
        );
        expect(find.text('About'), findsOneWidget);
        expect(find.textContaining('A physics teacher'), findsOneWidget);
        expect(find.text('Teaching locations (2)'), findsOneWidget);
        expect(find.text('Location'), findsOneWidget);
        expect(
          find.text('Shoubra branch · Horizon Learning Center'),
          findsOneWidget,
        );
        expect(find.text('Horizon Learning Center'), findsOneWidget);
        expect(find.text('Shoubra branch'), findsOneWidget);
        expect(find.text('Demo address · Shoubra, Cairo'), findsOneWidget);
        expect(find.text('In-person classes'), findsOneWidget);
        expect(find.text('Schedule'), findsOneWidget);
        expect(find.text('Sunday · 6:00–8:00 PM'), findsOneWidget);
        expect(find.text('Tuesday · 5:00–7:00 PM'), findsOneWidget);
        expect(_text('EGP 200'), findsOneWidget);
        expect(_text('/ session'), findsOneWidget);
        expect(
          find.text('Schedule and price last verified 10 Nov 2026'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'it opens above the tab bar: no bottom navigation, no title, no bookmark',
      (tester) async {
        await openProfile(tester);
        expect(find.byType(AppBottomNavigation), findsNothing);
        expect(find.byTooltip('Back'), findsOneWidget);
        expect(find.text('Teacher profile'), findsNothing);
        // Saved and favorites were removed from the product (RB-13).
        expect(find.byIcon(Icons.bookmark_border), findsNothing);
        expect(find.byIcon(Icons.bookmark), findsNothing);
        expect(find.byIcon(Icons.bookmark_outline), findsNothing);
      },
    );

    testWidgets('a teacher with one location: no selector and no count', (
      tester,
    ) async {
      await openProfile(tester, teacher: DemoIds.mariam);
      expect(find.text('Teaching locations'), findsOneWidget);
      expect(find.textContaining('Teaching locations ('), findsNothing);
      expect(_selector, findsNothing);
      expect(find.textContaining('Physics'), findsNothing);
      expect(find.textContaining('English • Secondary 1–3'), findsOneWidget);
    });

    testWidgets(
      'Mariam: two groups, each with its schedule and its own price',
      (tester) async {
        await openProfile(tester, teacher: DemoIds.mariam, height: 1400);
        expect(find.text('Regular group · Secondary 1–3'), findsOneWidget);
        expect(find.text('Revision group · Secondary 3'), findsOneWidget);
        expect(find.text('Monday · 5:00–7:00 PM'), findsOneWidget);
        expect(find.text('Wednesday · 6:00–8:00 PM'), findsOneWidget);
        expect(_text('EGP 200'), findsOneWidget);
        expect(_text('EGP 250'), findsOneWidget);
        expect(
          find.text('Schedule and price last verified 8 Nov 2026'),
          findsOneWidget,
        );
        // Each price follows its own schedule.
        final regular = tester.getRect(find.text('Monday · 5:00–7:00 PM'));
        final price200 = tester.getRect(_text('EGP 200'));
        final revision = tester.getRect(
          find.text('Revision group · Secondary 3'),
        );
        expect(price200.top, greaterThan(regular.bottom));
        expect(price200.bottom, lessThan(revision.top));
      },
    );

    testWidgets('the location card opens the center profile on that branch', (
      tester,
    ) async {
      final (container, _) = await openProfile(tester);
      await tester.ensureVisible(find.text('Horizon Learning Center'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Horizon Learning Center'));
      await tester.pumpAndSettle();
      expect(
        _uri(container),
        '/centers/${DemoIds.horizon.value}'
        '?branch=${DemoIds.horizonShoubra.value}',
      );
      expect(find.byType(CenterProfileScreen), findsOneWidget);
    });

    testWidgets('the Online card has no center link', (tester) async {
      final (container, _) = await openProfile(tester, location: 'online');
      await tester.tap(find.text('Online classes'));
      await tester.pumpAndSettle();
      expect(_uri(container), startsWith('/teachers/'));
      expect(find.byIcon(Icons.chevron_right), findsNothing);
    });

    testWidgets('heading, photo and price are labelled for screen readers', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await openProfile(tester, height: 1400);
      expect(
        tester
            .getSemantics(find.text('Omar Nabil'))
            .getSemanticsData()
            .flagsCollection
            .isHeader,
        isTrue,
      );
      for (final heading in ['About', 'Teaching locations (2)', 'Schedule']) {
        expect(
          tester
              .getSemantics(find.text(heading))
              .getSemanticsData()
              .flagsCollection
              .isHeader,
          isTrue,
          reason: heading,
        );
      }
      expect(find.bySemanticsLabel('Photo of Omar Nabil'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Price: 200 Egyptian pounds per session'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'Location: Horizon Learning Center, Shoubra branch. '
          'Double-tap to change.',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Open Horizon Learning Center, Shoubra branch'),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('screen-reader order (S07 §9)', () {
    testWidgets('every item is its own stop, not merged into one node', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await openProfile(tester, height: 1400);
      for (final text in [
        'Sunday · 6:00–8:00 PM',
        'Tuesday · 5:00–7:00 PM',
        'Schedule and price last verified 10 Nov 2026',
      ]) {
        expect(tester.getSemantics(find.text(text)).label, text, reason: text);
      }
      handle.dispose();
    });
  });

  group('which location opens (S07 §4.5, §6)', () {
    testWidgets('?location=online opens Online', (tester) async {
      await openProfile(tester, teacher: DemoIds.ahmed, location: 'online');
      expect(find.text('Online'), findsWidgets);
      expect(find.text('Online classes'), findsOneWidget);
      expect(find.text('Saturday · 8:00–9:30 PM'), findsOneWidget);
      expect(_text('EGP 900'), findsOneWidget);
      expect(_text('/ month'), findsOneWidget);
    });

    testWidgets('?location=<branch> opens that branch', (tester) async {
      await openProfile(
        tester,
        teacher: DemoIds.ahmed,
        location: DemoIds.horizonAinShams.value,
      );
      expect(find.text('Ain Shams branch'), findsOneWidget);
      expect(find.text('Saturday · 2:00–4:00 PM'), findsOneWidget);
    });

    testWidgets('with no link, the branch in the student\'s area', (
      tester,
    ) async {
      await openProfile(
        tester,
        teacher: DemoIds.ahmed,
        preferences: const StudentPreferences(
          areaId: DemoIds.ainShams,
          gradeId: DemoIds.secondary3,
        ),
      );
      expect(find.text('Ain Shams branch'), findsOneWidget);
    });

    testWidgets('from an Explore card: the location the card showed', (
      tester,
    ) async {
      setPhoneScreen(tester, widthDp: 393, heightDp: 1000);
      final container = await startThanawia(tester);
      container.read(appRouterProvider).go('/explore?subject=math');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ahmed Hossam'));
      await tester.pumpAndSettle();
      expect(find.byType(TeacherProfileScreen), findsOneWidget);
      expect(find.text('Shoubra branch'), findsOneWidget);
    });
  });

  group('choosing a location (S07 §4.8, FR-1)', () {
    testWidgets('the sheet lists the locations with the current one checked', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await openProfile(tester, teacher: DemoIds.ahmed);
      await _openSelector(tester);
      expect(find.text('Choose a location'), findsOneWidget);
      expect(find.text('Shoubra branch'), findsWidgets);
      expect(find.text('Ain Shams branch'), findsOneWidget);
      expect(find.text('Classes held online'), findsOneWidget);
      expect(find.byIcon(Icons.check), findsOneWidget);
      expect(
        tester
            .getSemantics(find.bySemanticsLabel(RegExp('Shoubra branch')).last)
            .flagsCollection
            .isChecked,
        CheckedState.isTrue,
      );
      handle.dispose();
    });

    testWidgets('choosing Online updates the whole screen, and announces it', (
      tester,
    ) async {
      final announcements = _captureAnnouncements(tester);
      await openProfile(tester, teacher: DemoIds.ahmed);
      expect(find.text('Tuesday · 4:00–6:00 PM'), findsOneWidget);
      expect(_text('EGP 250'), findsOneWidget);
      expect(
        find.text('Demo listing: contact and directions are disabled.'),
        findsOneWidget,
      );
      expect(_directions, findsOneWidget);

      await _openSelector(tester);
      await _choose(tester, 'Classes held online');

      expect(find.text('Choose a location'), findsNothing);
      expect(find.text('Online'), findsWidgets);
      expect(find.text('Online classes'), findsOneWidget);
      expect(find.text('Saturday · 8:00–9:30 PM'), findsOneWidget);
      expect(_text('EGP 900'), findsOneWidget);
      expect(_text('/ month'), findsOneWidget);
      // Nothing from the Shoubra branch is left behind.
      expect(find.text('Tuesday · 4:00–6:00 PM'), findsNothing);
      expect(find.text('Shoubra branch'), findsNothing);
      expect(find.text('Demo address · Shoubra, Cairo'), findsNothing);
      expect(_text('EGP 250'), findsNothing);
      expect(find.text('In-person classes'), findsNothing);
      expect(_directions, findsNothing);
      expect(find.text('Demo listing: contact is disabled.'), findsOneWidget);
      expect(
        find.text('Demo listing: contact and directions are disabled.'),
        findsNothing,
      );
      expect(announcements, ['Showing schedule and price for Online']);
    });

    testWidgets('every location of a teacher shows only its own data', (
      tester,
    ) async {
      await openProfile(tester, teacher: DemoIds.ahmed, height: 1000);
      final expectations =
          <String, (String branchRow, String slot, String price)>{
            'Ain Shams branch': (
              'Demo address · Ain Shams, Cairo',
              'Saturday · 2:00–4:00 PM',
              'EGP 250',
            ),
            'Classes held online': (
              'Online classes',
              'Saturday · 8:00–9:30 PM',
              'EGP 900',
            ),
            'Shoubra branch': (
              'Demo address · Shoubra, Cairo',
              'Tuesday · 4:00–6:00 PM',
              'EGP 250',
            ),
          };
      final allSlots = {
        'Saturday · 2:00–4:00 PM',
        'Saturday · 8:00–9:30 PM',
        'Tuesday · 4:00–6:00 PM',
      };
      for (final MapEntry(key: option, value: (row, slot, price))
          in expectations.entries) {
        await _openSelector(tester);
        // The option's subtitle names the location.
        await _choose(tester, option);
        expect(find.text(row), findsOneWidget, reason: option);
        expect(find.text(slot), findsOneWidget, reason: option);
        expect(_text(price), findsOneWidget, reason: option);
        for (final other in allSlots.difference({slot})) {
          expect(
            find.text(other),
            findsNothing,
            reason: '$option shows $other',
          );
        }
      }
    });

    testWidgets('closing the sheet keeps the current location', (tester) async {
      final announcements = _captureAnnouncements(tester);
      await openProfile(tester, teacher: DemoIds.ahmed);
      await _openSelector(tester);
      await tester.tap(find.byTooltip('Close location options'));
      await tester.pumpAndSettle();
      expect(find.text('Choose a location'), findsNothing);
      expect(find.text('Tuesday · 4:00–6:00 PM'), findsOneWidget);
      expect(announcements, isEmpty);
    });

    testWidgets('the scrim and Android back keep it too', (tester) async {
      await openProfile(tester, teacher: DemoIds.ahmed);
      await _openSelector(tester);
      await tester.tapAt(const Offset(200, 40));
      await tester.pumpAndSettle();
      expect(find.text('Choose a location'), findsNothing);
      await _openSelector(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Choose a location'), findsNothing);
      expect(find.byType(TeacherProfileScreen), findsOneWidget);
      expect(find.text('Tuesday · 4:00–6:00 PM'), findsOneWidget);
    });

    testWidgets('choosing the location already shown changes nothing', (
      tester,
    ) async {
      final announcements = _captureAnnouncements(tester);
      await openProfile(tester, teacher: DemoIds.ahmed);
      await _openSelector(tester);
      await tester.tap(find.text('Shoubra branch').last);
      await tester.pumpAndSettle();
      expect(announcements, isEmpty);
      expect(find.text('Tuesday · 4:00–6:00 PM'), findsOneWidget);
    });
  });

  group('demo listings: no contact, no directions (DS-1…DS-9)', () {
    testWidgets('both buttons are visible but disabled, with the note', (
      tester,
    ) async {
      await openProfile(tester);
      expect(_contact, findsOneWidget);
      expect(_directions, findsOneWidget);
      expect(tester.widget<FilledButton>(_contact).onPressed, isNull);
      expect(tester.widget<OutlinedButton>(_directions).onPressed, isNull);
      expect(
        find.text('Demo listing: contact and directions are disabled.'),
        findsOneWidget,
      );
    });

    testWidgets('tapping them does nothing', (tester) async {
      final (container, _) = await openProfile(tester);
      final before = _uri(container);
      await tester.tap(_contact, warnIfMissed: false);
      await tester.tap(_directions, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(_uri(container), before);
      expect(tester.takeException(), isNull);
      expect(find.text('Call'), findsNothing);
      expect(find.text('WhatsApp'), findsNothing);
    });

    testWidgets('the spoken labels say dimmed, and why', (tester) async {
      final handle = tester.ensureSemantics();
      await openProfile(tester);
      expect(
        find.bySemanticsLabel(
          'Contact teacher, dimmed. Demo listing: contact is disabled.',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'Directions, dimmed. Demo listing: directions are disabled.',
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('Online has no Directions button', (tester) async {
      await openProfile(tester, location: 'online');
      expect(_contact, findsOneWidget);
      expect(_directions, findsNothing);
      expect(find.text('Demo listing: contact is disabled.'), findsOneWidget);
    });

    testWidgets('no ratings, reviews or verification claims', (tester) async {
      await openProfile(tester);
      for (final word in [
        'rating',
        'review',
        'Verified',
        'Top teacher',
        'enrolled',
        'seats',
      ]) {
        expect(find.textContaining(word), findsNothing, reason: word);
      }
    });
  });

  group('missing and special information (S07 §4.6, §4.7, §4.9, §7)', () {
    const id = TeacherId('t');

    Future<void> openCustom(
      WidgetTester tester,
      TeacherProfile profile, {
      double width = 393,
      double height = 1200,
      double textScale = 1,
    }) async {
      await openProfile(
        tester,
        teacher: id,
        listings: _CustomProfiles({id: profile}),
        width: width,
        height: height,
        textScale: textScale,
      );
    }

    testWidgets('no schedule: "Schedule not available", no price, no line', (
      tester,
    ) async {
      final profile = realProfile(
        offerings: [
          Offering(
            id: const OfferingId('o'),
            teacherId: id,
            location: const BranchLocation(BranchId('b')),
            subjectId: const SubjectId('s'),
            gradeIds: const [GradeId('g')],
            price: priceFixture(300),
          ),
        ],
      );
      await openCustom(tester, profile);
      expect(find.text('Schedule not available'), findsOneWidget);
      expect(
        find.text("The schedule for this location hasn't been confirmed yet."),
        findsOneWidget,
      );
      expect(find.textContaining('EGP'), findsNothing);
      expect(find.text('Price not available'), findsNothing);
      expect(find.textContaining('verified'), findsNothing);
    });

    testWidgets(
      'an unverified price: "Price not available" and the generic line',
      (tester) async {
        final profile = realProfile(offerings: [offeringFixture(id: 'o')]);
        await openCustom(tester, profile);
        expect(find.text('Sunday · 6:00–8:00 PM'), findsOneWidget);
        expect(find.text('Price not available'), findsOneWidget);
        expect(find.textContaining('EGP'), findsNothing);
        expect(find.byIcon(Icons.toll_outlined), findsNothing);
        expect(find.text('Last verified 10 Nov 2026'), findsOneWidget);
      },
    );

    testWidgets('a missing description hides the About section', (
      tester,
    ) async {
      final profile = realProfile(
        offerings: [offeringFixture(id: 'o', price: priceFixture(200))],
      );
      await openCustom(tester, profile);
      expect(find.text('About'), findsNothing);
    });

    testWidgets('a missing address hides the address line and Directions', (
      tester,
    ) async {
      final profile = realProfile(
        offerings: [offeringFixture(id: 'o', price: priceFixture(200))],
        branch: branchFixture(address: null),
      );
      await openCustom(tester, profile);
      expect(find.text('12 Example St'), findsNothing);
      expect(_directions, findsNothing);
    });

    testWidgets(
      'the center handles inquiries: "Contact center" and the note, never "Contact teacher"',
      (tester) async {
        final profile = realProfile(
          branch: branchFixture(
            channels: [channelFixture()],
            verification: verifiedNov10,
          ),
          offerings: [
            offeringFixture(id: 'o', price: priceFixture(200), handles: true),
          ],
        );
        await openCustom(tester, profile);
        expect(
          find.widgetWithText(FilledButton, 'Contact center'),
          findsOneWidget,
        );
        expect(find.text('Contact teacher'), findsNothing);
        expect(
          find.text(
            "Inquiries for this location are handled by Real Center. You won't "
            'be contacting the teacher directly.',
          ),
          findsOneWidget,
        );
        expect(find.text('Directions'), findsOneWidget);
        // A real listing is not disabled by the demo rule.
        expect(find.textContaining('Demo listing'), findsNothing);
        expect(find.text('Demo'), findsNothing);
      },
    );

    testWidgets('the teacher\'s own channel: "Contact teacher", no note', (
      tester,
    ) async {
      final profile = realProfile(
        teacher: teacherFixture(channels: [channelFixture()]),
        offerings: [offeringFixture(id: 'o', price: priceFixture(200))],
      );
      await openCustom(tester, profile);
      expect(_contact, findsOneWidget);
      expect(find.textContaining('handled by'), findsNothing);
      expect(find.textContaining("aren't available yet"), findsNothing);
    });

    testWidgets('nobody to contact: the note, and Directions on its own', (
      tester,
    ) async {
      final profile = realProfile(
        offerings: [offeringFixture(id: 'o', price: priceFixture(200))],
      );
      await openCustom(tester, profile);
      expect(
        find.text("Contact details for this teacher aren't available yet."),
        findsOneWidget,
      );
      expect(find.text('Contact teacher'), findsNothing);
      expect(find.text('Contact center'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Directions'), findsOneWidget);
    });

    testWidgets('nobody to contact and no Directions: only the note', (
      tester,
    ) async {
      final profile = realProfile(
        online: true,
        offerings: [
          offeringFixture(
            id: 'o',
            price: priceFixture(200),
            location: const OnlineLocation(),
          ),
        ],
      );
      await openCustom(tester, profile);
      expect(
        find.text("Contact details for this teacher aren't available yet."),
        findsOneWidget,
      );
      expect(find.byType(FilledButton), findsNothing);
      expect(find.byType(OutlinedButton), findsNothing);
    });
  });

  group('states (S07 §7)', () {
    testWidgets('loading: skeletons, the back button and the announcement', (
      tester,
    ) async {
      final gate = Completer<void>();
      await openProfile(tester, hold: gate.future, settle: false);
      expect(find.byType(AppSkeleton), findsWidgets);
      expect(find.bySemanticsLabel('Loading teacher profile'), findsOneWidget);
      expect(find.byTooltip('Back'), findsOneWidget);
      expect(_bar, findsNothing, reason: 'no action bar while loading');
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Omar Nabil'), findsOneWidget);
      expect(find.byType(AppSkeleton), findsNothing);
    });

    testWidgets(
      'error: "Something went wrong" and Try again; back still works',
      (tester) async {
        final repository = ConfigurableListings(demoListings())
          ..profileFailure = const UnexpectedFailure('boom');
        final (container, _) = await openProfile(tester, listings: repository);
        expect(find.text('Something went wrong'), findsOneWidget);
        expect(
          find.text("We couldn't load this profile. Please try again."),
          findsOneWidget,
        );
        expect(find.byTooltip('Back'), findsOneWidget);
        repository.profileFailure = null;
        await tester.tap(find.text('Try again'));
        await tester.pumpAndSettle();
        expect(find.text('Omar Nabil'), findsOneWidget);
        expect(_uri(container), startsWith('/teachers/'));
      },
    );

    testWidgets('offline: nothing is saved, and the page does not claim it', (
      tester,
    ) async {
      final repository = ConfigurableListings(demoListings())
        ..profileFailure = const OfflineFailure();
      await openProfile(tester, listings: repository);
      expect(find.text("You're offline"), findsOneWidget);
      expect(find.text('Check your connection and try again.'), findsOneWidget);
      expect(find.textContaining('saved'), findsNothing);
      repository.profileFailure = null;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Omar Nabil'), findsOneWidget);
    });

    testWidgets('no longer listed: the message and "Back to Explore"', (
      tester,
    ) async {
      final (container, _) = await openProfile(
        tester,
        teacher: const TeacherId('secret-internal-id'),
      );
      expect(find.text('This teacher is no longer listed'), findsOneWidget);
      expect(
        find.text('The listing may have been removed or is being updated.'),
        findsOneWidget,
      );
      expect(find.textContaining('secret-internal-id'), findsNothing);
      await tester.tap(find.text('Back to Explore'));
      await tester.pumpAndSettle();
      expect(find.byType(ExploreScreen), findsOneWidget);
      expect(_uri(container), '/explore');
    });

    testWidgets('pull to refresh keeps the profile when it fails', (
      tester,
    ) async {
      final repository = ConfigurableListings(demoListings());
      await openProfile(tester, listings: repository);
      repository.profileFailure = const UnexpectedFailure('boom');
      await tester.fling(
        find.byType(ListView).first,
        const Offset(0, 400),
        1000,
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.text("Couldn't refresh. Showing earlier results."),
        findsOneWidget,
      );
      expect(find.text('Omar Nabil'), findsOneWidget);
    });

    testWidgets('pull to refresh keeps the location being viewed', (
      tester,
    ) async {
      final repository = ConfigurableListings(demoListings());
      await openProfile(tester, teacher: DemoIds.ahmed, listings: repository);
      await _openSelector(tester);
      await _choose(tester, 'Classes held online');
      final before = repository.profileRequests;
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      await tester.fling(
        find.byType(ListView).first,
        const Offset(0, 400),
        1000,
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(repository.profileRequests, before + 1);
      expect(find.text('Online classes'), findsOneWidget);
    });
  });

  group('a requested location that is gone', () {
    Future<void> openGone(
      WidgetTester tester, {
      TeacherId teacher = DemoIds.ahmed,
      String location = 'removed-branch',
      double width = 393,
      double height = 900,
      double textScale = 1,
    }) async {
      await openProfile(
        tester,
        teacher: teacher,
        location: location,
        width: width,
        height: height,
        textScale: textScale,
      );
    }

    testWidgets('the notice and a "Choose a location" selector, not another '
        'location', (tester) async {
      await openGone(tester);
      expect(
        find.text(
          'This location is no longer available. Please choose another '
          'location.',
        ),
        findsOneWidget,
      );
      expect(_selector, findsOneWidget);
      expect(find.text('Choose a location'), findsWidgets);
      expect(find.text('Teaching locations (3)'), findsOneWidget);
      // Nothing from any location is shown.
      expect(find.text('Schedule'), findsNothing);
      expect(find.textContaining('PM'), findsNothing);
      expect(find.textContaining('EGP'), findsNothing);
      expect(find.text('Shoubra branch'), findsNothing);
      expect(find.text('Ain Shams branch'), findsNothing);
      expect(find.text('In-person classes'), findsNothing);
      expect(find.textContaining('verified'), findsNothing);
      // The teacher-level information is still there.
      expect(find.text('Ahmed Hossam'), findsOneWidget);
      expect(find.text('About'), findsOneWidget);
    });

    testWidgets('there is no action bar until a location is chosen', (
      tester,
    ) async {
      await openGone(tester);
      expect(_bar, findsNothing);
      expect(find.text('Contact teacher'), findsNothing);
      expect(find.text('Directions'), findsNothing);
      expect(find.textContaining('Demo listing'), findsNothing);
    });

    testWidgets('the selector is announced as "none selected"', (tester) async {
      final handle = tester.ensureSemantics();
      await openGone(tester);
      expect(
        find.bySemanticsLabel(
          'Location: none selected. Double-tap to choose a location.',
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('choosing from the selector shows that location only', (
      tester,
    ) async {
      final announcements = _captureAnnouncements(tester);
      await openGone(tester);
      await _openSelector(tester);
      expect(find.byIcon(Icons.check), findsNothing, reason: 'none is checked');
      await _choose(tester, 'Classes held online');
      expect(find.textContaining('no longer available'), findsNothing);
      expect(find.text('Online classes'), findsOneWidget);
      expect(find.text('Saturday · 8:00–9:30 PM'), findsOneWidget);
      expect(_text('EGP 900'), findsOneWidget);
      expect(_contact, findsOneWidget);
      expect(announcements, ['Showing schedule and price for Online']);
    });

    testWidgets("the notice's own button opens the same sheet", (tester) async {
      await openGone(tester);
      await tester.ensureVisible(
        find.widgetWithText(FilledButton, 'Choose a location'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Choose a location'));
      await tester.pumpAndSettle();
      expect(find.text('Classes held online'), findsOneWidget);
    });

    testWidgets(
      'a teacher with one location still lets the student choose it',
      (tester) async {
        await openGone(tester, teacher: DemoIds.mariam, location: 'online');
        expect(find.text('Teaching locations'), findsOneWidget);
        expect(_selector, findsOneWidget);
        expect(find.text('Schedule'), findsNothing);
        await _openSelector(tester);
        await _choose(tester, 'Shoubra branch');
        expect(find.text('Regular group · Secondary 1–3'), findsOneWidget);
      },
    );

    testWidgets('an unknown location in the address is the same', (
      tester,
    ) async {
      await openGone(tester, location: 'not-a-real-id');
      expect(find.text('Schedule'), findsNothing);
      expect(find.textContaining('no longer available'), findsOneWidget);
    });

    testWidgets('pull to refresh does not pick another location', (
      tester,
    ) async {
      final repository = ConfigurableListings(demoListings());
      await openProfile(
        tester,
        teacher: DemoIds.ahmed,
        location: 'removed-branch',
        listings: repository,
      );
      await tester.fling(
        find.byType(ListView).first,
        const Offset(0, 400),
        1000,
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(repository.profileRequests, 2);
      expect(find.text('Schedule'), findsNothing);
      expect(find.textContaining('no longer available'), findsOneWidget);
    });

    for (final width in [393.0, 360.0, 320.0]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        testWidgets('no overflow at ${width.round()} dp, '
            '${(scale * 100).round()}% text', (tester) async {
          final handle = tester.ensureSemantics();
          await openGone(tester, width: width, textScale: scale);
          expect(tester.takeException(), isNull);
          await _scrollToEnd(tester);
          expect(tester.takeException(), isNull);
          await tester.fling(
            find.byType(ListView).first,
            const Offset(0, 6000),
            8000,
          );
          await tester.pumpAndSettle();
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          handle.dispose();
        });
      }
    }
  });

  group('Contact and Directions on real listings (Steps 5.1 and 5.2)', () {
    const id = TeacherId('t');

    Future<(ProviderContainer, ConfigurableListings)> openReal(
      WidgetTester tester,
      TeacherProfile profile, {
      double textScale = 1,
      double width = 393,
      double height = 1200,
    }) => openProfile(
      tester,
      teacher: id,
      listings: _CustomProfiles({id: profile}),
      width: width,
      height: height,
      textScale: textScale,
    );

    List<ButtonStyleButton> barButtons(WidgetTester tester) => tester
        .widgetList<ButtonStyleButton>(
          find.descendant(
            of: _bar,
            matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
          ),
        )
        .toList();

    TeacherProfile ownChannel() => realProfile(
      teacher: teacherFixture(channels: [channelFixture()]),
      offerings: [offeringFixture(id: 'o', price: priceFixture(200))],
    );

    testWidgets("a real listing with the teacher's own channel and a verified "
        'branch: Contact and Directions are both enabled', (tester) async {
      await openReal(tester, ownChannel());
      expect(tester.widget<FilledButton>(_contact).onPressed, isNotNull);
      expect(tester.widget<OutlinedButton>(_directions).onPressed, isNotNull);
    });

    testWidgets('a real listing where the center handles inquiries: Contact '
        'center and Directions are enabled', (tester) async {
      await openReal(
        tester,
        realProfile(
          branch: branchFixture(
            channels: [channelFixture()],
            verification: verifiedNov10,
          ),
          offerings: [
            offeringFixture(id: 'o', price: priceFixture(200), handles: true),
          ],
        ),
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Contact center'),
            )
            .onPressed,
        isNotNull,
      );
      expect(tester.widget<OutlinedButton>(_directions).onPressed, isNotNull);
    });

    testWidgets('Directions standing alone is enabled', (tester) async {
      await openReal(
        tester,
        realProfile(
          offerings: [offeringFixture(id: 'o', price: priceFixture(200))],
        ),
      );
      expect(_contact, findsNothing);
      // Alone, Directions is the bar's primary (filled) button.
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Directions'),
            )
            .onPressed,
        isNotNull,
      );
    });

    testWidgets('enabled buttons are announced as enabled', (tester) async {
      final handle = tester.ensureSemantics();
      await openReal(tester, ownChannel());
      for (final finder in [_contact, _directions]) {
        expect(
          tester
              .getSemantics(finder)
              .getSemanticsData()
              .flagsCollection
              .isEnabled,
          Tristate.isTrue,
        );
      }
      handle.dispose();
    });

    testWidgets('and the demo listings, as before: everything disabled', (
      tester,
    ) async {
      final (container, _) = await openProfile(tester);
      final buttons = barButtons(tester);
      expect(buttons, isNotEmpty);
      for (final button in buttons) {
        expect(button.onPressed, isNull);
      }
      await tester.tap(_contact, warnIfMissed: false);
      await tester.tap(_directions, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      expect(launcherOf(container).calls, isEmpty);
    });
  });

  group('Directions (Step 5.2, S07 §4.9, addendum §3)', () {
    const id = TeacherId('t');
    const address = '12 Example St';

    Future<(ProviderContainer, ConfigurableListings)> openReal(
      WidgetTester tester,
      TeacherProfile profile, {
      String? location,
    }) => openProfile(
      tester,
      teacher: id,
      location: location,
      listings: _CustomProfiles({id: profile}),
      height: 1200,
    );

    TeacherProfile verifiedBranch({String? addr = address}) => realProfile(
      teacher: teacherFixture(channels: [channelFixture()]),
      branch: branchFixture(address: addr, verification: verifiedNov10),
      offerings: [offeringFixture(id: 'o', price: priceFixture(200))],
    );

    /// Two branches with different addresses, to check the destination follows
    /// the selected location (FR-1).
    TeacherProfile twoBranches() {
      BranchInfo info(Branch b) =>
          BranchInfo(branch: b, area: fixtureArea, center: fixtureCenter);
      final north = branchFixture(
        id: 'n',
        name: 'North branch',
        address: '1 North Road',
        verification: verifiedNov10,
      );
      final south = branchFixture(
        id: 's',
        name: 'South branch',
        address: '2 South Road',
        verification: verifiedNov10,
        sortOrder: 2,
      );
      TeachingLocationDetails details(Branch b, String offering) =>
          TeachingLocationDetails(
            location: BranchLocation(b.id),
            branch: info(b),
            offerings: [
              infoFixture(
                offeringFixture(
                  id: offering,
                  price: priceFixture(200),
                  location: BranchLocation(b.id),
                ),
                branch: info(b),
              ),
            ],
          );
      return TeacherProfile(
        teacher: teacherFixture(channels: [channelFixture()]),
        mainSubject: fixtureSubject,
        locations: [details(north, 'o1'), details(south, 'o2')],
      );
    }

    testWidgets('asks the maps application for directions to the verified '
        'address, exactly as recorded', (tester) async {
      final (container, _) = await openReal(tester, verifiedBranch());
      final before = _uri(container);
      await tester.tap(_directions);
      await tester.pumpAndSettle();
      expect(launcherOf(container).calls, [(FakeLaunch.directions, address)]);
      expect(find.byType(SnackBar), findsNothing);
      expect(_uri(container), before, reason: 'navigation is untouched');
      expect(find.byType(TeacherProfileScreen), findsOneWidget);
    });

    testWidgets('a failed hand-off shows the approved message, and Directions '
        'can be tried again', (tester) async {
      final (container, _) = await openReal(tester, verifiedBranch());
      launcherOf(container).result = const Err(UnexpectedFailure('x'));
      await tester.tap(_directions);
      await tester.pumpAndSettle();
      expect(
        find.text("Couldn't open maps. Try another option."),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      launcherOf(container).result = const Ok(null);
      await tester.tap(_directions);
      await tester.pumpAndSettle();
      expect(launcherOf(container).calls, hasLength(2));
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('a second tap while the launch is still starting is ignored', (
      tester,
    ) async {
      final (container, _) = await openReal(tester, verifiedBranch());
      final gate = Completer<void>();
      launcherOf(container).hold = gate.future;
      await tester.tap(_directions);
      await tester.pump();
      await tester.tap(_directions);
      await tester.pump();
      expect(launcherOf(container).calls, hasLength(1));
      gate.complete();
      await tester.pumpAndSettle();
      expect(launcherOf(container).calls, hasLength(1));
    });

    testWidgets('a branch with an address but no verification record has no '
        'Directions button', (tester) async {
      await openReal(
        tester,
        realProfile(
          teacher: teacherFixture(channels: [channelFixture()]),
          branch: branchFixture(address: address),
          offerings: [offeringFixture(id: 'o', price: priceFixture(200))],
        ),
      );
      expect(_directions, findsNothing);
      expect(_contact, findsOneWidget, reason: 'Contact is a separate rule');
    });

    testWidgets('a branch with no address has no Directions button, even '
        'verified', (tester) async {
      await openReal(tester, verifiedBranch(addr: null));
      expect(_directions, findsNothing);
      expect(find.text('12 Example St'), findsNothing);
    });

    testWidgets('an online location has no Directions button', (tester) async {
      await openReal(
        tester,
        realProfile(
          online: true,
          teacher: teacherFixture(channels: [channelFixture()]),
          offerings: [
            offeringFixture(
              id: 'o',
              price: priceFixture(200),
              location: const OnlineLocation(),
            ),
          ],
        ),
        location: 'online',
      );
      expect(_directions, findsNothing);
      expect(_contact, findsOneWidget);
    });

    testWidgets('choosing another location changes the destination (FR-1)', (
      tester,
    ) async {
      final (container, _) = await openReal(
        tester,
        twoBranches(),
        location: 'n',
      );
      await tester.tap(_directions);
      await tester.pumpAndSettle();
      await _openSelector(tester);
      await _choose(tester, 'South branch');
      await tester.pump(const Duration(seconds: 5));
      await tester.tap(_directions);
      await tester.pumpAndSettle();
      expect(launcherOf(container).calls, [
        (FakeLaunch.directions, '1 North Road'),
        (FakeLaunch.directions, '2 South Road'),
      ]);
    });

    testWidgets('an unavailable requested location has no bar and nothing to '
        'launch (C-5)', (tester) async {
      final (container, _) = await openReal(
        tester,
        twoBranches(),
        location: 'gone',
      );
      expect(_bar, findsNothing);
      expect(_directions, findsNothing);
      expect(launcherOf(container).calls, isEmpty);
    });
  });

  group('the contact sheet (Step 5.1, S07 §4.9, addendum §2)', () {
    const id = TeacherId('t');
    const call = '+12025550100';
    const whatsApp = '+12025550101';

    Future<(ProviderContainer, ConfigurableListings)> openReal(
      WidgetTester tester,
      TeacherProfile profile, {
      double textScale = 1,
      double width = 393,
      double height = 1200,
    }) => openProfile(
      tester,
      teacher: id,
      listings: _CustomProfiles({id: profile}),
      width: width,
      height: height,
      textScale: textScale,
    );

    TeacherProfile withChannels(List<ContactChannel> channels) => realProfile(
      teacher: teacherFixture(channels: channels),
      offerings: [offeringFixture(id: 'o', price: priceFixture(200))],
    );

    ContactChannel callChannel([String number = call]) =>
        channelFixture(kind: ContactChannelKind.call, number: number);
    ContactChannel whatsAppChannel([String number = whatsApp]) =>
        channelFixture(kind: ContactChannelKind.whatsApp, number: number);

    Finder row(String label) => find.widgetWithText(AppSheetAction, label);

    Future<void> openSheet(WidgetTester tester) async {
      await tester.tap(_contact);
      await tester.pumpAndSettle();
    }

    testWidgets('a single channel still opens the sheet, naming the teacher '
        'and showing the number', (tester) async {
      await openReal(tester, withChannels([callChannel()]));
      await openSheet(tester);
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('Contact Real Teacher'), findsOneWidget);
      expect(row('Call'), findsOneWidget);
      expect(row('WhatsApp'), findsNothing);
      expect(
        find.descendant(of: row('Call'), matching: find.text(call)),
        findsOneWidget,
      );
    });

    testWidgets('two channels: Call then WhatsApp, each with its own number, '
        'exactly as stored', (tester) async {
      await openReal(tester, withChannels([whatsAppChannel(), callChannel()]));
      await openSheet(tester);
      expect(
        tester.getTopLeft(row('Call')).dy,
        lessThan(tester.getTopLeft(row('WhatsApp')).dy),
      );
      expect(
        find.descendant(of: row('Call'), matching: find.text(call)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row('WhatsApp'), matching: find.text(whatsApp)),
        findsOneWidget,
      );
    });

    testWidgets('opening the sheet launches nothing', (tester) async {
      final (container, _) = await openReal(
        tester,
        withChannels([callChannel(), whatsAppChannel()]),
      );
      await openSheet(tester);
      expect(launcherOf(container).calls, isEmpty);
    });

    testWidgets('Call hands the stored number to the dialer, closes the sheet '
        'and shows nothing else', (tester) async {
      final (container, _) = await openReal(
        tester,
        withChannels([callChannel(), whatsAppChannel()]),
      );
      final before = _uri(container);
      await openSheet(tester);
      await tester.tap(row('Call'));
      await tester.pumpAndSettle();
      expect(launcherOf(container).calls, [(FakeLaunch.dial, call)]);
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      expect(_uri(container), before, reason: 'navigation is untouched');
      expect(find.byType(TeacherProfileScreen), findsOneWidget);
    });

    testWidgets('WhatsApp hands the stored number to WhatsApp', (tester) async {
      final (container, _) = await openReal(
        tester,
        withChannels([callChannel(), whatsAppChannel()]),
      );
      await openSheet(tester);
      await tester.tap(row('WhatsApp'));
      await tester.pumpAndSettle();
      expect(launcherOf(container).calls, [(FakeLaunch.whatsApp, whatsApp)]);
      expect(find.byType(SnackBar), findsNothing);
    });

    for (final entry in {
      'Call': "Couldn't open phone. Try another option.",
      'WhatsApp': "Couldn't open WhatsApp. Try another option.",
    }.entries) {
      testWidgets('${entry.key}: a failed hand-off shows the approved '
          'message and the sheet can be opened again', (tester) async {
        final (container, _) = await openReal(
          tester,
          withChannels([callChannel(), whatsAppChannel()]),
        );
        launcherOf(container).result = const Err(UnexpectedFailure('x'));
        await openSheet(tester);
        await tester.tap(row(entry.key));
        await tester.pumpAndSettle();
        expect(find.text(entry.value), findsOneWidget);
        expect(find.byType(BottomSheet), findsNothing);

        // The message goes away by itself; then the student tries again.
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        expect(find.byType(SnackBar), findsNothing);
        await openSheet(tester);
        expect(find.byType(BottomSheet), findsOneWidget);
        expect(row('Call'), findsOneWidget);
        expect(row('WhatsApp'), findsOneWidget);
      });
    }

    testWidgets('closing the sheet launches nothing', (tester) async {
      final (container, _) = await openReal(
        tester,
        withChannels([callChannel(), whatsAppChannel()]),
      );
      await openSheet(tester);
      await tester.tap(find.byTooltip('Close contact options'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      expect(launcherOf(container).calls, isEmpty);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('a second tap while a launch is still starting is ignored', (
      tester,
    ) async {
      final (container, _) = await openReal(
        tester,
        withChannels([callChannel()]),
      );
      final gate = Completer<void>();
      launcherOf(container).hold = gate.future;
      await openSheet(tester);
      await tester.tap(row('Call'));
      await tester.pump();
      // The first launch has not finished; the student tries again.
      await openSheet(tester);
      await tester.tap(row('Call'));
      await tester.pump();
      expect(launcherOf(container).calls, hasLength(1));
      gate.complete();
      await tester.pumpAndSettle();
      expect(launcherOf(container).calls, hasLength(1));
    });

    testWidgets('a center fallback: "Contact center", titled with the center '
        'and never the teacher, with the center note', (tester) async {
      final (container, _) = await openReal(
        tester,
        realProfile(
          branch: branchFixture(
            channels: [callChannel('+12025550222'), whatsAppChannel()],
          ),
          offerings: [
            offeringFixture(id: 'o', price: priceFixture(200), handles: true),
          ],
        ),
      );
      expect(
        find.text(
          "Inquiries for this location are handled by Real Center. You won't "
          'be contacting the teacher directly.',
        ),
        findsOneWidget,
      );
      expect(find.text('Contact teacher'), findsNothing);
      await tester.tap(find.widgetWithText(FilledButton, 'Contact center'));
      await tester.pumpAndSettle();
      expect(find.text('Contact Real Center'), findsOneWidget);
      expect(find.text('Contact Real Teacher'), findsNothing);
      expect(
        find.descendant(of: row('Call'), matching: find.text('+12025550222')),
        findsOneWidget,
      );
      await tester.tap(row('Call'));
      await tester.pumpAndSettle();
      expect(launcherOf(container).calls, [(FakeLaunch.dial, '+12025550222')]);
    });

    testWidgets('no contact information: no button, nothing to launch', (
      tester,
    ) async {
      final (container, _) = await openReal(tester, withChannels(const []));
      expect(_contact, findsNothing);
      expect(
        find.text("Contact details for this teacher aren't available yet."),
        findsOneWidget,
      );
      expect(launcherOf(container).calls, isEmpty);
    });

    testWidgets('screen readers get buttons labelled with the action and the '
        'digits, not radio options', (tester) async {
      final handle = tester.ensureSemantics();
      await openReal(tester, withChannels([callChannel()]));
      await openSheet(tester);
      final node = tester.getSemantics(
        find.bySemanticsLabel('Call, plus 1 2 0 2 5 5 5 0 1 0 0'),
      );
      final flags = node.getSemanticsData().flagsCollection;
      expect(flags.isButton, isTrue);
      expect(flags.isEnabled, Tristate.isTrue);
      expect(flags.isInMutuallyExclusiveGroup, isFalse);
      expect(flags.isChecked, CheckedState.none);
      handle.dispose();
    });

    for (final size in const [(393.0, 1.0), (360.0, 1.3), (320.0, 2.0)]) {
      testWidgets('the sheet fits at ${size.$1.round()} dp, '
          '${(size.$2 * 100).round()}% text', (tester) async {
        final handle = tester.ensureSemantics();
        await openReal(
          tester,
          withChannels([callChannel(), whatsAppChannel()]),
          width: size.$1,
          textScale: size.$2,
          height: 900,
        );
        if (size.$2 > 1.5) {
          // The action bar ends the content: bring it into view.
          await _scrollToEnd(tester);
        }
        await openSheet(tester);
        expect(tester.takeException(), isNull);
        expect(row('Call'), findsOneWidget);
        expect(row('WhatsApp'), findsOneWidget);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    }

    testWidgets('choosing another location keeps working with a contact '
        'sheet in the profile', (tester) async {
      final (container, _) = await openProfile(tester, teacher: DemoIds.ahmed);
      // The demo teacher: disabled, and still switchable.
      await _openSelector(tester);
      await _choose(tester, 'Classes held online');
      expect(find.text('Online classes'), findsOneWidget);
      await tester.tap(_contact, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      expect(launcherOf(container).calls, isEmpty);
    });
  });

  group('the fixed header and scrolling content (owner review)', () {
    /// The page's pixels as RGBA bytes, one device pixel per dp.
    Future<Uint8List> capture(WidgetTester tester, Size size) async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byType(RepaintBoundary).first,
      );
      expect(boundary.size, size, reason: 'the boundary is the whole page');
      late Uint8List bytes;
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        final data = await image.toByteData(format: ImageByteFormat.rawRgba);
        bytes = data!.buffer.asUint8List();
        image.dispose();
      });
      return bytes;
    }

    /// Pixels above the content, other than the back button, that are not
    /// white. There must be none: nothing paints under the header.
    List<String> inkAboveContent(
      WidgetTester tester,
      Uint8List pixels,
      int width,
    ) {
      final list = tester.getRect(find.byType(ListView).first);
      final back = tester.getRect(find.byTooltip('Back')).inflate(2);
      final stray = <String>[];
      for (var y = 0; y < list.top.round(); y++) {
        for (var x = 0; x < width; x++) {
          if (back.contains(Offset(x.toDouble(), y.toDouble()))) continue;
          final i = (y * width + x) * 4;
          final ink =
              (255 - pixels[i]) + (255 - pixels[i + 1]) + (255 - pixels[i + 2]);
          if (ink > 40) stray.add('($x, $y)');
        }
      }
      return stray;
    }

    testWidgets('scrolled content is clipped at the header, never painted '
        'under it or the status bar', (tester) async {
      await openProfile(tester, width: 393, height: 800);
      // A 50 dp status bar (the test view is 3 physical pixels per dp).
      tester.view
        ..padding = const FakeViewPadding(top: 150)
        ..viewPadding = const FakeViewPadding(top: 150);
      await tester.pumpAndSettle();

      final header = tester.getRect(find.byType(AppDetailBar));
      final list = tester.getRect(find.byType(ListView).first);
      expect(header.top, 50, reason: 'the header sits below the status bar');
      expect(header.height, 56);
      expect(
        list.top,
        header.bottom,
        reason: 'the content starts where the header ends',
      );
      expect(
        tester.widget<ListView>(find.byType(ListView).first).clipBehavior,
        Clip.hardEdge,
      );

      // Scroll so that text sits right under the header.
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(330);
      await tester.pumpAndSettle();

      final pixels = await capture(tester, const Size(393, 800));
      expect(inkAboveContent(tester, pixels, 393), isEmpty);

      // The content really is there, right under the header.
      var inkedRows = 0;
      for (var y = list.top.round(); y < list.top.round() + 60; y++) {
        for (var x = 0; x < 393; x++) {
          final i = (y * 393 + x) * 4;
          if ((255 - pixels[i]) +
                  (255 - pixels[i + 1]) +
                  (255 - pixels[i + 2]) >
              40) {
            inkedRows++;
            break;
          }
        }
      }
      expect(inkedRows, greaterThan(5));
    });

    testWidgets('the same at 130% text on 360 dp', (tester) async {
      await openProfile(tester, width: 360, height: 800, textScale: 1.3);
      tester.view
        ..padding = const FakeViewPadding(top: 150)
        ..viewPadding = const FakeViewPadding(top: 150);
      await tester.pumpAndSettle();
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(200);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byType(ListView).first).top,
        tester.getRect(find.byType(AppDetailBar)).bottom,
      );
      final pixels = await capture(tester, const Size(360, 800));
      expect(inkAboveContent(tester, pixels, 360), isEmpty);
    });
  });

  group('back (S07 §4.1, §6)', () {
    testWidgets('the back button returns to Explore as it was', (tester) async {
      setPhoneScreen(tester, widthDp: 393, heightDp: 1000);
      final container = await startThanawia(tester);
      container.read(appRouterProvider).go('/explore?subject=math');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ahmed Hossam'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(TeacherProfileScreen), findsNothing);
      expect(find.byType(ExploreScreen), findsOneWidget);
      expect(find.text('Ahmed Hossam'), findsOneWidget);
      expect(find.text('Math'), findsWidgets);
    });

    testWidgets('system back does the same', (tester) async {
      final (container, _) = await openProfile(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(TeacherProfileScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(_uri(container), '/home');
    });

    testWidgets('opened by a link with nothing behind it, back goes Home', (
      tester,
    ) async {
      setPhoneScreen(tester, widthDp: 393, heightDp: 800);
      final container = await startThanawia(tester);
      container
          .read(appRouterProvider)
          .go(RoutePaths.teacher('demo-teacher-omar-nabil'));
      await tester.pumpAndSettle();
      expect(find.byType(TeacherProfileScreen), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
    });
  });

  group('the action bar\'s placement (S07 §4.9, T-3)', () {
    testWidgets('sticky at the bottom at 393 dp and normal text', (
      tester,
    ) async {
      await openProfile(tester);
      expect(_barIsSticky(tester), isTrue);
      expect(tester.getRect(_bar).bottom, 800);
    });

    testWidgets('sticky at 393 dp and 130% text', (tester) async {
      await openProfile(tester, textScale: 1.3);
      expect(_barIsSticky(tester), isTrue);
    });

    testWidgets('moves to the end of the content at 200% text on 320 dp', (
      tester,
    ) async {
      await openProfile(tester, width: 320, height: 640, textScale: 2);
      expect(_barIsSticky(tester), isFalse);
      await _scrollToEnd(tester);
      expect(_bar, findsOneWidget);
      expect(tester.getRect(_bar).bottom, lessThanOrEqualTo(640));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a sticky bar never takes more than 35% of the screen', (
      tester,
    ) async {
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
        await openProfile(tester, width: width, height: 800, textScale: scale);
        if (_barIsSticky(tester)) {
          expect(
            tester.getRect(_bar).height,
            lessThanOrEqualTo(0.35 * 800 + 0.5),
            reason: '${width.round()} dp, ${(scale * 100).round()}%',
          );
        }
        // Reset for the next round.
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('layout (S07 §8)', () {
    for (final width in [393.0, 360.0, 320.0]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        final size = '${width.round()} dp, ${(scale * 100).round()}% text';

        testWidgets('Omar: no overflow, and the content ends above the bar at '
            '$size', (tester) async {
          await openProfile(
            tester,
            width: width,
            height: 640,
            textScale: scale,
          );
          expect(tester.takeException(), isNull);
          await _scrollToEnd(tester);
          expect(tester.takeException(), isNull);
          final verified = tester.getRect(
            find.text('Schedule and price last verified 10 Nov 2026'),
          );
          expect(
            verified.bottom,
            lessThanOrEqualTo(tester.getRect(_bar).top + 0.5),
          );
          expect(tester.getRect(_bar).bottom, lessThanOrEqualTo(640 + 0.5));
        });

        testWidgets('Ahmed in Ain Shams, Mariam and Online: no overflow at '
            '$size', (tester) async {
          await openProfile(
            tester,
            teacher: DemoIds.ahmed,
            location: DemoIds.horizonAinShams.value,
            width: width,
            height: 640,
            textScale: scale,
          );
          await _scrollToEnd(tester);
          expect(tester.takeException(), isNull);
          await _openSelector(tester);
          await _choose(tester, 'Classes held online');
          await _scrollToEnd(tester);
          expect(tester.takeException(), isNull);
        });

        testWidgets('Mariam\'s two groups: no overflow at $size', (
          tester,
        ) async {
          await openProfile(
            tester,
            teacher: DemoIds.mariam,
            width: width,
            height: 640,
            textScale: scale,
          );
          await _scrollToEnd(tester);
          expect(tester.takeException(), isNull);
          expect(_text('EGP 250'), findsOneWidget);
        });

        testWidgets('the location sheet fits at $size', (tester) async {
          await openProfile(
            tester,
            teacher: DemoIds.ahmed,
            width: width,
            height: 640,
            textScale: scale,
          );
          await _openSelector(tester);
          expect(tester.takeException(), isNull);
          expect(find.text('Choose a location'), findsOneWidget);
          expect(
            tester.getRect(find.text('Choose a location')).bottom,
            lessThan(640),
          );
          if (scale >= 1.3) {
            expect(
              tester.getRect(find.text('Choose a location')).top,
              lessThan(120),
              reason: 'full height at large text',
            );
          }
        });

        testWidgets('tap targets, labels and contrast at $size', (
          tester,
        ) async {
          final handle = tester.ensureSemantics();
          await openProfile(tester, width: width, textScale: scale);
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          handle.dispose();
        });

        testWidgets('loading: no overflow at $size', (tester) async {
          final gate = Completer<void>();
          await openProfile(
            tester,
            hold: gate.future,
            settle: false,
            width: width,
            textScale: scale,
          );
          expect(tester.takeException(), isNull);
          expect(find.byType(AppSkeleton), findsWidgets);
          gate.complete();
          await tester.pumpAndSettle();
        });

        testWidgets('error: no overflow at $size', (tester) async {
          final repository = ConfigurableListings(demoListings())
            ..profileFailure = const UnexpectedFailure('boom');
          await openProfile(
            tester,
            teacher: DemoIds.ahmed,
            listings: repository,
            width: width,
            textScale: scale,
          );
          expect(find.text('Something went wrong'), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('the location selector value wraps below the label when it '
        'does not fit (T-2)', (tester) async {
      await openProfile(
        tester,
        teacher: DemoIds.ahmed,
        width: 320,
        textScale: 2,
      );
      final label = tester.getRect(find.text('Location'));
      final value = tester.getRect(
        find.text('Shoubra branch · Horizon Learning Center'),
      );
      expect(value.top, greaterThanOrEqualTo(label.bottom));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'the selector shows label and value side by side when there is room',
      (tester) async {
        await openProfile(tester, teacher: DemoIds.ahmed, width: 393);
        final label = tester.getRect(find.text('Location'));
        final value = tester.getRect(
          find.text('Shoubra branch · Horizon Learning Center'),
        );
        expect((value.center.dy - label.center.dy).abs(), lessThan(30));
        expect(value.left, greaterThan(label.right));
      },
    );

    testWidgets('the name and Demo chip wrap rather than truncate', (
      tester,
    ) async {
      await openProfile(tester, width: 320, textScale: 2);
      expect(find.text('Omar Nabil'), findsOneWidget);
      expect(find.text('Demo'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
