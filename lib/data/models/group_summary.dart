import 'package:thanawia/core/names.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/schedule_slot.dart';

/// What a student needs to recognise a class group in a list: who teaches it,
/// what, for which grades, where and when. Names only; screens format it.
final class GroupSummary with ValueEquality {
  const GroupSummary({
    required this.groupId,
    required this.teacherId,
    required this.teacherName,
    required this.subjectName,
    required this.gradeNames,
    required this.slots,
    required this.isOnline,
    this.groupLabel,
    this.centerId,
    this.centerName,
    this.branchId,
    this.branchName,
    this.areaName,
    this.address,
    this.privateGroupName,
    this.isDemo = true,
  });

  final OfferingId groupId;
  final TeacherId teacherId;
  final String teacherName;
  final String subjectName;

  /// For example "Secondary 3".
  final String gradeNames;
  final List<ScheduleSlot> slots;
  final bool isOnline;
  final String? groupLabel;
  final CenterId? centerId;
  final String? centerName;
  final BranchId? branchId;
  final String? branchName;
  final String? areaName;

  /// The branch's street address.
  final String? address;

  /// A teacher's own group; such a class has no center.
  final String? privateGroupName;
  final bool isDemo;

  /// Who decides a booking request.
  String get decider => centerId == null ? 'the teacher' : 'the center';

  /// "Physics · Omar Nabil".
  String get title => '$subjectName · $teacherName';

  /// "Online", "Nour group · Shoubra" or "Horizon Learning Center · Shoubra
  /// branch".
  String get whereLabel => isOnline
      ? 'Online'
      : privateGroupName != null
      ? [privateGroupName, areaName].whereType<String>().join(' · ')
      : [
          centerName,
          if (!sameName(branchName, centerName)) branchName,
        ].whereType<String>().join(' · ');

  @override
  List<Object?> get props => [
    groupId,
    teacherId,
    teacherName,
    subjectName,
    gradeNames,
    slots,
    isOnline,
    groupLabel,
    centerId,
    centerName,
    branchId,
    branchName,
    areaName,
    address,
    privateGroupName,
    isDemo,
  ];
}
