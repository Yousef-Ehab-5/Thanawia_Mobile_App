"""One-off editor for the Geography page lint and the Admin Dashboard tests.

Run from the repository root; every replacement must match exactly once.
"""

import io

BS = chr(92)


def edit(path, pairs):
    s = io.open(path, encoding="utf-8", newline="").read()
    crlf = "\r\n" in s
    s = s.replace("\r\n", "\n")
    for a, b in pairs:
        assert s.count(a) == 1, (path, a[:70], s.count(a))
        s = s.replace(a, b)
    if crlf:
        s = s.replace("\n", "\r\n")
    io.open(path, "w", encoding="utf-8", newline="").write(s)


edit(
    "apps/admin_dashboard/lib/features/geography/geography_page.dart",
    [
        (
            "        '${area.centers} ${area.centers == 1 ? 'center' : 'centers'}, '\n"
            "            '${area.centersListed} listed',",
            "        '${area.centers} ${area.centers == 1 ? 'center' : 'centers'}, ${area.centersListed} listed',",
        )
    ],
)

new_tests = """  group('geography', () {
    testWidgets('lists governorates and areas with usage, English and Arabic', (
      tester,
    ) async {
      await _start(
        tester,
        repo: FakeAdminRepository(),
        section: AdminSection.geography,
      );
      expect(find.text('Cairo'), findsWidgets);
      expect(find.text('Qalyubia'), findsWidgets);
      expect(find.textContaining('Shoubra'), findsWidgets);
      expect(find.textContaining('Dokki'), findsWidgets);
      expect(find.textContaining('0 centers, 0 listed'), findsWidgets);
    });

    testWidgets('search finds an area by its Arabic name', (tester) async {
      await _start(
        tester,
        repo: FakeAdminRepository(),
        section: AdminSection.geography,
      );
      await tester.enterText(
        find.byType(TextField).first,
        'ARABIC_SHOUBRA',
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Shoubra'), findsWidgets);
      expect(find.textContaining('Dokki'), findsNothing);
      await tester.enterText(find.byType(TextField).first, 'zzz');
      await tester.pumpAndSettle();
      expect(find.text('No place matches'), findsOneWidget);
    });

    testWidgets('a duplicate is stopped before saving', (tester) async {
      final repo = FakeAdminRepository();
      await _start(tester, repo: repo, section: AdminSection.geography);
      await tester.tap(find.text('Add area'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'English name'),
        'Dokki',
      );
      await tester.pumpAndSettle();
      // The fixture says an exact duplicate exists: the button is disabled.
      expect(find.textContaining('already exists'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Add the area'),
            )
            .onPressed,
        isNull,
      );
      expect(repo.calls.any((c) => c.startsWith('saveArea')), isFalse);
    });

    testWidgets('an owner turns an area off with a reason', (tester) async {
      final repo = FakeAdminRepository();
      await _start(tester, repo: repo, section: AdminSection.geography);
      await tester.tap(find.byType(Switch).at(1));
      await tester.pumpAndSettle();
      await _reason(tester, 'Not served any more', 'Turn off');
      expect(
        repo.calls.where((c) => c.startsWith('geoActive:')).single,
        contains(':false:Not served any more'),
      );
    });

    testWidgets('every unused place offers delete', (tester) async {
      await _start(
        tester,
        repo: FakeAdminRepository(),
        section: AdminSection.geography,
      );
      expect(find.byIcon(Icons.delete_outline), findsWidgets);
      expect(find.text('In use'), findsNothing);
    });
  });

""".replace("ARABIC_SHOUBRA", BS + "u0634" + BS + "u0628" + BS + "u0631" + BS + "u0627")

edit(
    "apps/admin_dashboard/test/admin_dashboard_test.dart",
    [
        (
            "      repo.calls.where((c) => c.startsWith('catalogActive:area:')).single,",
            "      repo.calls.where((c) => c.startsWith('catalogActive:system:')).single,",
        ),
        (
            "  testWidgets('analytics: rates with their definitions', (tester) async {",
            new_tests + "  testWidgets('analytics: rates with their definitions', (tester) async {",
        ),
    ],
)
print("edited")
