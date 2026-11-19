import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_data_set.dart';
import 'package:thanawia/data/demo/demo_listings_repository.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/listing_status.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/display/selection.dart';

import '../helpers/demo_variants.dart';
import '../helpers/display.dart';
import '../helpers/results.dart';

// Which location or branch a profile opens on (S07 §4.5, S08 §4.4, C-5).

DemoListingsRepository _repositoryFor(DemoDataSet data) =>
    DemoListingsRepository(
      clock: FixedClock(DateTime.utc(2026, 11, 17, 12)),
      data: data,
    );

Future<TeacherProfile> _teacher(TeacherId id) async =>
    unwrap(await _repositoryFor(approvedDemoData()).teacherProfile(id));

Future<CenterProfile> _center([DemoDataSet? data]) async => unwrap(
  await _repositoryFor(
    data ?? approvedDemoData(),
  ).centerProfile(DemoIds.horizon),
);

/// The name of the selected location; `null` when nothing is selected.
String? _locationName(LocationSelection selection) => switch (selection) {
  SelectedLocation(:final details) => _nameOf(details),
  _ => null,
};

String _nameOf(TeachingLocationDetails? details) =>
    details?.branch?.branch.name ?? (details == null ? '(none)' : 'Online');

void main() {
  group('reading a location link', () {
    test('a branch, Online, or nothing', () {
      expect(parseLocationQuery(null), isNull);
      expect(parseLocationQuery(''), isNull);
      expect(parseLocationQuery('online'), const OnlineLocation());
      expect(
        parseLocationQuery('demo-branch-horizon-shoubra'),
        const BranchLocation(DemoIds.horizonShoubra),
      );
    });
  });

  group('teacher profile: which location opens (S07 §4.5)', () {
    test('1. the location passed in', () async {
      final ahmed = await _teacher(DemoIds.ahmed);
      expect(
        _locationName(
          pickLocation(
            ahmed.locations,
            requested: const BranchLocation(DemoIds.horizonAinShams),
            areaId: DemoIds.shoubra,
          ),
        ),
        'Ain Shams branch',
      );
      expect(
        _locationName(
          pickLocation(ahmed.locations, requested: const OnlineLocation()),
        ),
        'Online',
      );
    });

    test('2. otherwise the first branch in the student\'s area', () async {
      final ahmed = await _teacher(DemoIds.ahmed);
      expect(
        _locationName(pickLocation(ahmed.locations, areaId: DemoIds.ainShams)),
        'Ain Shams branch',
      );
    });

    test('3. otherwise the first location', () async {
      final ahmed = await _teacher(DemoIds.ahmed);
      expect(_locationName(pickLocation(ahmed.locations)), 'Shoubra branch');
      expect(
        _locationName(
          pickLocation(ahmed.locations, areaId: DemoIds.shoubraElKheima),
        ),
        'Shoubra branch',
        reason: 'no branch in that area',
      );
    });

    test(
      'a requested location the teacher does not have is not replaced',
      () async {
        final omar = await _teacher(DemoIds.omar);
        final selection = pickLocation(
          omar.locations,
          requested: const BranchLocation(DemoIds.horizonAinShams),
          areaId: DemoIds.shoubra,
        );
        expect(selection, isA<RequestedLocationUnavailable>());
        expect(_locationName(selection), isNull);
      },
    );

    test('an unknown branch is not replaced either', () async {
      final ahmed = await _teacher(DemoIds.ahmed);
      expect(
        pickLocation(
          ahmed.locations,
          requested: const BranchLocation(BranchId('removed-branch')),
          areaId: DemoIds.ainShams,
        ),
        isA<RequestedLocationUnavailable>(),
      );
    });

    test('Online asked for but not taught is not replaced', () async {
      final mariam = await _teacher(DemoIds.mariam);
      expect(
        pickLocation(mariam.locations, requested: const OnlineLocation()),
        isA<RequestedLocationUnavailable>(),
      );
    });

    test('a requested location that is listed is selected', () async {
      final mariam = await _teacher(DemoIds.mariam);
      expect(
        _locationName(
          pickLocation(
            mariam.locations,
            requested: const BranchLocation(DemoIds.horizonShoubra),
          ),
        ),
        'Shoubra branch',
      );
    });

    test('no locations, nothing to pick', () {
      expect(pickLocation(const []), isA<NoListedLocations>());
    });
  });

  group('center profile: which branch opens (S08 §4.4)', () {
    String? selectedName(BranchSelection selection) => switch (selection) {
      SelectedBranch(:final branch) => branch.info.branch.name,
      _ => null,
    };

    test('1. the branch passed in', () async {
      final center = await _center();
      expect(
        selectedName(
          pickBranch(
            center,
            requested: DemoIds.horizonAinShams,
            areaId: DemoIds.shoubra,
          ),
        ),
        'Ain Shams branch',
      );
    });

    test('2. otherwise the branch in the student\'s area', () async {
      final center = await _center();
      expect(
        selectedName(pickBranch(center, areaId: DemoIds.ainShams)),
        'Ain Shams branch',
      );
    });

    test('3. otherwise the first branch', () async {
      final center = await _center();
      expect(selectedName(pickBranch(center)), 'Shoubra branch');
      expect(
        selectedName(pickBranch(center, areaId: DemoIds.shoubraElKheima)),
        'Shoubra branch',
      );
    });

    test(
      'C-5: a requested branch that is no longer listed is never replaced',
      () async {
        final data = approvedDemoData().copyWith(
          branches: replaceWhere(
            approvedDemoData().branches,
            (b) => b.id == DemoIds.horizonAinShams,
            (b) => branchWith(b, status: ListingStatus.unlisted),
          ),
        );
        final center = await _center(data);
        expect(
          pickBranch(
            center,
            requested: DemoIds.horizonAinShams,
            areaId: DemoIds.shoubra,
          ),
          isA<RequestedBranchUnavailable>(),
          reason: 'no silent switch to the Shoubra branch',
        );
        expect(
          pickBranch(center, requested: const BranchId('never-existed')),
          isA<RequestedBranchUnavailable>(),
        );
      },
    );

    test('a center with no listed branch', () async {
      final data = approvedDemoData().copyWith(
        branches: [
          for (final b in approvedDemoData().branches)
            branchWith(b, status: ListingStatus.unlisted),
        ],
      );
      final center = await _center(data);
      expect(pickBranch(center), isA<NoListedBranches>());
    });
  });

  group('selector options', () {
    test('location sheet rows: branches by center, then Online', () async {
      final ahmed = await _teacher(DemoIds.ahmed);
      final options = locationOptions(ahmed, testFormatters);
      expect(options.map((o) => '${o.title} | ${o.subtitle} | ${o.id}'), [
        'Horizon Learning Center | Shoubra branch | demo-branch-horizon-shoubra',
        'Horizon Learning Center | Ain Shams branch | demo-branch-horizon-ain-shams',
        'Online | Classes held online | ${RoutePaths.onlineLocation}',
      ]);
      expect(options.map((o) => o.isOnline), [false, false, true]);
    });

    test('branch sheet rows: name and area', () async {
      final options = branchOptions(await _center(), testFormatters);
      expect(options.map((o) => '${o.name} | ${o.areaLabel}'), [
        'Shoubra branch | Shoubra, Cairo',
        'Ain Shams branch | Ain Shams, Cairo',
      ]);
    });
  });
}
