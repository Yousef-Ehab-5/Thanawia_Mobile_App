import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia_dashboard_kit/server_calls.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_models.dart';
import 'package:thanawia_teacher_dashboard/features/classes/class_form.dart';
import 'package:thanawia_teacher_dashboard/features/classes/independent_panel.dart';
import 'package:thanawia_teacher_dashboard/features/profile/profile_extras_panel.dart';
import 'package:thanawia_teacher_dashboard/features/sync/teacher_state.dart';

class _Teacher extends SelectedTeacher {
  @override
  TeacherAccess? build() =>
      const TeacherAccess(teacherId: 't1', teacherName: 'A Teacher');
}

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  ServerCall? call,
}) async {
  tester.view.physicalSize = const Size(1200, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        selectedTeacherProvider.overrideWith(_Teacher.new),
        clockProvider.overrideWithValue(
          FixedClock(DateTime.utc(2026, 12, 8, 10)),
        ),
        if (call != null) serverCallProvider.overrideWithValue(call),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

final _options = ClassFormOptions.fromJson(
  {
    'systems': [
      {'id': 'sys', 'name': 'General'},
    ],
    'grades': [
      {'id': 'g3', 'name': 'Secondary 3'},
    ],
    'subjects': [
      {'id': 'phy', 'name': 'Physics'},
      {'id': 'math', 'name': 'Math'},
    ],
    'years': [
      {'id': 'y', 'label': '2026-2027'},
    ],
  },
  {
    'subjects': ['phy'],
    'areas': <Object?>[],
    'branches': <Object?>[],
  },
);

void main() {
  testWidgets('an unverified teacher cannot start an independent class', (
    tester,
  ) async {
    await _pump(
      tester,
      const IndependentClassesPanel(),
      call: (function, _) async => switch (function) {
        'teacher_class_extras' => {
          'outcome': 'extras',
          'independence_problem': 'teacher_not_verified',
          'classes': <Object?>[],
          'branches': <Object?>[],
        },
        _ => {'outcome': 'ok'},
      },
    );
    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull);
    expect(find.textContaining('has not verified'), findsOneWidget);
  });

  testWidgets('without the database update the panel says so', (tester) async {
    await _pump(tester, const IndependentClassesPanel());
    expect(
      find.text('This needs a database update that has not been applied yet.'),
      findsOneWidget,
    );
  });

  testWidgets('the class form offers approved subjects and sends the class', (
    tester,
  ) async {
    Map<String, Object?>? sent;
    await _pump(
      tester,
      ClassFormDialog(
        options: _options,
        proposal: false,
        initial: const {
          'hosting': 'online',
          'delivery_mode': 'online',
          'title': 'Physics online',
          'system_id': 'sys',
          'grade_ids': ['g3'],
          'subject_id': 'phy',
          'academic_year_id': 'y',
          'price_piasters': 15000,
          'price_unit': 'per_course',
          'capacity': 30,
          'starts_on': '2027-01-10',
          'ends_on': '2027-04-10',
          'online_platform': 'Meeting app',
          'payment_instructions': 'Pay me directly',
          'slots': [
            {'day': 'monday', 'start': '17:00', 'end': '18:00'},
          ],
        },
        save: (data, _) async {
          sent = data;
          return const ServerRefusal('teacher_busy');
        },
      ),
    );
    // A subject Thanawia did not approve for the teacher is not offered.
    await tester.tap(find.text('Physics'));
    await tester.pumpAndSettle();
    expect(find.text('Math'), findsNothing);
    await tester.tap(find.text('Physics').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save draft'));
    await tester.pumpAndSettle();
    expect(sent!['hosting'], 'online');
    expect(sent!['price_piasters'], 15000);
    expect(sent!['track_scope'], 'none');
    expect(sent!['area_id'], isNull);
    // The server's refusal is shown and nothing typed is lost.
    expect(find.textContaining('already has a class'), findsOneWidget);
    expect(find.text('Physics online'), findsOneWidget);
  });

  testWidgets('a change proposal starts from the class and names it', (
    tester,
  ) async {
    final sent = <(String, Map<String, Object?>)>[];
    await _pump(
      tester,
      Consumer(
        builder: (context, ref, _) => TextButton(
          onPressed: () => proposeClassChange(context, ref, 'o9'),
          child: const Text('go'),
        ),
      ),
      call: (function, params) async {
        sent.add((function, params));
        return switch (function) {
          'teacher_class_for_change' => {
            'outcome': 'class',
            'commitments': {'bookings': 1},
            'pending': false,
            'data': {
              'branch_id': 'b1',
              'title': 'Evening physics',
              'system_id': 'sys',
              'grade_ids': ['g3'],
              'subject_id': 'phy',
              'academic_year_id': 'y',
              'price_piasters': 15000,
              'price_unit': 'per_month',
              'delivery_mode': 'in_person',
              'capacity': 20,
              'slots': [
                {'day': 'monday', 'start': '17:00', 'end': '18:00'},
              ],
            },
          },
          'class_catalog' => {
            'outcome': 'ok',
            'systems': [
              {'id': 'sys', 'name': 'General'},
            ],
            'grades': [
              {'id': 'g3', 'name': 'Secondary 3'},
            ],
            'subjects': [
              {'id': 'phy', 'name': 'Physics'},
            ],
            'years': [
              {'id': 'y', 'label': '2026-2027'},
            ],
          },
          'teacher_class_extras' => {
            'outcome': 'extras',
            'subjects': ['phy'],
            'areas': <Object?>[],
            'branches': [
              {'id': 'b1', 'center': 'A Center', 'name': 'Main'},
            ],
            'classes': <Object?>[],
          },
          _ => {'outcome': 'proposed'},
        };
      },
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    // Booked classes are explained before the form opens.
    expect(find.textContaining('Students hold seats'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Propose a change'), findsOneWidget);
    expect(find.text('Evening physics'), findsOneWidget);
    await tester.enterText(find.text('Evening physics'), 'Evening physics B');
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
    final proposal = sent
        .singleWhere((c) => c.$1 == 'teacher_propose_class')
        .$2;
    expect(proposal['p_offering_id'], 'o9');
    expect(proposal['p_branch_id'], 'b1');
    expect((proposal['p_data']! as Map)['title'], 'Evening physics B');
  });

  testWidgets('links show their review state', (tester) async {
    await _pump(
      tester,
      const ProfileExtrasPanel(),
      call: (_, _) async => {
        'outcome': 'extras',
        'extras': {
          'delivery_modes': <Object?>[],
          'links': [
            {
              'kind': 'website',
              'url': 'https://example.org',
              'status': 'pending',
            },
          ],
        },
      },
    );
    expect(find.textContaining('Waiting for review'), findsOneWidget);
    expect(find.text('Experience: not stated'), findsOneWidget);
  });
}
