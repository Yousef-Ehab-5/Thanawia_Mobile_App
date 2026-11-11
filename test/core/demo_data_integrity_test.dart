import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/demo_data/demo_assignments.dart';
import 'package:thanawia/core/demo_data/demo_centers.dart';
import 'package:thanawia/core/demo_data/demo_schedules.dart';
import 'package:thanawia/core/demo_data/demo_subjects.dart';
import 'package:thanawia/core/demo_data/demo_teachers.dart';
import 'package:thanawia/core/models/verification_status.dart';

void main() {
  group('demo data integrity', () {
    test('ids are unique within each collection', () {
      expect(_dupes(demoSubjects.map((s) => s.id)), isEmpty);
      expect(_dupes(demoTeachers.map((t) => t.id)), isEmpty);
      expect(_dupes(demoCenters.map((c) => c.id)), isEmpty);
      expect(_dupes(demoBranches.map((b) => b.id)), isEmpty);
      expect(_dupes(demoAssignments.map((a) => a.id)), isEmpty);
      expect(_dupes(demoSchedules.map((s) => s.id)), isEmpty);
    });

    test('teachers reference existing subjects', () {
      final subjectIds = demoSubjects.map((s) => s.id).toSet();
      for (final t in demoTeachers) {
        expect(t.subjectIds, isNotEmpty, reason: t.id);
        expect(subjectIds.containsAll(t.subjectIds), isTrue, reason: t.id);
      }
    });

    test('branches reference existing centers and every center has one', () {
      final centerIds = demoCenters.map((c) => c.id).toSet();
      for (final b in demoBranches) {
        expect(centerIds, contains(b.centerId), reason: b.id);
      }
      final withBranches = demoBranches.map((b) => b.centerId).toSet();
      expect(withBranches, equals(centerIds));
    });

    test('assignments reference teacher, branch and a subject they teach', () {
      final teacherById = {for (final t in demoTeachers) t.id: t};
      final branchIds = demoBranches.map((b) => b.id).toSet();
      for (final a in demoAssignments) {
        final teacher = teacherById[a.teacherId];
        expect(teacher, isNotNull, reason: a.id);
        expect(branchIds, contains(a.branchId), reason: a.id);
        expect(teacher!.subjectIds, contains(a.subjectId), reason: a.id);
        expect(teacher.grades, contains(a.grade), reason: a.id);
      }
    });

    test('schedule entries reference assignments and have sane times', () {
      final assignmentIds = demoAssignments.map((a) => a.id).toSet();
      for (final s in demoSchedules) {
        expect(assignmentIds, contains(s.assignmentId), reason: s.id);
        expect(s.startTime.compareTo(s.endTime), lessThan(0), reason: s.id);
        expect(s.startDate.isBefore(s.endDate), isTrue, reason: s.id);
      }
    });

    test('demo listings never claim verification', () {
      for (final t in demoTeachers) {
        expect(t.verificationStatus, VerificationStatus.unverified);
      }
      for (final c in demoCenters) {
        expect(c.verificationStatus, VerificationStatus.unverified);
      }
    });

    test('demo phone numbers are in the fake range', () {
      final phones = [
        ...demoTeachers.map((t) => t.contactPhone),
        ...demoTeachers.map((t) => t.whatsappNumber),
        ...demoCenters.map((c) => c.contactPhone),
        ...demoBranches.map((b) => b.phone),
      ];
      for (final phone in phones) {
        expect(phone, startsWith('+20 10 0000 '), reason: phone);
      }
    });
  });
}

Set<String> _dupes(Iterable<String> ids) {
  final seen = <String>{};
  return {
    for (final id in ids)
      if (!seen.add(id)) id,
  };
}
