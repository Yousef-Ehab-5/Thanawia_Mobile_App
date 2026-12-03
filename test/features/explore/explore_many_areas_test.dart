import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_listings_repository.dart';
import 'package:thanawia/data/demo/demo_profile_repository.dart';
import 'package:thanawia/data/listings/listing_query.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/listings/listings_repository.dart';
import 'package:thanawia/data/models/area.dart';
import 'package:thanawia/data/models/grade.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/subject.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/design_system/widgets/app_chips.dart';
import 'package:thanawia/design_system/widgets/app_selector.dart';
import 'package:thanawia/features/explore/presentation/explore_notifier.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/app_harness.dart';
import '../../helpers/screen_size.dart';

// With many areas (geography is managed data) the Explore filter keeps its
// approved chips up to eight areas and becomes a searchable choice beyond that;
// new areas reach the filter without an app update.

List<Area> _manyAreas() {
  const extra = [
    ('dokki', 'Dokki', 'Giza', 'الدقي', 'الجيزة'),
    ('maadi', 'Maadi', 'Cairo', 'المعادي', 'القاهرة'),
    ('nasr-city', 'Nasr City', 'Cairo', 'مدينة نصر', 'القاهرة'),
    ('heliopolis', 'Heliopolis', 'Cairo', 'مصر الجديدة', 'القاهرة'),
    ('haram', 'Haram', 'Giza', 'الهرم', 'الجيزة'),
    ('faisal', 'Faisal', 'Giza', 'فيصل', 'الجيزة'),
    ('zamalek', 'Zamalek', 'Cairo', 'الزمالك', 'القاهرة'),
    ('new-cairo', 'New Cairo', 'Cairo', 'القاهرة الجديدة', 'القاهرة'),
    ('old-cairo', 'Old Cairo', 'Cairo', null, null),
  ];
  return [
    ...bundledStudyCatalog.areas,
    for (var i = 0; i < extra.length; i++)
      Area(
        id: AreaId(extra[i].$1),
        name: extra[i].$2,
        nameAr: extra[i].$4,
        governorate: extra[i].$3,
        governorateAr: extra[i].$5,
        sortOrder: 10 + i,
      ),
  ];
}

Future<ProviderContainer> _open(WidgetTester tester, List<Area> areas) async {
  setPhoneScreen(tester, widthDp: 393, heightDp: 1000);
  final clock = FixedClock(DateTime.utc(2026, 11, 17, 12));
  final data = approvedDemoData();
  final List<Override> overrides = [
    ...demoOverrides(
      listings: DemoListingsRepository(
        clock: clock,
        data: data.copyWith(areas: areas),
      ),
      profile: DemoProfileRepository(
        initial: const StudentPreferences(
          areaId: DemoIds.shoubra,
          gradeId: DemoIds.secondary3,
        ),
      ),
      clock: clock,
    ),
    // The areas come from the database (here: the listings above).
    dynamicAreasProvider.overrideWithValue(true),
    areasRefreshProvider.overrideWithValue(null),
  ];
  final container = await startThanawia(tester, overrides: overrides);
  await tester.tap(find.bySemanticsLabel('Explore, tab, 2 of 4'));
  await tester.pumpAndSettle();
  return container;
}

void main() {
  setUpAll(loadInterFont);

  testWidgets('up to eight areas keep the approved chips', (tester) async {
    await _open(tester, bundledStudyCatalog.areas);
    await tester.tap(find.byType(AppFilterButton));
    await tester.pumpAndSettle();
    expect(find.byType(AppSelectorField), findsNothing);
    expect(find.widgetWithText(AppChoiceChip, 'Shoubra'), findsOneWidget);
  });

  testWidgets('with many areas the filter is a searchable choice', (
    tester,
  ) async {
    final container = await _open(tester, _manyAreas());
    await tester.tap(find.byType(AppFilterButton));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppChoiceChip, 'Shoubra'), findsNothing);
    expect(find.byType(AppSelectorField), findsOneWidget);

    await tester.tap(find.byType(AppSelectorField));
    await tester.pumpAndSettle();
    // Arabic finds Dokki (the way people type it, with a different alef).
    await tester.enterText(find.byType(TextField).last, 'الدقى');
    await tester.pumpAndSettle();
    expect(find.text('Dokki, Giza'), findsOneWidget);
    expect(find.text('Maadi, Cairo'), findsNothing);
    await tester.tap(find.text('Dokki, Giza'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Show '));
    await tester.pumpAndSettle();
    expect(
      container.read(exploreNotifierProvider).filters.areaId,
      const AreaId('dokki'),
    );
  });

  testWidgets('a new area appears in the filter without a restart', (
    tester,
  ) async {
    setPhoneScreen(tester, widthDp: 393, heightDp: 1000);
    final clock = FixedClock(DateTime.utc(2026, 11, 17, 12));
    final listings = _MutableAreas(
      DemoListingsRepository(clock: clock),
      bundledStudyCatalog.areas,
    );
    final container = await startThanawia(
      tester,
      overrides: [
        ...demoOverrides(
          listings: listings,
          profile: DemoProfileRepository(
            initial: const StudentPreferences(
              areaId: DemoIds.shoubra,
              gradeId: DemoIds.secondary3,
            ),
          ),
          clock: clock,
        ),
        dynamicAreasProvider.overrideWithValue(true),
        areasRefreshProvider.overrideWithValue(null),
      ],
    );
    await tester.tap(find.bySemanticsLabel('Explore, tab, 2 of 4'));
    await tester.pumpAndSettle();
    expect(
      container.read(exploreNotifierProvider).reference!.areas,
      hasLength(3),
    );

    // An administrator adds areas; the next read of the list brings them.
    listings.current = _manyAreas();
    container.invalidate(liveAreasProvider);
    await container.read(liveAreasProvider.future);
    await tester.pumpAndSettle();
    expect(
      container.read(exploreNotifierProvider).reference!.areas,
      hasLength(12),
    );
  });
}

/// A catalog whose list of areas an administrator can change while the app is
/// open; everything else is the demo's.
final class _MutableAreas implements ListingsRepository {
  _MutableAreas(this._base, this.current);

  final ListingsRepository _base;
  List<Area> current;

  @override
  Future<Result<List<Area>>> areas() async => Ok(List.of(current));

  @override
  Future<Result<List<Subject>>> subjects() => _base.subjects();

  @override
  Future<Result<List<Grade>>> grades() => _base.grades();

  @override
  Future<Result<Map<AcademicTrackId, Set<SubjectId>>?>> trackSubjects() =>
      _base.trackSubjects();

  @override
  Future<Result<ListingPage<TeacherSummary>>> searchTeachers(
    TeacherSearch search,
  ) => _base.searchTeachers(search);

  @override
  Future<Result<ListingPage<CenterSummary>>> searchCenters(
    CenterSearch search,
  ) => _base.searchCenters(search);

  @override
  Future<Result<TeacherProfile>> teacherProfile(TeacherId id) =>
      _base.teacherProfile(id);

  @override
  Future<Result<CenterProfile>> centerProfile(CenterId id) =>
      _base.centerProfile(id);
}
