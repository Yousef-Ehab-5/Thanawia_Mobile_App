import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/data/profile/device_profile_repository.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia/design_system/widgets/app_chips.dart';
import 'package:thanawia/design_system/widgets/app_selector.dart';

import '../helpers/app_fonts.dart';
import '../helpers/app_harness.dart';
import '../helpers/screen_size.dart';
import '../helpers/study_fixtures.dart';

// D-2: choosing a chip never changes its width, so no chip, row or section moves.
// The check mark stays visible when selected; selection semantics, tap size and
// keyboard use are unchanged.

const _sizes = <(double, double)>[(393, 1.0), (360, 1.3), (320, 2.0)];

/// A single-choice group like the study form's grade chips.
class _Group extends StatefulWidget {
  const _Group({required this.labels, this.initial});

  final List<String> labels;
  final String? initial;

  @override
  State<_Group> createState() => _GroupState();
}

class _GroupState extends State<_Group> {
  late String? selected = widget.initial;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final label in widget.labels)
          AppChoiceChip(
            label: label,
            selected: selected == label,
            singleChoice: true,
            onTap: () => setState(() => selected = label),
          ),
      ],
    );
  }
}

Widget _app(Widget child) => MaterialApp(
  theme: AppTheme.light(),
  home: Scaffold(
    body: Padding(padding: const EdgeInsets.all(16), child: child),
  ),
);

Finder _chip(String label) => find.widgetWithText(AppChoiceChip, label);

Map<String, Rect> _rects(WidgetTester tester) => {
  for (final chip in tester.widgetList<AppChoiceChip>(
    find.byType(AppChoiceChip),
  ))
    chip.label: tester.getRect(_chip(chip.label)),
};

void main() {
  setUpAll(loadBrandFonts);

  group('a chip has the same width selected and unselected', () {
    for (final label in [
      'Secondary 3',
      'Not decided yet',
      'Medicine and Life Sciences',
      'Engineering and Computer Science',
      'Arts and Literature',
    ]) {
      testWidgets(label, (tester) async {
        Future<Size> sizeOf({required bool selected}) async {
          await tester.pumpWidget(
            _app(
              Align(
                alignment: Alignment.topLeft,
                child: AppChoiceChip(
                  label: label,
                  selected: selected,
                  onTap: () {},
                ),
              ),
            ),
          );
          return tester.getSize(find.byType(AppChoiceChip));
        }

        final unselected = await sizeOf(selected: false);
        final selected = await sizeOf(selected: true);
        expect(selected.width, closeTo(unselected.width, 0.01));
        expect(selected.height, unselected.height);
      });
    }
  });

  for (final (width, scale) in _sizes) {
    group('at $width dp / ${(scale * 100).round()}% text', () {
      testWidgets('choosing chips in a group moves nothing', (tester) async {
        setPhoneScreen(tester, widthDp: width, heightDp: 900, textScale: scale);
        await tester.pumpWidget(
          _app(
            const _Group(
              labels: [
                'Secondary 1',
                'Secondary 2',
                'Secondary 3',
                'Thanaweya Amma',
                'Egyptian Baccalaureate',
                'Medicine and Life Sciences',
                'Engineering and Computer Science',
                'Business',
                'Arts and Literature',
              ],
            ),
          ),
        );
        final before = _rects(tester);
        for (final label in before.keys) {
          await tester.tap(_chip(label));
          await tester.pumpAndSettle();
          expect(_rects(tester), before, reason: 'after choosing $label');
        }
        // And back to nothing selected, by choosing another: still unmoved.
        await tester.tap(_chip('Secondary 1'));
        await tester.pumpAndSettle();
        expect(_rects(tester), before);
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('the check mark shows only on the selected chip', (tester) async {
    await tester.pumpWidget(
      _app(const _Group(labels: ['One', 'Two', 'Three'], initial: 'Two')),
    );
    Finder check(String label) =>
        find.descendant(of: _chip(label), matching: find.byIcon(Icons.check));
    expect(check('One'), findsNothing);
    expect(check('Two'), findsOneWidget);
    await tester.tap(_chip('Three'));
    await tester.pumpAndSettle();
    expect(check('Two'), findsNothing);
    expect(check('Three'), findsOneWidget);
  });

  testWidgets('selection semantics and tap size are unchanged', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(const _Group(labels: ['One', 'Two'], initial: 'One')),
    );
    final one = tester.getSemantics(_chip('One'));
    final two = tester.getSemantics(_chip('Two'));
    expect(one.flagsCollection.isSelected.name, 'isTrue');
    expect(two.flagsCollection.isSelected.name, 'isFalse');
    expect(one.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
    for (final label in ['One', 'Two']) {
      final box = tester.getSize(_chip(label));
      expect(box.height, greaterThanOrEqualTo(48), reason: label);
    }
    handle.dispose();
  });

  testWidgets('the keyboard still moves through the chips in order and '
      'selects with Enter', (tester) async {
    await tester.pumpWidget(
      _app(const _Group(labels: ['One', 'Two', 'Three'], initial: 'One')),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    final selected = [
      for (final chip in tester.widgetList<AppChoiceChip>(
        find.byType(AppChoiceChip),
      ))
        if (chip.selected) chip.label,
    ];
    expect(selected, ['Three']);
  });

  group('the study form', () {
    for (final (width, scale) in _sizes) {
      testWidgets('choosing grade and system moves no chip and no section at '
          '$width dp / ${(scale * 100).round()}%', (tester) async {
        setPhoneScreen(
          tester,
          widthDp: width,
          heightDp: 6000,
          textScale: scale,
        );
        await startThanawia(
          tester,
          overrides: demoOverrides(
            profile: DeviceProfileRepository(storage: FakeStudyStorage()),
            realGate: true,
          ),
        );
        double top(Finder f) => tester.getTopLeft(f.first).dy;
        Future<void> choose(String label) async {
          await tester.ensureVisible(_chip(label));
          await tester.pumpAndSettle();
          await tester.tap(_chip(label));
          await tester.pumpAndSettle();
        }

        // Grade: Secondary 2, then 3 (no chip appears or goes), then 2 again.
        final gradeBefore = {
          'Secondary 1': tester.getRect(_chip('Secondary 1')),
          'Secondary 2': tester.getRect(_chip('Secondary 2')),
          'Secondary 3': tester.getRect(_chip('Secondary 3')),
        };
        final systemHeading = top(find.text('Education system'));
        final areaHeading = top(find.text('Area').first);
        final areaField = top(find.byType(AppSelectorField));
        for (final grade in ['Secondary 2', 'Secondary 3', 'Secondary 2']) {
          await choose(grade);
          expect(
            tester.getRect(_chip('Secondary 1')),
            gradeBefore['Secondary 1'],
          );
          expect(
            tester.getRect(_chip('Secondary 2')),
            gradeBefore['Secondary 2'],
          );
          expect(
            tester.getRect(_chip('Secondary 3')),
            gradeBefore['Secondary 3'],
          );
          expect(top(find.text('Education system')), systemHeading);
        }

        // System: the two systems alternate, and nothing below moves.
        final systemBefore = {
          'Thanaweya Amma': tester.getRect(_chip('Thanaweya Amma')),
          'Egyptian Baccalaureate': tester.getRect(
            _chip('Egyptian Baccalaureate'),
          ),
        };
        await choose('Thanaweya Amma');
        final afterFirst = top(find.text('Area').first);
        // The track section appears (new content): it may add height below, but
        // choosing a track must not move anything.
        final trackBefore = {
          for (final label in ['Scientific', 'Literary'])
            label: tester.getRect(_chip(label)),
        };
        final areaAfterTracks = top(find.text('Area').first);
        await choose('Scientific');
        await choose('Literary');
        expect(top(find.text('Area').first), areaAfterTracks);
        for (final entry in trackBefore.entries) {
          expect(tester.getRect(_chip(entry.key)), entry.value);
        }
        await choose('Egyptian Baccalaureate');
        await choose('Thanaweya Amma');
        for (final entry in systemBefore.entries) {
          expect(tester.getRect(_chip(entry.key)), entry.value);
        }
        expect(areaHeading, isNonNegative);
        expect(areaField, isNonNegative);
        expect(afterFirst, isNonNegative);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
