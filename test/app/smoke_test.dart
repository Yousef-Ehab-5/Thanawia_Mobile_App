import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:thanawia/app/app.dart';
import 'package:thanawia/core/app_providers.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  Widget app() => ProviderScope(
    overrides: [clockProvider.overrideWithValue(() => DateTime(2026, 11, 11))],
    child: const ThanawiaApp(),
  );

  testWidgets('home shows subjects, teachers and centers', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    expect(find.text('Subjects'), findsOneWidget);
    expect(find.text('Teachers'), findsOneWidget);
    expect(find.text('Hossam Farid'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Bridge Center'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Centers'), findsOneWidget);
    expect(find.text('Al-Nour Educational Center'), findsWidgets);
  });

  testWidgets('search by subject, open profile, then branch', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.search_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Chemistry');
    await tester.pumpAndSettle();

    expect(find.text('Karim Abdelaziz'), findsOneWidget);
    expect(find.text('Hossam Farid'), findsNothing);

    await tester.tap(find.text('Karim Abdelaziz'));
    await tester.pumpAndSettle();
    expect(find.text('Teaching locations'), findsOneWidget);
    expect(find.text('Al-Nour Educational Center'), findsOneWidget);
    // The suspended Wednesday slot must not be shown.
    expect(find.text('Wednesday'), findsNothing);

    await tester.tap(find.text('Al-Nour Educational Center'));
    await tester.pumpAndSettle();
    expect(find.text('Teachers at this branch'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Schedule'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Schedule'), findsOneWidget);
    expect(find.text('Sunday'), findsWidgets);
  });

  testWidgets('favorite toggle persists into the Favorites tab', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.favorite_outline).first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Favorites'));
    await tester.pumpAndSettle();
    expect(find.text('No favorites yet'), findsNothing);
    expect(find.byIcon(Icons.favorite), findsWidgets);
  });

  testWidgets('never shows ratings or verified badges', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.star), findsNothing);
    expect(find.textContaining('Verified'), findsNothing);
  });
}
