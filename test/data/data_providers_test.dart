import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/demo/demo_listings_repository.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/listings/listing_query.dart';
import 'package:thanawia/data/listings/listings_repository.dart';

import '../helpers/results.dart';

// Dependency injection (ADR-001): placeholder providers throw until the
// composition root (bootstrap.dart) or a test overrides them, so screens can
// never pick a data source themselves.

Matcher _throwsMustBeOverridden() => throwsA(
  predicate((error) => error.toString().contains('must be overridden')),
);

void main() {
  test('the repository and clock must be provided by the composition root', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(
      () => container.read(listingsRepositoryProvider),
      _throwsMustBeOverridden(),
    );
    expect(() => container.read(clockProvider), _throwsMustBeOverridden());
  });

  test('the demo repository is injected with the injected clock', () async {
    final container = ProviderContainer(
      overrides: [
        clockProvider.overrideWithValue(
          FixedClock(DateTime.utc(2026, 11, 17, 12)),
        ),
        // The same wiring as bootstrap.dart uses in debug builds.
        listingsRepositoryProvider.overrideWith(
          (ref) => DemoListingsRepository(clock: ref.watch(clockProvider)),
        ),
      ],
    );
    addTearDown(container.dispose);

    final repository = container.read(listingsRepositoryProvider);
    expect(repository, isA<DemoListingsRepository>());
    expect(
      container.read(listingsRepositoryProvider),
      same(repository),
      reason: 'kept alive: one repository for the whole app session',
    );
    expect(container.read(clockProvider).today(), CalendarDate(2026, 11, 17));

    final page = unwrap(await repository.searchTeachers(TeacherSearch()));
    expect(page.totalCount, 3);
  });
}
