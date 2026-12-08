import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia_admin_dashboard/app.dart';
import 'package:thanawia_admin_dashboard/data/admin_account_repository.dart';
import 'package:thanawia_admin_dashboard/data/admin_repository.dart';
import 'package:thanawia_admin_dashboard/data/onboarding_repository.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_sections.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_admin_dashboard/ui/admin_widgets.dart';
import 'package:thanawia_dashboard_kit/dashboard_router.dart';
import 'package:thanawia_dashboard_kit/image_picking.dart';

import 'support/fakes.dart';

// Browser refresh, typed addresses, Back/Forward and in-app refresh. The
// "address" is what the browser would hand Flutter at start-up.

Future<ProviderContainer> _start(
  WidgetTester tester, {
  String address = '/',
  FakeAccounts? accounts,
}) async {
  tester.view.physicalSize = const Size(1400, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.defaultRouteNameTestValue = address;
  addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      clockProvider.overrideWithValue(
        FixedClock(DateTime.utc(2026, 11, 28, 10)),
      ),
      adminAccountRepositoryProvider.overrideWithValue(
        accounts ?? FakeAccounts(id: 'account-1', factor: 'f1', aal2: true),
      ),
      adminRepositoryProvider.overrideWithValue(FakeAdminRepository()),
      imageFilePickerProvider.overrideWithValue(FakePicker()),
      onboardingRepositoryProvider.overrideWithValue(FakeOnboarding()),
      refreshIntervalProvider.overrideWithValue(null),
      attendancePollProvider.overrideWithValue(null),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const AdminDashboardApp(),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

/// What the browser's Back and Forward do.
Future<void> _browserGoes(WidgetTester tester, String address) async {
  await tester.binding.handlePushRoute(address);
  await tester.pumpAndSettle();
}

DashboardLocation _at(ProviderContainer c) => c.read(dashboardLocationProvider);

void main() {
  testWidgets('a refresh restores the section, filter and open record', (
    tester,
  ) async {
    final c = await _start(
      tester,
      address: '/teachers?filter=suspended&q=AD&id=t1',
    );
    expect(c.read(adminSectionProvider), AdminSection.teachers);
    final query = c.read(listQueryProvider(AdminList.teachers));
    expect((query.filter, query.search), ('suspended', 'AD'));
    expect(find.byType(DetailDialog), findsOneWidget);
    expect(find.widgetWithText(TextField, 'AD'), findsOneWidget);
  });

  testWidgets('Back closes the record; closing it clears the address', (
    tester,
  ) async {
    final c = await _start(tester, address: '/teachers?id=t1');
    expect(find.byType(DetailDialog), findsOneWidget);
    await _browserGoes(tester, '/teachers');
    expect(find.byType(DetailDialog), findsNothing);
    // Forward opens it again, and the close button removes it.
    await _browserGoes(tester, '/teachers?id=t1');
    expect(find.byType(DetailDialog), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(DetailDialog), findsNothing);
    expect(_at(c).id, isNull);
    expect(_at(c).section, 'teachers');
  });

  testWidgets('in-app refresh stays on the page, filter and record', (
    tester,
  ) async {
    final c = await _start(tester, address: '/teachers?filter=verified&id=t1');
    c.read(refreshTickProvider.notifier).refresh();
    await tester.pumpAndSettle();
    expect(_at(c).toString(), '/teachers?filter=verified&id=t1');
    expect(find.byType(DetailDialog), findsOneWidget);
  });

  testWidgets('a student search is never put in the address', (tester) async {
    final c = await _start(tester, address: '/students');
    c.read(listQueryProvider(AdminList.students).notifier).search('Mona');
    await tester.pumpAndSettle();
    expect(_at(c).toString(), '/students');
    // It is still there after visiting another section.
    c.read(adminSectionProvider.notifier).open(AdminSection.teachers);
    await tester.pumpAndSettle();
    c.read(adminSectionProvider.notifier).open(AdminSection.students);
    await tester.pumpAndSettle();
    expect(c.read(listQueryProvider(AdminList.students)).search, 'Mona');
  });

  testWidgets('a restored address still needs sign-in; sign-out forgets it', (
    tester,
  ) async {
    final accounts = FakeAccounts(factor: 'f1');
    final c = await _start(
      tester,
      address: '/teachers?id=t1',
      accounts: accounts,
    );
    expect(find.byType(DetailDialog), findsNothing);
    expect(find.text('Teachers'), findsNothing);

    final signedIn = FakeAccounts(id: 'account-1', factor: 'f1', aal2: true);
    final d = await _start(tester, address: '/teachers', accounts: signedIn);
    await signedIn.signOut();
    await tester.pumpAndSettle();
    expect(_at(d).section, '');
    expect(c, isNot(same(d)));
  });

  testWidgets('an unknown address opens the overview', (tester) async {
    final c = await _start(tester, address: '/nonsense?password=x&filter=a');
    expect(c.read(adminSectionProvider), AdminSection.overview);
    expect(_at(c).params.containsKey('password'), isFalse);
  });
}
