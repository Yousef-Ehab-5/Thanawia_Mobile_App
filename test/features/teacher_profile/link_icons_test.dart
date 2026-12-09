import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simple_icons/simple_icons.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/models/teacher_link.dart';
import 'package:thanawia/routing/app_router.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/independent_fixtures.dart';
import '../../helpers/screen_size.dart';

LinkBrand _brand(TeacherLinkKind kind, String url, [String? platform]) =>
    TeacherLink.tryParse(kind, url, platform: platform)!.brand;

Future<void> _open(
  WidgetTester tester,
  List<Map<String, Object?>> links,
) async {
  setPhoneScreen(tester, widthDp: 393, heightDp: 2600);
  final container = await startThanawia(
    tester,
    overrides: demoOverrides(
      listings: independentListings(independentRows(links: links)),
    ),
  );
  unawaited(container.read(appRouterProvider).push(RoutePaths.teacher('t1')));
  await tester.pumpAndSettle();
}

/// The icon in the row or card that shows [text].
Finder _iconBeside(String text, IconData icon) => find.descendant(
  of: find
      .ancestor(
        of: find.text(text),
        matching: find.byWidgetPredicate((w) => w is ListTile || w is Row),
      )
      .first,
  matching: find.byIcon(icon),
);

void main() {
  test('each link type has its own logo', () {
    const cases = {
      LinkBrand.facebook: (
        TeacherLinkKind.facebook,
        'https://www.facebook.com/a',
      ),
      LinkBrand.whatsapp: (TeacherLinkKind.whatsapp, 'https://wa.me/20100'),
      LinkBrand.instagram: (
        TeacherLinkKind.instagram,
        'https://instagram.com/a',
      ),
      LinkBrand.youtube: (TeacherLinkKind.youtube, 'https://youtu.be/a'),
      LinkBrand.tiktok: (TeacherLinkKind.tiktok, 'https://www.tiktok.com/@a'),
      LinkBrand.telegram: (TeacherLinkKind.telegram, 'https://t.me/a'),
      LinkBrand.website: (TeacherLinkKind.website, 'https://www.sample.edu'),
      LinkBrand.other: (TeacherLinkKind.other, 'https://www.sample.edu'),
    };
    for (final MapEntry(key: brand, value: (kind, url)) in cases.entries) {
      expect(_brand(kind, url), brand, reason: url);
    }
    // A general link to a known service is recognised from its address.
    expect(_brand(TeacherLinkKind.other, 'https://t.me/a'), LinkBrand.telegram);
    // Telegram links go to Telegram only.
    expect(
      TeacherLink.tryParse(TeacherLinkKind.telegram, 'https://t.me.evil.org'),
      isNull,
    );
  });

  test('a learning platform: chosen first, else the address', () {
    LinkBrand lms(String url, [String? platform]) =>
        _brand(TeacherLinkKind.lms, url, platform);
    // Saved before platforms existed.
    expect(lms('https://classroom.google.com/c/1'), LinkBrand.googleClassroom);
    expect(lms('https://us02web.zoom.us/j/1'), LinkBrand.zoom);
    expect(lms('https://teams.microsoft.com/l/1'), LinkBrand.microsoftTeams);
    expect(lms('https://moodle.sample.edu'), LinkBrand.moodle);
    expect(lms('https://school.moodlecloud.com'), LinkBrand.moodle);
    expect(lms('https://learn.sample.edu'), LinkBrand.learningPlatform);
    // Chosen.
    expect(lms('https://learn.sample.edu', 'moodle'), LinkBrand.moodle);
    expect(
      lms('https://classroom.google.com/c/1', 'own_platform'),
      LinkBrand.learningPlatform,
    );
    expect(lms('https://zoom.us/j/1', 'other'), LinkBrand.learningPlatform);
    expect(
      lms('https://zoom.us/j/1', 'something_new'),
      LinkBrand.learningPlatform,
    );
    // No logo for a look-alike address, whatever the record says.
    for (final (url, platform) in [
      ('https://classroom.google.com.evil.org', 'google_classroom'),
      ('https://notzoom.us', 'zoom'),
      ('https://learn.sample.edu', 'microsoft_teams'),
      ('https://notzoom.us', null),
    ]) {
      expect(lms(url, platform), LinkBrand.learningPlatform, reason: url);
    }
  });

  testWidgets('the profile draws the logos beside their names', (tester) async {
    await _open(tester, [
      linkRow('1', 'facebook', 'https://www.facebook.com/sample'),
      linkRow('2', 'whatsapp', 'https://wa.me/201000000000'),
      linkRow('3', 'telegram', 'https://t.me/sample'),
      linkRow('4', 'website', 'https://www.sample.edu'),
      {
        ...linkRow('5', 'lms', 'https://zoom.us/j/1', 'Live room'),
        'platform': 'zoom',
      },
    ]);
    expect(_iconBeside('Facebook', SimpleIcons.facebook), findsOneWidget);
    expect(
      _iconBeside('Professional WhatsApp', SimpleIcons.whatsapp),
      findsOneWidget,
    );
    expect(_iconBeside('Telegram', SimpleIcons.telegram), findsOneWidget);
    expect(_iconBeside('Website', Icons.language), findsOneWidget);
    expect(_iconBeside('Live room', SimpleIcons.zoom), findsOneWidget);
  });

  testWidgets('an unrecognised platform has the plain platform icon', (
    tester,
  ) async {
    await _open(tester, [
      linkRow('1', 'lms', 'https://learn.sample.edu', 'My platform'),
    ]);
    expect(_iconBeside('My platform', Icons.school_outlined), findsOneWidget);
  });

  testWidgets('no learning platform, no card', (tester) async {
    await _open(tester, [linkRow('1', 'website', 'https://www.sample.edu')]);
    expect(find.text('Official links'), findsOneWidget);
    expect(find.text('Online learning platform'), findsNothing);
    expect(find.text('Visit learning platform'), findsNothing);
  });
}
