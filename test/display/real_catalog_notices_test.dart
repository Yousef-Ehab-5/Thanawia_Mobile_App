import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/app_environment.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/display/booking_notices.dart';

// In the real catalog the records are real: no screen may say "demo", "test",
// "fictional" or "prototype". Only the notification feed explains itself.

void main() {
  test('the real catalog has no demo, test or fictional wording', () {
    final n = BookingNotices.of(BookingBackend.database, CatalogMode.real);
    final all = [
      n.teacherBanner,
      n.reviewBanner,
      n.requestedNote,
      n.registrationBanner,
      n.registrationCaption,
      n.registrationSentNote,
      n.scheduleBanner,
      n.notificationsBanner,
      n.staffExplainer,
      n.staffEntrySubtitle,
      n.profileNote,
    ].join(' ').toLowerCase();
    for (final word in ['demo', 'test', 'fictional', 'prototype', 'simulat']) {
      expect(all, isNot(contains(word)), reason: word);
    }
    expect(n.notificationsBanner, contains('No push notification'));
    expect(n.simulatedControls, isFalse);
  });

  test('the fixtures configuration keeps its labelled wording', () {
    expect(
      BookingNotices.of(BookingBackend.simulation).scheduleBanner,
      startsWith('Demo:'),
    );
    expect(
      BookingNotices.of(BookingBackend.database).scheduleBanner,
      startsWith('Test:'),
    );
  });

  test('the real catalog ignores the booking backend', () {
    expect(
      BookingNotices.of(BookingBackend.simulation, CatalogMode.real),
      same(BookingNotices.of(BookingBackend.database, CatalogMode.real)),
    );
  });
}
