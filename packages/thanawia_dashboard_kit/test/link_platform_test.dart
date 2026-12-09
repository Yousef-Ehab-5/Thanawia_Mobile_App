import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia_dashboard_kit/independence_words.dart';

void main() {
  test('a platform is sent only when chosen or when one must be cleared', () {
    Map<String, Object?> sent(String kind, String? chosen, String? stored) =>
        platformParam(kind: kind, chosen: chosen, stored: stored);
    expect(sent('lms', 'zoom', null), {'p_platform': 'zoom'});
    expect(sent('lms', '', 'zoom'), {'p_platform': ''});
    // The call stays the earlier one.
    expect(sent('lms', '', null), isEmpty);
    expect(sent('website', 'zoom', 'zoom'), isEmpty);
  });

  test('Telegram is a link type and each platform has a name', () {
    expect(teacherLinkKinds, contains('telegram'));
    expect(teacherLinkKind('telegram'), 'Telegram');
    expect(learningPlatforms.keys, [
      '',
      'google_classroom',
      'moodle',
      'microsoft_teams',
      'zoom',
      'own_platform',
      'other',
    ]);
  });
}
