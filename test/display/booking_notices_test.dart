import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/display/booking_notices.dart';

// Hard rule 2: each screen says honestly where a registration or booking goes.
// The simulation sends nothing; the development database keeps test records,
// so its wording must never claim "nothing is sent", and it must never offer
// the simulation's clock, reset, fee or quota controls.

List<String> _all(BookingNotices n) => [
  n.teacherBanner,
  n.reviewBanner,
  n.requestedNote,
  n.registrationBanner,
  n.registrationCaption,
  n.registrationSentNote,
  n.scheduleBanner,
  n.notificationsBanner,
  n.staffTitle,
  n.staffSubtitle,
  n.staffExplainer,
  n.staffEntrySubtitle,
  n.profileNote,
];

void main() {
  test('the simulation is the default and says nothing is sent', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final n = container.read(bookingNoticesProvider);
    expect(n, same(BookingNotices.simulation));
    expect(n.simulatedControls, isTrue);
    expect(n.reviewBanner, contains('Nothing is sent'));
  });

  test('the database wording is honest: test records, fictional centers, '
      'no money, and no simulation controls', () {
    final container = ProviderContainer(
      overrides: [
        bookingBackendProvider.overrideWithValue(BookingBackend.database),
      ],
    );
    addTearDown(container.dispose);
    final n = container.read(bookingNoticesProvider);
    expect(n, same(BookingNotices.database));
    expect(n.simulatedControls, isFalse);
    for (final line in _all(n)) {
      expect(line.toLowerCase(), isNot(contains('nothing is sent to a')));
      expect(line.toLowerCase(), isNot(contains('simulat')));
      expect(line.toLowerCase(), isNot(contains('demo clock')));
    }
    for (final line in [
      n.teacherBanner,
      n.reviewBanner,
      n.registrationBanner,
    ]) {
      expect(line, contains('No real center receives'));
      expect(line, contains('no money is collected'));
    }
  });
}
