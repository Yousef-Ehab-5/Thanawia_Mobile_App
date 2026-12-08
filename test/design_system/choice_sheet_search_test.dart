import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia/design_system/widgets/app_choice_sheet.dart';

import '../helpers/app_fonts.dart';
import '../helpers/screen_size.dart';

// The choice sheet with search (geography: a long list of areas, matched in
// English and Arabic). A short list keeps the approved look: no search field.

class _Host extends StatefulWidget {
  const _Host({required this.options, this.emptyLabel, this.searchHint});

  final List<AppChoiceOption<String>> options;
  final String? emptyLabel;
  final String? searchHint;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  String result = 'nothing yet';

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextButton(
            onPressed: () async {
              final value = await showAppChoiceSheet<String>(
                context: context,
                title: 'Choose area',
                closeLabel: 'Close',
                options: widget.options,
                searchHint: widget.searchHint,
                clearSearchLabel: 'Clear search',
                noMatchLabel: 'No area matches your search.',
                emptyLabel: widget.emptyLabel,
              );
              if (mounted) setState(() => result = value ?? 'dismissed');
            },
            child: const Text('open'),
          ),
          Text('result: $result'),
        ],
      ),
    ),
  );
}

List<AppChoiceOption<String>> _areas(int n) => [
  for (var i = 1; i <= n; i++)
    AppChoiceOption(
      value: 'area-$i',
      label: 'Area $i, Cairo',
      searchText: i == 3 ? 'الدقي' : null,
    ),
];

Future<void> _open(WidgetTester tester, Widget host) async {
  setPhoneScreen(tester, widthDp: 393);
  await tester.pumpWidget(MaterialApp(theme: AppTheme.light(), home: host));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadBrandFonts);

  testWidgets('a long list gets a search field that filters rows', (
    tester,
  ) async {
    await _open(tester, _Host(options: _areas(12), searchHint: 'Search areas'));
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Area 1, Cairo'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'area 11');
    await tester.pumpAndSettle();
    expect(find.text('Area 11, Cairo'), findsOneWidget);
    expect(find.text('Area 2, Cairo'), findsNothing);
  });

  testWidgets('the search also matches the extra (Arabic) words', (
    tester,
  ) async {
    await _open(tester, _Host(options: _areas(12), searchHint: 'Search areas'));
    // With and without the hamza and short vowels the way people type.
    await tester.enterText(find.byType(TextField), 'الدقي');
    await tester.pumpAndSettle();
    expect(find.text('Area 3, Cairo'), findsOneWidget);
    expect(find.text('Area 4, Cairo'), findsNothing);
  });

  testWidgets('nothing matching says so, and choosing a row returns it', (
    tester,
  ) async {
    await _open(tester, _Host(options: _areas(12), searchHint: 'Search areas'));
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No area matches your search.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'area 5');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Area 5, Cairo'));
    await tester.pumpAndSettle();
    expect(find.text('result: area-5'), findsOneWidget);
  });

  testWidgets('a short list keeps the approved look: no search field', (
    tester,
  ) async {
    await _open(tester, _Host(options: _areas(3), searchHint: 'Search areas'));
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Area 1, Cairo'), findsOneWidget);
  });

  testWidgets('no rows at all shows the message instead of an empty sheet', (
    tester,
  ) async {
    await _open(
      tester,
      const _Host(
        options: [],
        searchHint: 'Search areas',
        emptyLabel: 'The list of areas could not be loaded.',
      ),
    );
    expect(find.text('The list of areas could not be loaded.'), findsOneWidget);
  });

  testWidgets('the search sheet fits at 320 dp and 200% text', (tester) async {
    setPhoneScreen(tester, widthDp: 320, heightDp: 640, textScale: 2);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: _Host(options: _areas(12), searchHint: 'Search areas'),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'area 11');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Area 11, Cairo'), findsOneWidget);
  });
}
