import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/models/area.dart';
import 'package:thanawia/data/models/branch.dart';
import 'package:thanawia/data/models/education_center.dart';
import 'package:thanawia/data/models/grade.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/data/models/price.dart';
import 'package:thanawia/data/models/schedule_slot.dart';
import 'package:thanawia/data/models/subject.dart';
import 'package:thanawia/data/models/teacher.dart';
import 'package:thanawia/data/models/verification.dart';

// Read models: what `ListingsRepository` returns to ViewModels. They join the
// stored records (teacher, center, branch, offering, subject, grade, area) so a
// ViewModel never looks anything up, and they contain only PUBLISHED records
// and only slots that are CURRENT today. Values such as "From" prices and
// "last verified" dates are derived here on demand, never stored (ADR-001).
// Display text (e.g. "From EGP 200 / session") is produced by ViewModels.

/// A published branch with its area and center.
final class BranchInfo {
  const BranchInfo({
    required this.branch,
    required this.area,
    required this.center,
  });

  final Branch branch;
  final Area area;
  final EducationCenter center;
}

/// A published offering with everything needed to show it.
final class OfferingInfo {
  OfferingInfo({
    required this.offering,
    required this.subject,
    required Iterable<Grade> grades,
    required Iterable<ScheduleSlot> currentSlots,
    this.branch,
  }) : grades = List.unmodifiable(grades),
       currentSlots = List.unmodifiable(currentSlots);

  final Offering offering;
  final Subject subject;

  /// The offering's grades, lowest level first.
  final List<Grade> grades;

  /// The location, or `null` for online classes.
  final BranchInfo? branch;

  /// Slots that apply today, Saturday first. Empty → "Schedule not available".
  final List<ScheduleSlot> currentSlots;

  OfferingId get id => offering.id;
  TeachingMode get mode => offering.mode;
  bool get isOnline => branch == null;

  /// `null` → "Price not available" (T-4).
  Price? get price => offering.price;

  /// Date of the offering's latest verification, if any.
  CalendarDate? get verifiedOn => offering.verification?.verifiedOn;
}

/// A teacher in Home and Explore results.
final class TeacherSummary {
  TeacherSummary({
    required this.teacher,
    required this.mainSubject,
    required Iterable<OfferingInfo> offerings,
    required Iterable<OfferingInfo> matchingOfferings,
  }) : offerings = List.unmodifiable(offerings),
       matchingOfferings = List.unmodifiable(matchingOfferings);

  final Teacher teacher;
  final Subject mainSubject;

  /// All of the teacher's published offerings, in any area or grade. Used for
  /// "· +{n} more" areas on cards.
  final List<OfferingInfo> offerings;

  /// The offerings that satisfy the search (never empty in results). Card
  /// prices, areas and modes come from these only (R-1).
  final List<OfferingInfo> matchingOfferings;

  /// Most recent verification of any of the teacher's offerings. Used for the
  /// "most recently verified first" order (H-2, S05 §4.8).
  CalendarDate? get lastVerifiedOn =>
      latestDate(offerings.map((o) => o.verifiedOn));

  /// Price for the card, from the matching offerings only (R-1).
  PriceSummary? get matchingPrice =>
      PriceSummary.of(matchingOfferings.map((o) => o.price));
}

/// A center in Home and Explore results.
final class CenterSummary {
  CenterSummary({
    required this.center,
    required Iterable<BranchInfo> branches,
    required Iterable<BranchInfo> matchingBranches,
    required Iterable<OfferingInfo> matchingOfferings,
  }) : branches = List.unmodifiable(branches),
       matchingBranches = List.unmodifiable(matchingBranches),
       matchingOfferings = List.unmodifiable(matchingOfferings);

  final EducationCenter center;

  /// All published branches, in the center's order ("{n} branches").
  final List<BranchInfo> branches;

  /// Branches inside the search scope that matched, in the center's order. The
  /// first one is pre-selected when the center profile opens (S05 §4.6).
  final List<BranchInfo> matchingBranches;

  /// The offerings at [matchingBranches] that satisfy the filters (R-2).
  final List<OfferingInfo> matchingOfferings;

  /// Most recent branch verification ("most recently verified first").
  CalendarDate? get lastVerifiedOn =>
      latestDate(branches.map((b) => b.branch.verification?.verifiedOn));

  /// Subjects of the matching offerings, in curriculum order, without repeats.
  List<Subject> get matchingSubjects {
    final byId = {for (final o in matchingOfferings) o.subject.id: o.subject};
    return byId.values.toList()
      ..sort((a, b) => a.curriculumOrder.compareTo(b.curriculumOrder));
  }
}

/// One place where a teacher teaches: a branch, or Online (S07 §4.5).
final class TeachingLocationDetails {
  TeachingLocationDetails({
    required this.location,
    required Iterable<OfferingInfo> offerings,
    this.branch,
  }) : offerings = List.unmodifiable(offerings);

  final TeachingLocation location;

  /// `null` for Online.
  final BranchInfo? branch;

  /// The teacher's offerings here (one block each on the profile, T-5), ordered
  /// by their first current slot.
  final List<OfferingInfo> offerings;

  TeachingMode get mode => location.mode;

  /// The **oldest** verification among the offerings here, so a "last
  /// verified" line never makes any shown offering look fresher than it is.
  CalendarDate? get verifiedOn =>
      earliestDate(offerings.map((o) => o.verifiedOn));
}

/// Everything the teacher profile shows (S07).
final class TeacherProfile {
  TeacherProfile({
    required this.teacher,
    required this.mainSubject,
    required Iterable<TeachingLocationDetails> locations,
  }) : locations = List.unmodifiable(locations);

  final Teacher teacher;
  final Subject mainSubject;

  /// Branches (by center name, then the center's branch order), then Online.
  final List<TeachingLocationDetails> locations;

  /// All grades taught, lowest level first (e.g. "Secondary 2 & 3").
  List<Grade> get grades {
    final byId = {
      for (final location in locations)
        for (final offering in location.offerings)
          for (final grade in offering.grades) grade.id: grade,
    };
    return byId.values.toList()..sort((a, b) => a.level.compareTo(b.level));
  }
}

/// A teacher at one branch (center profile rows).
final class BranchTeacher {
  BranchTeacher({
    required this.teacher,
    required this.mainSubject,
    required Iterable<OfferingInfo> offerings,
    required this.lastVerifiedOn,
  }) : offerings = List.unmodifiable(offerings);

  final Teacher teacher;
  final Subject mainSubject;

  /// The teacher's offerings **at this branch** only.
  final List<OfferingInfo> offerings;

  /// The teacher's most recent verification overall (same value as on Home
  /// and Explore, so teachers are ordered the same way everywhere).
  final CalendarDate? lastVerifiedOn;

  /// Price for the row: this branch's offerings only (S08 §4.5).
  PriceSummary? get price => PriceSummary.of(offerings.map((o) => o.price));
}

/// One line of a branch's weekly schedule (S08 §4.6).
final class BranchScheduleEntry {
  const BranchScheduleEntry({
    required this.slot,
    required this.offering,
    required this.teacher,
  });

  final ScheduleSlot slot;
  final OfferingInfo offering;
  final Teacher teacher;
}

/// A published branch on the center profile, with everything that changes
/// together when the branch changes (FR-1, S08 §5).
final class BranchProfile {
  BranchProfile({required this.info, required Iterable<BranchTeacher> teachers})
    : teachers = List.unmodifiable(teachers);

  final BranchInfo info;

  /// Most recently verified first, then by name.
  final List<BranchTeacher> teachers;

  /// Every current slot at this branch from all its teachers, Saturday first,
  /// then by time, then by teacher name.
  List<BranchScheduleEntry> get schedule {
    final entries = [
      for (final teacher in teachers)
        for (final offering in teacher.offerings)
          for (final slot in offering.currentSlots)
            BranchScheduleEntry(
              slot: slot,
              offering: offering,
              teacher: teacher.teacher,
            ),
    ];
    entries.sort((a, b) {
      final bySlot = a.slot.compareTo(b.slot);
      if (bySlot != 0) return bySlot;
      return a.teacher.name.toLowerCase().compareTo(
        b.teacher.name.toLowerCase(),
      );
    });
    return List.unmodifiable(entries);
  }
}

/// A branch that is no longer listed. Only its name is exposed, for the
/// "{branch} is no longer listed" notice (C-5); none of its details are.
final class BranchStub {
  const BranchStub({required this.id, required this.name});

  final BranchId id;
  final String name;
}

/// Everything the center profile shows (S08).
final class CenterProfile {
  CenterProfile({
    required this.center,
    required Iterable<BranchProfile> branches,
    required Iterable<BranchStub> unlistedBranches,
  }) : branches = List.unmodifiable(branches),
       unlistedBranches = List.unmodifiable(unlistedBranches);

  final EducationCenter center;

  /// Published branches in the center's order. Empty → "center not listed".
  final List<BranchProfile> branches;

  /// The center's branches that are no longer listed (C-5).
  final List<BranchStub> unlistedBranches;
}
