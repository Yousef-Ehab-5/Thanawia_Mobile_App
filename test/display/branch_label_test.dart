import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/names.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/models/area.dart';
import 'package:thanawia/data/models/branch.dart';
import 'package:thanawia/data/models/education_center.dart';
import 'package:thanawia/data/models/group_summary.dart';
import 'package:thanawia/data/models/ids.dart';

import '../helpers/display.dart';

// A branch entered with its center's own name is called by its area. The names
// are placeholders for the test.

BranchInfo _info(String centerName, String branchName) => BranchInfo(
  center: EducationCenter(
    id: const CenterId('c1'),
    name: centerName,
    isDemo: false,
  ),
  branch: Branch(
    id: const BranchId('b1'),
    centerId: const CenterId('c1'),
    name: branchName,
    areaId: const AreaId('a1'),
    isDemo: false,
    sortOrder: 1,
  ),
  area: Area(
    id: const AreaId('a1'),
    name: 'Placeholder Area',
    governorate: 'Cairo',
    sortOrder: 1,
  ),
);

void main() {
  test('names are the same ignoring case and extra spaces', () {
    expect(sameName('Test  Center ', 'test center'), isTrue);
    expect(sameName('Test Center', 'Test Center 2'), isFalse);
    expect(sameName(null, null), isFalse);
  });

  test('a branch named like its center is called by its area', () {
    expect(
      testFormatters.branchLabel(_info('Test Center', 'test center')),
      'Placeholder Area branch',
    );
  });

  test('a branch with its own name keeps it', () {
    expect(
      testFormatters.branchLabel(_info('Test Center', 'Station Street')),
      'Station Street',
    );
  });

  test('a class says the name once', () {
    String where(String center, String branch) => GroupSummary(
      groupId: const OfferingId('o1'),
      teacherId: const TeacherId('t1'),
      teacherName: 'Teacher',
      subjectName: 'Subject',
      gradeNames: 'Grade',
      centerName: center,
      branchName: branch,
      isOnline: false,
      slots: const [],
    ).whereLabel;
    expect(where('Test Center', 'Test Center'), 'Test Center');
    expect(where('Test Center', 'Annex'), 'Test Center · Annex');
  });
}
