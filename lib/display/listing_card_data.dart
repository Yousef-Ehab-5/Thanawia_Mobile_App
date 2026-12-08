import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/display/display_formatters.dart';
import 'package:thanawia/display/selection.dart';

/// Everything a teacher card shows, already formatted (S04 §4.5, S05 §4.6).
/// Cards take these values; they never see a `Teacher` or a repository.
final class TeacherCardData {
  const TeacherCardData({
    required this.id,
    required this.name,
    required this.subject,
    required this.onlineOnly,
    required this.isDemo,
    required this.semanticLabel,
    required this.route,
    this.areaLabel,
    this.modeLabel,
    this.price,
    this.photoUrl,
  });

  final TeacherId id;
  final String name;

  /// The main subject, or the matching one when a filter or search chose it.
  final String subject;

  /// "Shoubra, Cairo" or "Shoubra, Cairo · +1 more"; `null` when only online
  /// classes match.
  final String? areaLabel;

  /// "In-person", "Online" or "In-person & Online"; `null` when only online
  /// classes match (the card then shows a single "Online" row).
  final String? modeLabel;

  /// True when only online classes match: one "Online" row replaces the area
  /// and mode rows (S05 R-4).
  final bool onlineOnly;

  /// `null` when no matching offering has a verified price.
  final PriceDisplay? price;

  final bool isDemo;
  final String? photoUrl;

  /// One combined label for screen readers (design system §7.8).
  final String semanticLabel;

  /// The teacher profile to open, with the matching location pre-selected.
  final String route;

  @override
  bool operator ==(Object other) =>
      other is TeacherCardData &&
      other.id == id &&
      other.name == name &&
      other.subject == subject &&
      other.areaLabel == areaLabel &&
      other.modeLabel == modeLabel &&
      other.onlineOnly == onlineOnly &&
      other.price == price &&
      other.isDemo == isDemo &&
      other.photoUrl == photoUrl &&
      other.semanticLabel == semanticLabel &&
      other.route == route;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    subject,
    areaLabel,
    modeLabel,
    onlineOnly,
    price,
    isDemo,
    photoUrl,
    semanticLabel,
    route,
  );
}

/// Everything a center card shows, already formatted (S04 §4.6, S05 §4.6).
final class CenterCardData {
  const CenterCardData({
    required this.id,
    required this.name,
    required this.areaLabel,
    required this.branchName,
    required this.branchLine,
    required this.branchCountLabel,
    required this.isDemo,
    required this.semanticLabel,
    required this.route,
    this.subjectsLine,
    this.coverUrl,
    this.logoUrl,
  });

  final CenterId id;
  final String name;

  /// "Shoubra, Cairo" or "Shoubra, Cairo · +1 more".
  final String areaLabel;

  /// The matching branch, e.g. "Shoubra branch".
  final String branchName;

  /// Home's line: "Shoubra branch · 2 branches" (just the branch for a center
  /// with one branch).
  final String branchLine;

  /// Explore's line: "2 branches".
  final String branchCountLabel;

  /// "Physics · Math · English"; `null` when no subject matched.
  final String? subjectsLine;

  final bool isDemo;
  final String? coverUrl;

  /// Shown whole when there is no cover photo.
  final String? logoUrl;
  final String semanticLabel;

  /// The center profile to open, with the matching branch pre-selected.
  final String route;

  @override
  bool operator ==(Object other) =>
      other is CenterCardData &&
      other.id == id &&
      other.name == name &&
      other.areaLabel == areaLabel &&
      other.branchName == branchName &&
      other.branchLine == branchLine &&
      other.branchCountLabel == branchCountLabel &&
      other.subjectsLine == subjectsLine &&
      other.isDemo == isDemo &&
      other.coverUrl == coverUrl &&
      other.logoUrl == logoUrl &&
      other.semanticLabel == semanticLabel &&
      other.route == route;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    areaLabel,
    branchName,
    branchLine,
    branchCountLabel,
    subjectsLine,
    isDemo,
    coverUrl,
    logoUrl,
    semanticLabel,
    route,
  );
}

/// Builds a teacher card from a search result.
///
/// Rules (S05 §4.6): the area is that of a matching in-person offering **inside
/// the active area** first, then "· +n more" for the teacher's other branch
/// areas; the mode and price come from the **matching** offerings only (R-1);
/// when only online classes match, the card says "Online" instead of an area.
/// The profile opens on the same location the card shows.
///
/// [compact] is Home's card: no mode in the spoken label (S04 §8).
TeacherCardData buildTeacherCard(
  TeacherSummary summary,
  DisplayFormatters formatters, {
  AreaId? activeAreaId,
  bool compact = false,
}) {
  final teacher = summary.teacher;
  final matching = summary.matchingOfferings;
  // Classes the student can attend at a place: a branch or a private group.
  final inPerson = [
    for (final offering in matching)
      if (offering.area != null &&
          offering.modes.contains(TeachingMode.inPerson))
        offering,
  ];
  final price = summary.matchingPrice;
  final priceDisplay = price == null ? null : formatters.price(price);

  String? areaLabel;
  String? modeLabel;
  String? spokenArea;
  String? spokenMode;
  final String route;

  if (inPerson.isEmpty) {
    route = RoutePaths.teacher(
      teacher.id.value,
      location: locationIdOf(matching.first.offering.location),
    );
  } else {
    final inActiveArea = activeAreaId == null
        ? inPerson
        : [
            for (final offering in inPerson)
              if (offering.area!.id == activeAreaId) offering,
          ];
    final primary = (inActiveArea.isNotEmpty ? inActiveArea : inPerson).first;
    final area = primary.area!;
    final otherAreas = <AreaId>{
      for (final offering in summary.offerings) ?offering.area?.id,
    }..remove(area.id);
    final more = otherAreas.length;
    areaLabel = more > 0
        ? formatters.areaWithMore(area, more)
        : formatters.areaLabel(area);
    spokenArea = more > 0
        ? formatters.areaWithMoreSpoken(area, more)
        : formatters.areaLabel(area);
    final modes = {for (final offering in matching) ...offering.modes};
    modeLabel = formatters.modeLabel(modes);
    spokenMode = formatters.modeSpoken(modes);
    route = RoutePaths.teacher(
      teacher.id.value,
      location: locationIdOf(primary.offering.location),
    );
  }

  final parts = <String?>[
    teacher.name,
    summary.mainSubject.name,
    inPerson.isEmpty ? formatters.onlineLabel : spokenArea,
    if (!compact && inPerson.isNotEmpty) spokenMode,
    priceDisplay?.semanticLabel,
  ];
  return TeacherCardData(
    id: teacher.id,
    name: teacher.name,
    subject: _matchingSubject(summary),
    areaLabel: areaLabel,
    modeLabel: modeLabel,
    onlineOnly: inPerson.isEmpty,
    price: priceDisplay,
    isDemo: teacher.isDemo,
    photoUrl: teacher.photoUrl,
    semanticLabel: _spoken(parts, teacher.isDemo, formatters),
    route: route,
  );
}

/// The subject a card shows: the matching one when every matching offering
/// shares it (a subject filter or search chose it), else the main subject.
String _matchingSubject(TeacherSummary summary) {
  final names = {
    for (final offering in summary.matchingOfferings) offering.subject.name,
  };
  return names.length == 1 && !names.contains(summary.mainSubject.name)
      ? names.single
      : summary.mainSubject.name;
}

/// Builds a center card from a search result. The area and branch are those of
/// the first matching branch (inside the active area); [compact] is Home's
/// card.
CenterCardData buildCenterCard(
  CenterSummary summary,
  DisplayFormatters formatters, {
  bool compact = false,
}) {
  assert(summary.branches.isNotEmpty, 'A listed center has a branch.');
  final primary = summary.matchingBranches.isNotEmpty
      ? summary.matchingBranches.first
      : summary.branches.first;
  final otherAreas = <AreaId>{
    for (final branch in summary.branches) branch.area.id,
  }..remove(primary.area.id);
  final more = otherAreas.length;
  final center = summary.center;
  final branchName = formatters.branchLabel(primary);
  final branchCount = summary.branches.length;
  final branchCountLabel = formatters.branchCount(branchCount);
  final subjectsLine = formatters.subjectsLine([
    for (final subject in summary.matchingSubjects) subject.name,
  ]);
  final spokenArea = more > 0
      ? formatters.areaWithMoreSpoken(primary.area, more)
      : formatters.areaLabel(primary.area);

  final parts = <String?>[
    center.name,
    compact ? branchName : spokenArea,
    branchCountLabel,
    if (!compact) subjectsLine,
  ];
  return CenterCardData(
    id: center.id,
    name: center.name,
    areaLabel: more > 0
        ? formatters.areaWithMore(primary.area, more)
        : formatters.areaLabel(primary.area),
    branchName: branchName,
    branchLine: formatters.branchWithCount(branchName, branchCount),
    branchCountLabel: branchCountLabel,
    subjectsLine: subjectsLine,
    isDemo: center.isDemo,
    coverUrl: center.coverUrl,
    logoUrl: center.logoUrl,
    semanticLabel: _spoken(parts, center.isDemo, formatters),
    route: RoutePaths.center(center.id.value, branch: primary.branch.id.value),
  );
}

/// Joins the spoken parts of a card, then adds "Demo listing." for demo
/// records (design system §7.8, §9).
String _spoken(List<String?> parts, bool isDemo, DisplayFormatters formatters) {
  final text = parts.whereType<String>().join(', ');
  return isDemo ? '$text. ${formatters.demoListingSpoken}' : text;
}
