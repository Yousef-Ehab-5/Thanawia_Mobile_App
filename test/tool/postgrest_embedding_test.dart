import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Since migration 29, `teachers` reaches `subjects` two ways: the main subject
// (teachers.main_subject_id) and the approved subjects (teacher_subjects). An
// API query that embeds `subjects` from `teachers` without naming the link is
// refused by the database API as ambiguous (PGRST201). That broke the Center
// Dashboard's Teachers and Profile pages and the Teacher Dashboard's profile on
// 1 Dec 2026. This guard reads the Dart sources of the four applications and
// the dashboard kit and fails on any such query.

/// The select strings of [source] whose rows come from `teachers` (a
/// `.from('teachers')` query, or a `teachers(...)` embed) and that embed
/// `subjects` without naming the relationship.
List<String> ambiguousTeacherSubjectEmbeds(String source) {
  // Adjacent string literals ('a' 'b', over several lines) are one string.
  final joined = source.replaceAll(RegExp(r"'\s*\n\s*'"), '');
  final found = <String>[];
  final select = RegExp(r"\.select\(\s*(?://[^\n]*\n\s*)*'([^']*)'");
  for (final m in select.allMatches(joined)) {
    final columns = m.group(1)!;
    final before = joined.substring((m.start - 250).clamp(0, m.start), m.start);
    final fromTeachers =
        RegExp(
          r"\.from\('([a-z_]+)'\)",
        ).allMatches(before).lastOrNull?.group(1) ==
        'teachers';
    final unnamed = RegExp(r'(^|[,(])subjects\(');
    final embedsFromTeachers = RegExp(
      r'teachers\(([^()]|\([^()]*\))*?(^|[,(])subjects\(',
    ).hasMatch(columns);
    if ((fromTeachers && unnamed.hasMatch(columns)) || embedsFromTeachers) {
      found.add(columns);
    }
  }
  return found;
}

void main() {
  test('the rule catches the ambiguous forms and accepts the named one', () {
    expect(
      ambiguousTeacherSubjectEmbeds(
        "x.from('teachers').select('id,name,subjects(name)')",
      ),
      hasLength(1),
    );
    expect(
      ambiguousTeacherSubjectEmbeds(
        "x.from('teacher_center_affiliations')\n"
        "  .select('teacher_id,teachers(name,subjects(name))')",
      ),
      hasLength(1),
    );
    expect(
      ambiguousTeacherSubjectEmbeds(
        "x.from('teachers').select('id,subjects!teachers_main_subject_id_fkey(name)')",
      ),
      isEmpty,
    );
    // From offerings there is one link only: fine.
    expect(
      ambiguousTeacherSubjectEmbeds(
        "x.from('offerings').select('id,teachers(name),subjects(name)')",
      ),
      isEmpty,
    );
  });

  test('no application queries teachers with an unnamed subjects embed', () {
    final roots = [
      'lib',
      for (final d in Directory('apps').listSync().whereType<Directory>())
        '${d.path}/lib',
      for (final d in Directory('packages').listSync().whereType<Directory>())
        '${d.path}/lib',
    ];
    final problems = <String>[];
    for (final root in roots) {
      final dir = Directory(root);
      if (!dir.existsSync()) continue;
      for (final f in dir.listSync(recursive: true).whereType<File>()) {
        if (!f.path.endsWith('.dart')) continue;
        for (final q in ambiguousTeacherSubjectEmbeds(f.readAsStringSync())) {
          problems.add('${f.path}: $q');
        }
      }
    }
    expect(problems, isEmpty);
  });
}
