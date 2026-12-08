import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/features/booking/presentation/booking_notifiers.dart';

import '../../helpers/app_harness.dart';

// A change anywhere in the app makes the "Book a class" section read again
// (every minute while live updates are not connected, on every live signal and
// on return to the app). Found on the emulator: the section went back to a
// spinner and forgot the chosen group and period, so the page jumped and the
// request could not be reviewed.

void main() {
  test('the chosen group and period survive a background refresh', () async {
    final container = ProviderContainer(
      overrides: demoOverrides(prototypeSections: true),
    );
    addTearDown(container.dispose);
    const request = TeacherBookingRequest(DemoIds.omar);
    final provider = teacherBookingProvider(request);
    final seen = <TeacherBookingState>[];
    container.listen(provider, (_, next) => seen.add(next));
    await pumpEventQueue();

    final notifier = container.read(provider.notifier);
    notifier.selectGroup(DemoIds.omarShoubra);
    final first = (container.read(provider) as TeacherBookingLoaded)
        .selectedGroup!
        .requestable
        .first;
    notifier.selectPeriod(first.period.id);
    seen.clear();

    container.read(dataRevisionProvider.notifier).changed();
    container.read(provider);
    await pumpEventQueue();

    final after = container.read(provider) as TeacherBookingLoaded;
    expect(after.groupId, DemoIds.omarShoubra);
    expect(after.periodId, first.period.id);
    expect(seen.whereType<TeacherBookingLoading>(), isEmpty);
  });
}
